import Foundation

/// Why an upload or download is waiting rather than failing.
public enum SyncWaitingReason: Equatable, Sendable {
  case offline
  case rateLimited(retryAfter: TimeInterval?)
  /// The account answered with a failure that a later attempt may survive.
  case transient(String)
}

public enum SyncSignedOutReason: Equatable, Sendable {
  case unauthorized
  case accountChanged
}

/// What the Account header shows.
public enum SyncStatus: Equatable, Sendable {
  /// Saved: nothing is waiting to be sent.
  case idle
  case saving
  /// Local work is safe on the device and will be sent when the account answers.
  case waiting(SyncWaitingReason)
  /// The account changed elsewhere. The local copy is untouched; the member
  /// chooses `resolveConflictUsingAccount()` or `resolveConflictKeepingLocal()`.
  case conflict(RemoteWorkspace)
  /// The app should sign out locally. The member cache stays on disk.
  case signedOut(SyncSignedOutReason)
  case failed(String)
}

/// The account's revision and save time without the workspace: the answer to
/// `GET /api/workspace?view=revision` and to `PUT /api/workspace?ack=minimal`.
public struct WorkspaceRevision: Equatable, Sendable {
  public var revision: Int
  public var updatedAt: String?

  public init(revision: Int, updatedAt: String? = nil) {
    self.revision = revision
    self.updatedAt = updatedAt
  }
}

/// What a revision probe learned. An account that predates the probe ignores
/// the query and sends its whole workspace, which is then used as a full read.
public enum WorkspaceRevisionProbe: Equatable, Sendable {
  case revision(WorkspaceRevision)
  case workspace(RemoteWorkspace)

  public var revision: Int {
    switch self {
    case .revision(let probe): probe.revision
    case .workspace(let remote): remote.revision
    }
  }

  public var workspace: RemoteWorkspace? {
    if case .workspace(let remote) = self { remote } else { nil }
  }
}

/// A transport that can also make the light calls: ask whether the account
/// moved without downloading it, and have a save acknowledged without the
/// workspace echoed back. The engine uses them when the transport offers them;
/// any other transport keeps the full `fetch()` and `put(_:)`.
public protocol LightWorkspaceTransport: WorkspaceTransport {
  /// `GET /api/workspace?view=revision`.
  func probeRevision() async throws -> WorkspaceRevisionProbe
  /// `PUT /api/workspace?ack=minimal`. Throws exactly as `put(_:)` does; a
  /// conflict still carries the account's whole latest copy.
  func save(_ request: WorkspacePut) async throws -> WorkspaceRevision
}

extension WorkspaceWire {
  private struct RevisionEnvelope: Decodable {
    var revision: Int
    var updatedAt: String?
  }

  private struct Shape: Decodable {
    var carriesData: Bool
    private enum Keys: String, CodingKey { case data }
    init(from decoder: any Decoder) throws {
      carriesData = try decoder.container(keyedBy: Keys.self).contains(.data)
    }
  }

  /// Reads `{revision, updatedAt}` from a minimal acknowledgement, or from the
  /// full one an older account sends, without decoding the workspace.
  public static func decodeRevision(_ body: Data) throws -> WorkspaceRevision {
    guard body.count <= Workspace.maximumBytes + 4_096 else {
      throw FormaError.invalid("The account workspace is larger than the supported 20 MiB limit.")
    }
    let envelope: RevisionEnvelope
    do { envelope = try JSONDecoder().decode(RevisionEnvelope.self, from: body) } catch {
      throw FormaError.invalid("The account workspace response was incomplete.")
    }
    guard envelope.revision >= 0 else {
      throw FormaError.invalid("The account workspace response was incomplete.")
    }
    return WorkspaceRevision(revision: envelope.revision, updatedAt: envelope.updatedAt)
  }

  /// A probe's answer: the revision alone, or (from an account that predates
  /// the probe) the whole workspace, decoded and checked as a full read.
  public static func decodeProbe(_ body: Data) throws -> WorkspaceRevisionProbe {
    guard body.count <= Workspace.maximumBytes + 4_096 else {
      throw FormaError.invalid("The account workspace is larger than the supported 20 MiB limit.")
    }
    let shape: Shape
    do { shape = try JSONDecoder().decode(Shape.self, from: body) } catch {
      throw FormaError.invalid("The account workspace response was incomplete.")
    }
    if shape.carriesData { return .workspace(try decodeRemote(body)) }
    return .revision(try decodeRevision(body))
  }
}

/// Keeps one store and one account in step.
///
/// Pure logic over `WorkspaceTransport`; all state that must survive a crash
/// (the account revision, dirty, the pending operation) lives in the store, so a
/// new engine over the same file carries on exactly where the last one stopped.
/// Only the conflict and signed-out states are held here: a restart simply
/// resends the pending operation, which finds the same conflict again.
///
/// The engine never throws: storage and transport failures become a status.
public actor AccountSync {
  private let store: WorkspaceStore
  private let transport: any WorkspaceTransport
  private let makeOperationId: @Sendable () -> String

  public private(set) var status: SyncStatus = .idle
  private var conflict: RemoteWorkspace?
  private var signedOut: SyncSignedOutReason?
  private var stopped = false
  private var subscribers: [UUID: AsyncStream<SyncStatus>.Continuation] = [:]

  /// Network and resolution steps run one at a time, in arrival order. Local
  /// bookkeeping (`markDirty`) deliberately does not wait, so a commit made
  /// while a PUT is in flight is never blocked behind the network.
  private var running = false
  private var waiters: [CheckedContinuation<Void, Never>] = []

  /// A send asked for with `scheduleFlush`, not yet started. Only ever a task
  /// that is still sleeping: it lets go of this before it sends anything, so
  /// cancelling it can never cut a request off mid-flight.
  private var scheduledFlush: Task<Void, Never>?
  /// The latest moment the scheduled send may start, fixed by the first
  /// request that is still waiting, so a steady stream of edits still sends.
  private var flushDeadline: ContinuousClock.Instant?
  private var flushTicket = 0

  public init(
    store: WorkspaceStore, transport: any WorkspaceTransport,
    makeOperationId: @escaping @Sendable () -> String = { UUID().uuidString }
  ) {
    self.store = store
    self.transport = transport
    self.makeOperationId = makeOperationId
  }

  // MARK: Observing

  /// Current status first, then every change. Slow readers see the newest value.
  public func statusUpdates() -> AsyncStream<SyncStatus> {
    let id = UUID()
    let current = status
    return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
      continuation.yield(current)
      subscribers[id] = continuation
      continuation.onTermination = { [weak self] _ in
        Task { await self?.removeSubscriber(id) }
      }
    }
  }

  private func removeSubscriber(_ id: UUID) { subscribers[id] = nil }

  @discardableResult
  private func publish(_ next: SyncStatus) -> SyncStatus {
    guard next != status else { return status }
    status = next
    for continuation in subscribers.values { continuation.yield(next) }
    return next
  }

  /// The store's sync bookkeeping, for the app's review and import screens.
  public func metadata() async throws -> SyncMetadata { try await store.syncMetadata() }

  /// The app is leaving this member's store. A request already on the wire
  /// may finish, but it must not write back into a cache that is being closed
  /// or removed. Its durable pending operation is reconciled on the next sign-in.
  public func stop() async {
    stopped = true
    cancelScheduledFlush()
    publish(.signedOut(.unauthorized))
    for continuation in subscribers.values { continuation.finish() }
    subscribers.removeAll()
    // Drain store calls already enqueued before the app removes this cache.
    _ = try? await store.syncMetadata()
  }

  // MARK: Local changes

  /// Call after a local commit that was saved with `markingDirty: true`: the
  /// store already knows, so this writes nothing and only shows "saving".
  /// Follow it with `flush()` or `scheduleFlush(after:atMost:then:)`.
  public func noteLocalCommit() {
    guard !stopped else { return }
    if status == .idle { publish(.saving) }
  }

  /// Call after each local commit (or commit with `markingDirty: true`). Cheap
  /// and immediate; follow it with `flush()`.
  public func markDirty() async {
    guard !stopped else { return }
    do { try await store.markDirty() } catch { fail(error) }
    guard !stopped else { return }
    if status == .idle { publish(.saving) }
  }

  // MARK: Sending

  /// Sends whatever is waiting, looping while local edits keep arriving. A
  /// send scheduled for later is folded into this one.
  @discardableResult
  public func flush() async -> SyncStatus {
    cancelScheduledFlush()
    return await exclusive { await self.performFlush() }
  }

  /// Sends what is waiting once local edits pause: `quiet` after the latest
  /// request, but never later than `maximum` after the first request still
  /// waiting. Each call pushes the send back within that bound, so a burst of
  /// logged sets becomes one upload. `report` receives how the send ended.
  ///
  /// Nothing is at risk meanwhile: every edit is already committed locally
  /// with the dirty flag, so a crash or a quit before the send leaves it for
  /// the next `flush()` or `refresh()`, as any unsent edit is. `flush()`,
  /// `refresh()` and `stop()` cancel a send that has not started.
  public func scheduleFlush(
    after quiet: Duration, atMost maximum: Duration,
    then report: @escaping @Sendable (SyncStatus) async -> Void
  ) {
    guard !stopped else { return }
    let now = ContinuousClock.now
    let deadline = flushDeadline ?? now.advanced(by: maximum)
    flushDeadline = deadline
    let delay = min(quiet, max(.zero, now.duration(to: deadline)))
    flushTicket &+= 1
    let ticket = flushTicket
    scheduledFlush?.cancel()
    scheduledFlush = Task { [weak self] in
      try? await Task.sleep(for: delay)
      guard let self, await self.claimScheduledFlush(ticket) else { return }
      let status = await self.flush()
      await report(status)
    }
  }

  /// True when the sleeping task `ticket` is still the one wanted; it then
  /// stops being cancellable before it sends.
  private func claimScheduledFlush(_ ticket: Int) -> Bool {
    guard ticket == flushTicket, !stopped else { return false }
    scheduledFlush = nil
    flushDeadline = nil
    return true
  }

  private func cancelScheduledFlush() {
    flushTicket &+= 1
    scheduledFlush?.cancel()
    scheduledFlush = nil
    flushDeadline = nil
  }

  /// True while a send asked for with `scheduleFlush` has not started.
  var hasScheduledFlush: Bool { scheduledFlush != nil }

  private func performFlush() async -> SyncStatus {
    while true {
      guard !stopped else { return status }
      if signedOut != nil || conflict != nil { return status }
      let metadata: SyncMetadata
      do { metadata = try await store.syncMetadata() } catch { return fail(error) }
      guard !stopped else { return status }
      guard let serverRevision = metadata.serverRevision else {
        // A member cache is filled by the full fetch first; its placeholder
        // workspace must never be uploaded over the account.
        if metadata.pending == nil && !metadata.dirty { return publish(.idle) }
        return publish(.failed("Your account has not been downloaded on this device yet."))
      }
      let operation: PendingOperation
      if let pending = metadata.pending {
        operation = pending
      } else if metadata.dirty {
        // Written and committed before anything is sent.
        do {
          operation = try await store.capturePending(
            operationId: makeOperationId(), expectedRevision: serverRevision)
        } catch { return fail(error) }
      } else {
        return publish(.idle)
      }

      guard !stopped else { return status }
      publish(.saving)
      let acknowledged: Int
      do {
        // The data is what this store just sent, so only the new revision is
        // needed back; a transport without the light call gets the full echo.
        if let light = transport as? any LightWorkspaceTransport {
          acknowledged = try await light.save(WorkspacePut(operation)).revision
        } else {
          acknowledged = try await transport.put(WorkspacePut(operation)).revision
        }
      } catch {
        guard !stopped else { return status }
        return await handleSendFailure(error, operation: operation)
      }
      guard !stopped else { return status }
      do {
        try await store.completePending(
          operationId: operation.operationId, serverRevision: acknowledged)
      } catch { return fail(error) }
      // Edits made during the request left the store dirty; go round again.
    }
  }

  private func handleSendFailure(_ error: any Error, operation: PendingOperation) async
    -> SyncStatus
  {
    guard let error = error as? WorkspaceTransportError else {
      return publish(.waiting(.transient(describe(error))))
    }
    switch error {
    case .staleRevision(let latest):
      // Keep the pending operation and the local copy. Nothing is overwritten
      // until the member chooses.
      conflict = latest
      return publish(.conflict(latest))
    case .unauthorized:
      signedOut = .unauthorized
      return publish(.signedOut(.unauthorized))
    case .accountChanged:
      signedOut = .accountChanged
      return publish(.signedOut(.accountChanged))
    case .operationReused:
      // The identifier was spent on other bytes: a bug, not a network state.
      // The edits are still local; send them again under a new identifier.
      do { try await store.discardPending(operationId: operation.operationId) } catch {
        return fail(error)
      }
      return publish(
        .failed("This change could not be sent safely. It is saved here and will be sent again."))
    case .invalid(let message):
      // The same bytes would be refused again. Drop the operation so later
      // edits are not stuck behind it; the data stays local and dirty.
      do { try await store.discardPending(operationId: operation.operationId) } catch {
        return fail(error)
      }
      return publish(.failed(message))
    case .rateLimited(let retryAfter):
      return publish(.waiting(.rateLimited(retryAfter: retryAfter)))
    case .offline:
      return publish(.waiting(.offline))
    case .transient(let message):
      return publish(.waiting(.transient(message)))
    }
  }

  // MARK: Reading

  /// Fetches the account's copy. A clean store takes a newer one; unsent work
  /// is sent, or becomes a conflict when the account moved past it.
  @discardableResult
  public func refresh() async -> SyncStatus {
    cancelScheduledFlush()
    return await exclusive { await self.performRefresh() }
  }

  private func performRefresh() async -> SyncStatus {
    if signedOut != nil || conflict != nil { return status }
    // A store that holds a downloaded copy first asks only for the account's
    // revision: returning to the app downloads nothing when nothing changed.
    // A store still waiting for its first copy needs the whole workspace.
    let light = transport as? any LightWorkspaceTransport
    var remote: RemoteWorkspace?
    var remoteRevision: Int
    do {
      if let light, (try? await store.syncMetadata())?.serverRevision != nil {
        let probe = try await light.probeRevision()
        remote = probe.workspace
        remoteRevision = probe.revision
      } else {
        let fetched = try await transport.fetch()
        remote = fetched
        remoteRevision = fetched.revision
      }
    } catch {
      return stopped ? status : handleReadFailure(error)
    }
    guard !stopped else { return status }
    // Anything may have happened locally during the request, so decide on what
    // the store says now, and let the store re-check at the moment it replaces.
    for _ in 0..<3 {
      let metadata: SyncMetadata
      do { metadata = try await store.syncMetadata() } catch { return fail(error) }
      guard !stopped else { return status }
      if metadata.pending != nil {
        // The account having moved on proves nothing here: it may be this very
        // operation, applied before its acknowledgement was lost. Resending
        // gets the original acknowledgement back, or a real stale-revision.
        return await performFlush()
      }
      if metadata.dirty {
        guard let base = metadata.serverRevision else {
          return publish(.failed("Your account has not been downloaded on this device yet."))
        }
        if remoteRevision > base {
          // The member chooses between the copies, so the account's is needed.
          let latest: RemoteWorkspace
          if let remote {
            latest = remote
          } else {
            do { latest = try await transport.fetch() } catch {
              return stopped ? status : handleReadFailure(error)
            }
            guard !stopped else { return status }
            remote = latest
            remoteRevision = latest.revision
          }
          if latest.revision > base {
            conflict = latest
            return publish(.conflict(latest))
          }
        }
        return await performFlush()
      }
      if let current = metadata.serverRevision, remoteRevision <= current {
        // Same revision, or a stale read that began before our own save.
        return publish(.idle)
      }
      let latest: RemoteWorkspace
      if let remote {
        latest = remote
      } else {
        do { latest = try await transport.fetch() } catch {
          return stopped ? status : handleReadFailure(error)
        }
        guard !stopped else { return status }
        remote = latest
        remoteRevision = latest.revision
        // Look at the store again: it may have changed during the download.
        continue
      }
      do {
        if try await store.replaceWorkspace(
          with: latest.workspace, serverRevision: latest.revision, onlyIfClean: true) != nil
        {
          return publish(.idle)
        }
      } catch { return fail(error) }
      // An edit landed between the check and the replace; look again.
    }
    return publish(.failed("Your account could not be refreshed. Try again."))
  }

  /// The full fetch after sign-in: the account's copy replaces the member store.
  ///
  /// A member cache kept from an earlier session may hold edits the account has
  /// never seen. Those are not discarded unless `discardingLocalChanges` is set;
  /// without it such a store is reconciled like `refresh()` (send, or conflict).
  @discardableResult
  public func initialFetch(discardingLocalChanges: Bool = false) async -> SyncStatus {
    await exclusive {
      await self.performInitialFetch(discardingLocalChanges: discardingLocalChanges)
    }
  }

  private func performInitialFetch(discardingLocalChanges: Bool) async -> SyncStatus {
    signedOut = nil
    conflict = nil
    if !discardingLocalChanges {
      // A returning member can edit their downloaded cache while this GET is
      // in flight. Use refresh's transaction-time clean check, even when the
      // cache was clean before the request began, so that edit is never lost.
      return await performRefresh()
    }
    let remote: RemoteWorkspace
    do { remote = try await transport.fetch() } catch {
      return stopped ? status : handleReadFailure(error)
    }
    guard !stopped else { return status }
    do {
      _ = try await store.replaceWorkspace(with: remote.workspace, serverRevision: remote.revision)
    } catch { return fail(error) }
    return publish(.idle)
  }

  private func handleReadFailure(_ error: any Error) -> SyncStatus {
    guard let error = error as? WorkspaceTransportError else {
      return publish(.waiting(.transient(describe(error))))
    }
    switch error {
    case .unauthorized:
      signedOut = .unauthorized
      return publish(.signedOut(.unauthorized))
    case .accountChanged:
      signedOut = .accountChanged
      return publish(.signedOut(.accountChanged))
    case .rateLimited(let retryAfter):
      return publish(.waiting(.rateLimited(retryAfter: retryAfter)))
    case .offline:
      return publish(.waiting(.offline))
    case .transient(let message):
      return publish(.waiting(.transient(message)))
    case .invalid(let message):
      return publish(.failed(message))
    case .staleRevision, .operationReused:
      return publish(.failed("The account sent an unexpected answer. Try again."))
    }
  }

  // MARK: Conflicts

  /// Replaces the local workspace with the account's copy shown in the
  /// conflict. Local edits that were not sent are given up, as the member chose.
  @discardableResult
  public func resolveConflictUsingAccount() async -> SyncStatus {
    await exclusive { await self.performUseAccount() }
  }

  private func performUseAccount() async -> SyncStatus {
    guard let latest = conflict else { return status }
    do {
      _ = try await store.replaceWorkspace(with: latest.workspace, serverRevision: latest.revision)
    } catch { return fail(error) }
    conflict = nil
    return publish(.idle)
  }

  /// Sends the local workspace over the account's copy. The pending operation is
  /// re-captured against the revision the member saw, under a new identifier;
  /// should the account move again meanwhile, it is a new conflict.
  @discardableResult
  public func resolveConflictKeepingLocal() async -> SyncStatus {
    await exclusive { await self.performKeepLocal() }
  }

  private func performKeepLocal() async -> SyncStatus {
    guard let latest = conflict else { return status }
    do {
      _ = try await store.capturePending(
        operationId: makeOperationId(), expectedRevision: latest.revision)
    } catch { return fail(error) }
    conflict = nil
    return await performFlush()
  }

  // MARK: Import

  /// Replaces the whole account with `workspace` (the website's "restore or
  /// import"). It becomes the local copy and a pending operation in one commit,
  /// then is sent against the current account revision, so an account that has
  /// moved on is a conflict, never silently overwritten. If something is already
  /// waiting to be sent it is settled first; the import does not run while the
  /// account is unreachable or in conflict.
  ///
  /// `reviewedRevision` is the account revision the member reviewed the import
  /// against (`metadata().serverRevision`); a different current revision refuses.
  /// A refusal returns `.failed` without changing anything or the shown status.
  @discardableResult
  public func replaceAccount(with workspace: Workspace, reviewedRevision: Int? = nil) async
    -> SyncStatus
  {
    await exclusive { await self.performReplaceAccount(workspace, reviewedRevision) }
  }

  private func performReplaceAccount(_ workspace: Workspace, _ reviewedRevision: Int?) async
    -> SyncStatus
  {
    if signedOut != nil || conflict != nil { return status }
    var metadata: SyncMetadata
    do { metadata = try await store.syncMetadata() } catch { return fail(error) }
    guard !stopped else { return status }
    if metadata.pending != nil {
      let settled = await performFlush()
      guard settled == .idle else { return settled }
      do { metadata = try await store.syncMetadata() } catch { return fail(error) }
      guard !stopped else { return status }
    }
    guard let base = metadata.serverRevision else {
      return .failed("Your account has not been downloaded on this device yet.")
    }
    if let reviewedRevision, reviewedRevision != base {
      return .failed(
        "Your cloud workspace changed after you reviewed this backup. Review it again before replacing your data."
      )
    }
    do {
      _ = try await store.replaceWorkspace(
        with: workspace, serverRevision: base,
        uploading: (operationId: makeOperationId(), expectedRevision: base))
    } catch {
      // Refused before anything changed, e.g. a workspace that fails validation.
      return .failed((error as? LocalizedError)?.errorDescription ?? "\(error)")
    }
    return await performFlush()
  }

  /// Whether `replaceAccount(with:reviewedRevision:)` really put `imported`
  /// into the account: it ended idle, nothing is left waiting, the account
  /// acknowledged a revision past `base` (the one the replacement was built
  /// on), and the local copy is still the import. The local copy matching on
  /// its own proves nothing: a refused or unsent upload leaves exactly that
  /// copy on this device.
  public static func replacementConfirmed(
    _ status: SyncStatus, base: Int?, after metadata: SyncMetadata, local: Workspace?,
    imported: Workspace
  ) -> Bool {
    guard status == .idle, metadata.pending == nil, let base,
      let revision = metadata.serverRevision, revision > base, let local
    else { return false }
    var expected = imported
    expected.revision = local.revision
    return local == expected
  }

  // MARK: Plumbing

  private func exclusive(_ body: () async -> SyncStatus) async -> SyncStatus {
    await acquire()
    defer { release() }
    guard !stopped else { return status }
    return await body()
  }

  private func acquire() async {
    if !running {
      running = true
      return
    }
    await withCheckedContinuation { waiters.append($0) }
  }

  private func release() {
    if waiters.isEmpty {
      running = false
    } else {
      waiters.removeFirst().resume()
    }
  }

  @discardableResult
  private func fail(_ error: any Error) -> SyncStatus {
    publish(.failed(describe(error)))
  }

  private func describe(_ error: any Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
  }
}
