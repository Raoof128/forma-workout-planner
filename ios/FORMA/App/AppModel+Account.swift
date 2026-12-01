import FORMACore
import Foundation
import UIKit
import os

// Accounts and sync, on top of the local-first store.
//
// Which store is open
// -------------------
// Signed out, the open store is the guest store (workspace.sqlite), exactly as
// before accounts existed. Signing in opens a second store, one SQLite file per
// member (`WorkspaceStore.memberStoreURL`), so a shared phone never mixes
// accounts and guest training is never merged into one silently. The guest
// store stays open and untouched. Signing out switches back to it; the member's
// file stays on disk (with any unsent edits) until that member signs in again
// or chooses "Sign out and remove from this iPhone". Guest training reaches an
// account only through the explicit "Bring your phone training" review.
//
// How sync is triggered
// ---------------------
// `AccountSync` decides nothing about timing itself, so this file does:
//   - after every successful local commit, off the commit path (the screens
//     never wait for the network). The commit already marked the store dirty in
//     its own transaction. Outside a workout the change is sent at once; during
//     one, sends are coalesced (`AccountSync.scheduleFlush`): one upload once
//     the sets pause for `workoutQuiet`, and at least every `workoutMaximumWait`;
//   - finishing or discarding the workout leaves no active session, so that
//     commit sends at once, as does going to the background (with a short
//     background-task allowance);
//   - at launch and when the scene becomes active: `refresh()`, which first asks
//     the account only for its revision and downloads the workspace only when
//     it moved (and sends anything waiting);
//   - after a failed attempt that is only waiting (offline, rate limited, 5xx):
//     a timed retry with back-off, and at once when the network returns;
//   - on sign-in: `initialFetch()`.
// After any call that may have replaced the member store's workspace, the open
// workspace is reloaded from the store, because a screen holding an older local
// revision would otherwise fail its next save with `conflictingRevision`.

/// Member copies set aside as unreadable that may have held unsent changes,
/// so the member is told once sync starts for them. Written from the launch
/// path off the main actor, read on it.
final class SetAsideNotices: @unchecked Sendable {
  static let shared = SetAsideNotices()
  private let lock = NSLock()
  /// Member reference -> whether unsent changes were certainly there.
  private var notices: [String: Bool] = [:]

  func record(member: String, certain: Bool) {
    lock.lock()
    defer { lock.unlock() }
    notices[member] = certain || (notices[member] ?? false)
  }

  func take(member: String) -> Bool? {
    lock.lock()
    defer { lock.unlock() }
    return notices.removeValue(forKey: member)
  }
}

/// A signed-in member whose saved copy is not on this iPhone yet.
enum AccountGate: Equatable {
  case loading
  case unavailable(String)
}

/// What the Account header and the banners say about syncing.
enum SyncDisplay: Equatable {
  case saved
  case saving
  case offline
  case waiting(String)
  case conflict
  case failed(String)

  var title: String {
    switch self {
    case .saved: "Saved"
    case .saving: "Saving"
    case .offline: "Offline"
    case .waiting: "Will retry"
    case .conflict: "Needs review"
    case .failed: "Not synced"
    }
  }

  var detail: String {
    switch self {
    case .saved: "Your training is saved to your account."
    case .saving: "Sending your latest changes."
    case .offline:
      "You’re offline. Changes are saved on this iPhone and send when you’re back online."
    case .waiting(let message), .failed(let message): message
    case .conflict:
      "Training data changed on another device. Review it before more changes are sent."
    }
  }

  var symbol: String {
    switch self {
    case .saved: "checkmark.icloud"
    case .saving: "arrow.triangle.2.circlepath.icloud"
    case .offline: "icloud.slash"
    case .waiting: "clock.arrow.circlepath"
    case .conflict: "exclamationmark.icloud"
    case .failed: "exclamationmark.icloud"
    }
  }

  /// Worth interrupting Today for.
  var needsAttention: Bool {
    switch self {
    case .saved, .saving: false
    default: true
    }
  }
}

extension AppModel {
  /// Nil while signed out.
  var syncDisplay: SyncDisplay? {
    guard activeMember != nil else { return nil }
    switch syncStatus {
    case .idle: return .saved
    case .saving: return .saving
    case .waiting(.offline): return .offline
    case .waiting(.rateLimited):
      return .waiting(
        "Too many saves in a short time. FORMA will try again in a minute. Your changes are saved on this iPhone."
      )
    case .waiting(.transient):
      return .waiting(
        "FORMA couldn’t be reached right now. Your changes are saved on this iPhone and send automatically."
      )
    case .conflict: return .conflict
    case .signedOut: return .failed("You’ve been signed out. Sign in again to keep syncing.")
    case .failed(let message): return .failed(message)
    }
  }

  var syncConflict: RemoteWorkspace? {
    if case .conflict(let remote) = syncStatus { remote } else { nil }
  }

  /// Changes whenever the open store changes owner, so every screen starts
  /// clean: no pushed screen can keep showing the other account's training.
  var storeIdentity: String { activeMember ?? "guest" }
  /// Consent is scoped to both the service origin and the member/guest store.
  var widgetOwnerIdentity: String {
    (accountEnvironment?.storage.origin.absoluteString ?? "local") + "|" + storeIdentity
  }

  // MARK: Switching stores

  /// Called once the member has signed in: opens their saved copy and starts
  /// syncing it. False when the copy could not be opened (nothing changed).
  func activateAccount(_ profile: AccountProfile) async -> Bool {
    guard canSwitchAccount, let environment = accountEnvironment else { return false }
    pendingMutations += 1
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      pendingMutations -= 1
    }
    guard canSwitchAccount else { return false }
    // Hide the prior owner's snapshot before any asynchronous store operation.
    widgets.publish(nil)
    do {
      let opened = try await Self.openMemberStore(
        directory: environment.storage.directory, member: profile.id, catalog: catalog)
      store = opened.store
      activeMember = profile.id
      widgets.selectOwner(widgetOwnerIdentity)
      accountGate = opened.downloaded ? nil : .loading
      workspace = opened.downloaded ? opened.workspace : nil
      receipt = nil
      workoutPresented = false
      errorMessage = nil
      watch.reset()
      startSync(profile: profile, store: opened.store, initial: true)
      return true
    } catch {
      widgets.publish(workspace)
      return false
    }
  }

  /// The member signed out (or the account ended the session): back to the
  /// guest store. Their saved copy stays on disk unless `removeLocalCopy`, and
  /// then only when nothing in it is waiting to be sent. True when it was removed.
  @discardableResult
  func accountDidSignOut(removeLocalCopy: Bool) async -> Bool {
    let leaving = activeMember
    let leavingStore = store
    let leavingSync = sync
    stopSync()
    await leavingSync?.stop()
    pendingMutations += 1
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      pendingMutations -= 1
    }
    // A late Watch start from the departed member must not start a guest routine
    // merely because the two spaces use the same starter routine identifier.
    watch.cancelWaiting()
    pendingStart = nil
    activeMember = nil
    widgets.selectOwner(widgetOwnerIdentity)
    accountGate = nil
    receipt = nil
    workoutPresented = false
    errorMessage = nil
    // Nothing of the member's is shown while the guest copy loads.
    workspace = nil
    store = guestStore
    // No FORMA workout can be in progress here (`canSwitchAccount`), but the
    // Watch may still be recording one of its own. It belongs to the account
    // that is leaving, so the Watch is asked to end it and save it to Apple
    // Health rather than keep it running into the guest space or throw it
    // away; the member is told what was asked, and only that (review RN2-03).
    let watchEnd = await watch.end(save: true)
    // The departing member's workout marker goes (legal review RL2-02). An end
    // the Watch didn't get stays: it names only a Watch recording on this
    // device, and a recording the person discarded must still be discarded,
    // never saved, whoever is signed in when it reconnects.
    watchRecording.forget()
    guard let guestStore, let seedWorkspace else { return false }
    do {
      workspace = try await guestStore.load(seed: seedWorkspace)
    } catch {
      loadFailure = Self.launchFailureMessage(error)
    }
    if let message = Self.signOutWatchMessage(watchEnd) {
      reportFailure("Apple Watch workout", message)
    }
    if removeLocalCopy, leaving != nil, accountEnvironment != nil,
      let metadata = try? await leavingSync?.metadata(), !metadata.dirty, metadata.pending == nil
    {
      // Re-check after draining local commits. A save may have landed while
      // the sign-out request was in flight, after the original review.
      do {
        try await leavingStore?.removeLocalFiles()
        return true
      } catch {
        reportFailure(
          "Couldn’t remove the account’s training",
          "You’re signed out. Some of the account’s training is still on this iPhone; you can remove it from You."
        )
      }
    }
    return false
  }

  // MARK: Saved copies left on this iPhone

  /// Member copies on disk that no signed-in account is using.
  nonisolated static func savedMemberCopies(directory: URL) -> [URL] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
    let copies = names.compactMap { name -> URL? in
      guard name.hasPrefix("member-"), let end = name.range(of: ".sqlite") else { return nil }
      let base = String(name[..<end.upperBound])
      let store = directory.appendingPathComponent(base, isDirectory: false)
      let file = directory.appendingPathComponent(name, isDirectory: false)
      return WorkspaceStore.isLocalArtifact(file, for: store) ? store : nil
    }
    return Array(Set(copies)).sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  /// Updates `account.hasSavedAccountCopy`: after a sign-out, a member's
  /// training stays on this iPhone until it is removed on purpose.
  func refreshSavedAccountCopy() async {
    guard let directory = accountEnvironment?.storage.directory, activeMember == nil else {
      account.hasSavedAccountCopy = false
      return
    }
    account.hasSavedAccountCopy = !Self.savedMemberCopies(directory: directory).isEmpty
  }

  /// "Remove this account's training from this iPhone": deletes every saved
  /// member copy. The guest training and the account itself are not touched.
  /// Anything in a copy that never reached the account is lost, which the
  /// confirmation says. Throws with words for the screen when a file stays.
  func removeSavedAccountCopies() async throws {
    guard activeMember == nil, let directory = accountEnvironment?.storage.directory else {
      throw AppFailure("Sign out first, then remove the saved copy.")
    }
    pendingMutations += 1
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      pendingMutations -= 1
    }
    // Sign-in may have opened a member store while this action was queued.
    // Never delete a newly active member's data or race its running sync engine.
    guard activeMember == nil else {
      throw AppFailure("Sign out first, then remove the saved copy.")
    }
    var failed = false
    for url in Self.savedMemberCopies(directory: directory) {
      let savedStore: WorkspaceStore
      do {
        savedStore = try WorkspaceStore(url: url, catalog: catalog)
      } catch {
        // No connection survived initialization. Keep the exact same artifact
        // checks when the damaged cache cannot be opened to close it normally.
        do { try WorkspaceStore.removeLocalFiles(at: url) } catch { failed = true }
        continue
      }
      do { try await savedStore.removeLocalFiles() } catch { failed = true }
    }
    await refreshSavedAccountCopy()
    if failed || account.hasSavedAccountCopy {
      throw AppFailure(
        "FORMA couldn’t remove all of the saved copy. Close and reopen FORMA, then try again.")
    }
  }

  struct OpenedMemberStore: Sendable {
    let store: WorkspaceStore
    let workspace: Workspace
    /// False until the first full fetch: the workspace is then only a
    /// placeholder, which the sync engine never uploads.
    let downloaded: Bool
  }

  /// What signing out tells the member about the Watch recording it asked to
  /// end, or nil when there is nothing to say. Only what is known: a request
  /// the Watch got is not a confirmed Health save, and one it didn't get is
  /// reported by the "may still be recording" alert at the app root.
  nonisolated static func signOutWatchMessage(
    _ outcome: WatchWorkoutCoordinator.EndOutcome
  ) -> String? {
    switch outcome {
    case .delivered(save: true):
      "Signing out asked your Apple Watch to end the workout it was recording and save it to Apple Health."
    case .delivered(save: false):
      "Signing out asked your Apple Watch to end the workout it was recording. It won’t be saved to Apple Health, because you discarded it earlier."
    case .nothingToEnd, .notDelivered, .endedOnWatch, .held:
      nil
    }
  }

  @concurrent
  nonisolated static func openMemberStore(
    directory: URL, member: String, catalog: [Exercise]
  ) async throws -> OpenedMemberStore {
    let url = WorkspaceStore.memberStoreURL(directory: directory, memberReference: member)
    func open() async throws -> OpenedMemberStore {
      let store = try WorkspaceStore(url: url, catalog: catalog)
      let placeholder = Workspace(revision: 0, profile: Profile(name: "FORMA member", goal: 4))
      let workspace = try await store.load(seed: placeholder)
      let downloaded = try await store.syncMetadata().serverRevision != nil
      return OpenedMemberStore(store: store, workspace: workspace, downloaded: downloaded)
    }
    let opened: OpenedMemberStore
    do {
      opened = try await open()
    } catch let error as FormaError where error == .corruptStore {
      // The member's copy is only a cache of the account. Set the damaged file
      // aside (it is kept, not deleted) and download a fresh one. Its unsent
      // changes cannot be trusted or sent, so the member is told about them.
      // Read through a read-only connection: the file is evidence.
      let unsent = WorkspaceStore.unsentChanges(inDamagedStoreAt: url)
      // All or nothing, side files first: a new store must never open beside
      // the old store's write-ahead log. If the rename fails, everything stays
      // where it was and opening fails as it did, rather than opening a new
      // store beside half of the old one (review RN2-08). The damaged-store
      // error is what the person is shown, not the rename's.
      do {
        try StoreSetAside.setAside(url, stamp: Int(Date.now.timeIntervalSince1970))
      } catch let setAsideError {
        Logger(subsystem: "dev.raoufabedini.forma", category: "storage").error(
          "Member copy set-aside failed: \(setAsideError.localizedDescription, privacy: .private)")
        throw error
      }
      opened = try await open()
      if unsent != false { SetAsideNotices.shared.record(member: member, certain: unsent == true) }
    }
    try protectFiles(in: directory)
    return opened
  }

  nonisolated static func removeMemberFiles(directory: URL, member: String) {
    let base = WorkspaceStore.memberStoreURL(directory: directory, memberReference: member)
    for suffix in ["", "-wal", "-shm"] {
      try? FileManager.default.removeItem(at: URL(fileURLWithPath: base.path + suffix))
    }
  }

  // MARK: Starting and stopping sync

  func startSync(profile: AccountProfile, store: WorkspaceStore, initial fresh: Bool) {
    guard let environment = accountEnvironment else { return }
    stopSync()
    let generation = syncGeneration
    let engine = AccountSync(
      store: store,
      transport: URLSessionWorkspaceTransport(client: environment.client, member: profile.id))
    sync = engine
    syncStatus = .idle
    retryAttempt = 0
    BackgroundObserver.install(for: self)
    syncObserver = Task { [weak self] in
      for await status in await engine.statusUpdates() {
        guard let self else { return }
        self.syncStatusChanged(status, generation: generation)
      }
    }
    let monitor = ConnectivityMonitor()
    monitor.start { [weak self] in
      Task { @MainActor in
        guard let self, self.syncGeneration == generation else { return }
        if case .waiting = self.syncStatus { await self.syncNow() }
      }
    }
    connectivity = monitor
    Task { [weak self] in await self?.firstSync(generation: generation, fresh: fresh) }
  }

  func stopSync() {
    syncGeneration += 1
    syncObserver?.cancel()
    syncObserver = nil
    retryTask?.cancel()
    retryTask = nil
    connectivity?.stop()
    connectivity = nil
    let previous = sync
    Task { await previous?.stop() }
    sync = nil
    syncStatus = .idle
    retryAttempt = 0
  }

  private func firstSync(generation: Int, fresh: Bool) async {
    guard generation == syncGeneration, let sync else { return }
    let status = fresh ? await sync.initialFetch() : await sync.refresh()
    guard generation == syncGeneration else { return }
    await reloadWorkspaceFromStore(after: status)
    attempted(status, generation: generation)
    if let member = activeMember, let certain = SetAsideNotices.shared.take(member: member) {
      reportFailure(
        "Some changes weren’t sent",
        certain
          ? "This iPhone’s copy of your account couldn’t be read, so FORMA loaded your account again. Changes made on this iPhone that hadn’t been sent yet couldn’t be recovered and weren’t sent. The unreadable copy is kept on this iPhone."
          : "This iPhone’s copy of your account couldn’t be read, so FORMA loaded your account again. If this iPhone had changes that hadn’t been sent yet, they couldn’t be recovered and weren’t sent. The unreadable copy is kept on this iPhone."
      )
    }
    if !fresh { await account.refreshSession() }
  }

  private func syncStatusChanged(_ status: SyncStatus, generation: Int) {
    guard generation == syncGeneration else { return }
    if status != syncStatus { syncStatus = status }
    if case .signedOut(let reason) = status {
      Task { [weak self] in
        guard let self, self.syncGeneration == generation else { return }
        await account.sessionEnded(reason == .accountChanged ? .accountChanged : .sessionEnded)
      }
    }
  }

  /// What a finished attempt means for the next one.
  private func attempted(_ status: SyncStatus, generation: Int) {
    guard generation == syncGeneration else { return }
    switch status {
    case .idle:
      retryAttempt = 0
      retryTask?.cancel()
      retryTask = nil
    case .waiting(let reason):
      scheduleRetry(reason, generation: generation)
    default:
      break
    }
  }

  private func scheduleRetry(_ reason: SyncWaitingReason, generation: Int) {
    let delays: [Double] = [5, 15, 30, 60, 120, 300]
    let seconds: Double
    if case .rateLimited(let after) = reason {
      seconds = max(5, after ?? 60)
    } else {
      seconds = delays[min(retryAttempt, delays.count - 1)]
    }
    retryAttempt += 1
    retryTask?.cancel()
    retryTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(seconds))
      guard !Task.isCancelled, let self, self.syncGeneration == generation else { return }
      await self.syncNow()
    }
  }

  // MARK: Sending and receiving

  /// How long the sets must pause before a workout's changes are sent.
  static let workoutQuiet: Duration = .seconds(20)
  /// The longest a workout change waits to be sent while sets keep coming.
  static let workoutMaximumWait: Duration = .seconds(90)

  /// After every successful local commit (guest or member). Cheap; the network
  /// part runs off the commit path.
  func sendAfterCommit() {
    // A workout finished just now is after the clock Today counts up to.
    refreshTrainingClockIfBehindHistory()
    // Workout saves skip the recovery copy; going to the background updates it.
    BackgroundObserver.install(for: self)
    guard let sync else { return }
    let generation = syncGeneration
    // During a workout, each logged set would otherwise upload the whole
    // workspace. The commit is already durable and marked dirty, so waiting
    // risks nothing; finishing (no active session) sends at once.
    let coalesce = workspace?.active != nil
    Task { [weak self] in
      // The save marked the store dirty in its own transaction; no second write.
      await sync.noteLocalCommit()
      if coalesce {
        await sync.scheduleFlush(after: Self.workoutQuiet, atMost: Self.workoutMaximumWait) {
          [weak self] status in
          await self?.attempted(status, generation: generation)
        }
      } else {
        let status = await sync.flush()
        self?.attempted(status, generation: generation)
      }
    }
  }

  /// The app went to the background. Runs synchronously inside the
  /// notification, so the background time is requested before anything can
  /// suspend the app; the work then runs under it and gives it back on every
  /// path. It brings the recovery copy up to date (a workout's sets skip it),
  /// then sends what is waiting now rather than when the app next opens.
  func appDidEnterBackground() {
    let allowance = BackgroundAllowance(name: "FORMA save")
    let store = store
    let sync = sync
    let generation = syncGeneration
    Task { [weak self] in
      defer { allowance.end() }
      try? await store?.refreshRecoverySnapshot()
      guard let sync, let self, generation == self.syncGeneration,
        let metadata = try? await sync.metadata(), metadata.dirty || metadata.pending != nil
      else { return }
      let status = await sync.flush()
      self.attempted(status, generation: generation)
    }
  }

  /// Fetches the account's copy and sends anything waiting.
  func syncNow() async {
    guard let sync else { return }
    let generation = syncGeneration
    let before = try? await sync.metadata().serverRevision
    let status = await sync.refresh()
    guard generation == syncGeneration else { return }
    let after = try? await sync.metadata().serverRevision
    if workspace == nil || before != after { await reloadWorkspaceFromStore(after: status) }
    attempted(status, generation: generation)
  }

  /// Launch is handled by `load()`; this is every return to the foreground.
  func sceneBecameActive() async {
    refreshTrainingClock()
    // A start that was refused while the app was in the background can succeed now.
    syncLiveActivity(force: true)
    guard activeMember != nil, Date.now.timeIntervalSince(lastForegroundSync) > 5 else { return }
    lastForegroundSync = .now
    await account.refreshSession()
    await syncNow()
  }

  func refreshTrainingClock() {
    trainingNow = .now
    widgets.publish(workspace, at: trainingNow)
  }

  /// Today counts workouts completed up to `trainingNow`. One finished (or
  /// synced in) after the last tick would be left out until the next return to
  /// the app, so move the clock on when the newest workout is later than it.
  /// A workout dated in the future (another device's clock ahead) never
  /// triggers this, or every logged set would republish the widget.
  func refreshTrainingClockIfBehindHistory() {
    guard let newest = history.first else { return }
    let completed = TrainingDate.date(newest)
    guard completed > trainingNow, completed <= .now else { return }
    refreshTrainingClock()
  }

  /// "Try again" on the account loading screen.
  func retryAccountLoad() async {
    guard accountGate != nil else { return }
    accountGate = .loading
    await syncNow()
  }

  /// The open workspace may be older than the store after the sync engine
  /// replaced it. Show the store's copy; until then a save would be refused.
  func reloadWorkspaceFromStore(after status: SyncStatus? = nil) async {
    await mutationGate.acquire()
    defer { mutationGate.release() }
    guard let store, activeMember != nil, let sync else { return }
    do {
      guard try await sync.metadata().serverRevision != nil else {
        if workspace == nil { accountGate = .unavailable(gateMessage(status ?? syncStatus)) }
        return
      }
      let stored = try await store.load(
        seed: Workspace(revision: 0, profile: Profile(name: "FORMA member", goal: 4)))
      if workspace?.revision != stored.revision {
        workspace = stored
        refreshTrainingClockIfBehindHistory()
      }
      if accountGate != nil { accountGate = nil }
    } catch {
      // The copy on this iPhone could not be read: a local storage problem,
      // not the connection or the account.
      if workspace == nil {
        accountGate = .unavailable(
          "Your training saved on this iPhone couldn’t be opened. Nothing was replaced, and your account still has its copy."
        )
      }
    }
  }

  private func gateMessage(_ status: SyncStatus) -> String {
    switch status {
    case .waiting(.offline):
      return "You appear to be offline. Your training will load when you’re back online."
    case .failed(let message): return message
    default: return "Your training couldn’t be loaded from your account right now."
    }
  }

  // MARK: Conflicts

  /// "Reload cloud data": the account's copy replaces this iPhone's unsent edits.
  /// Returns how it ended, so the screen confirms only a real success; nil
  /// when there is no account sync to resolve.
  @discardableResult
  func resolveConflictUsingAccount() async -> SyncStatus? {
    guard let sync else { return nil }
    let generation = syncGeneration
    let status = await sync.resolveConflictUsingAccount()
    guard generation == syncGeneration else { return nil }
    await reloadWorkspaceFromStore(after: status)
    guard generation == syncGeneration else { return nil }
    attempted(status, generation: generation)
    return status
  }

  /// "Keep my version": this iPhone's copy replaces the account's. Returns how
  /// it ended, as `resolveConflictUsingAccount()` does.
  @discardableResult
  func resolveConflictKeepingLocal() async -> SyncStatus? {
    guard let sync else { return nil }
    let generation = syncGeneration
    let status = await sync.resolveConflictKeepingLocal()
    guard generation == syncGeneration else { return nil }
    attempted(status, generation: generation)
    return status
  }

  // MARK: Signing out

  /// True when nothing is left unsent. Gives a send in progress a few seconds.
  func settleBeforeSignOut() async -> Bool {
    guard let sync else { return true }
    Task { _ = await sync.flush() }
    for _ in 0..<24 {
      // The status stream can lag behind a durable commit. Only the store
      // can prove there is nothing left to upload before removing a cache.
      guard let metadata = try? await sync.metadata() else { return false }
      if !metadata.dirty && metadata.pending == nil { return true }
      switch await sync.status {
      case .conflict, .waiting, .failed, .signedOut: return false
      case .idle, .saving: break
      }
      try? await Task.sleep(for: .milliseconds(250))
    }
    return false
  }

  // MARK: Bringing phone training

  /// This iPhone's guest training, and whether to offer it.
  func loadPhoneTraining() async -> (offer: PhoneTrainingOffer, workspace: Workspace?) {
    guard let member = activeMember, let guestStore, let seedWorkspace,
      let directory = accountEnvironment?.storage.directory
    else {
      return (.none, nil)
    }
    do {
      let record = try PhoneTrainingLedger.read(in: directory)
      if let record {
        if record.status == .imported {
          return (record.member == member ? .importedHere : .importedElsewhere, nil)
        }
        if record.member != member { return (.reservedElsewhere, nil) }
      }
      let guest = try await guestStore.load(seed: seedWorkspace)
      guard PhoneTrainingLedger.hasTraining(guest) else {
        return record == nil
          ? (.none, nil)
          : (
            .unavailable(
              "The training you set aside for this account is no longer on this iPhone, so there is nothing to review."
            ), nil
          )
      }
      let summary = PhoneTrainingSummary(
        routines: guest.routines.count, workouts: guest.history.count,
        workoutInProgress: guest.active != nil)
      return (
        record == nil ? .available(summary) : .reservedHere(summary), guest
      )
    } catch {
      return (
        .unavailable(
          "FORMA couldn’t check the training on this iPhone, so it isn’t offered right now. Reopen this screen to try again."
        ),
        nil
      )
    }
  }

  /// The account revision a review of the account's copy is pinned to.
  func reviewedAccountRevision() async -> Int? {
    guard let sync, let metadata = try? await sync.metadata() else { return nil }
    return metadata.serverRevision
  }

  /// Replaces the account's training with this phone's (the website's import
  /// semantics). `reviewedRevision` is the revision the member saved a copy of.
  func bringPhoneTraining(_ phone: Workspace, reviewedRevision: Int?) async -> SyncStatus {
    guard let sync, let member = activeMember,
      let directory = accountEnvironment?.storage.directory
    else {
      return .failed(
        "Your account’s storage isn’t available on this iPhone. Sign out, sign in again, then retry."
      )
    }
    let generation = syncGeneration
    let before = workspace?.revision
    // The account revision the replacement is built on; a confirmed import
    // is acknowledged past it.
    let base = try? await sync.metadata().serverRevision
    let reservation: PhoneTrainingLedger.Record
    do {
      reservation = try PhoneTrainingLedger.reserve(member: member, in: directory)
    } catch {
      return .failed(
        "The import didn’t start, and nothing was changed. Try again; if it keeps failing, restart FORMA first."
      )
    }
    let status = await sync.replaceAccount(with: phone, reviewedRevision: reviewedRevision)
    guard generation == syncGeneration else {
      return .failed("Your signed-in account changed. Review the import again.")
    }
    await reloadWorkspaceFromStore(after: status)
    guard generation == syncGeneration, activeMember == member else {
      return .failed("Your signed-in account changed. Review the import again.")
    }
    // An ownership-finalization error must not strand an already committed
    // account upload: retain the ordinary sync retry behavior independently.
    attempted(status, generation: generation)
    // Marked imported only once the account confirmed it. A conflict or an
    // upload still waiting leaves the same copy on this iPhone, so the local
    // copy alone proves nothing; the reservation stays so this member can
    // review and retry (for example after choosing "Reload cloud data").
    let after = try? await sync.metadata()
    if let current = workspace, current.revision != before, let after,
      AccountSync.replacementConfirmed(
        status, base: base, after: after, local: current, imported: phone)
    {
      do {
        try PhoneTrainingLedger.complete(reservation, in: directory)
      } catch {
        return .failed(
          "Your training may already be in this account, but FORMA couldn’t confirm it. Check Training data to see what is in your account before you try again; importing again replaces it."
        )
      }
      return status
    }
    switch status {
    case .waiting:
      return .failed(
        "Your phone training is saved on this iPhone but hasn’t reached your account yet. Once Sync says Saved, review it here again to finish bringing it in."
      )
    case .idle:
      return .failed(
        "FORMA couldn’t confirm the import. Your phone training is still on this iPhone. Open Sync, wait until it says Saved, then review and import again."
      )
    default:
      return status
    }
  }
}

/// One observer for the app's lifetime, installed on first need, for the
/// member store and the guest store alike. The handler runs on the main queue
/// inside the notification, before the app can be suspended.
@MainActor
private enum BackgroundObserver {
  private static var token: (any NSObjectProtocol)?

  static func install(for model: AppModel) {
    guard token == nil else { return }
    token = NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { [weak model] _ in
      MainActor.assumeIsolated { model?.appDidEnterBackground() }
    }
  }
}

/// Asks iOS for a little time to finish a send after the app leaves the
/// screen, and gives it back as soon as the send ends or the time runs out.
@MainActor
private final class BackgroundAllowance {
  private var identifier: UIBackgroundTaskIdentifier = .invalid

  init(name: String) {
    identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
      // Time is up: the unsent change stays durable and goes on the next open.
      self?.end()
    }
  }

  func end() {
    guard identifier != .invalid else { return }
    UIApplication.shared.endBackgroundTask(identifier)
    identifier = .invalid
  }
}
