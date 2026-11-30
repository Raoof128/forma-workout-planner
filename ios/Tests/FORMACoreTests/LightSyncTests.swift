import CSQLite
import CryptoKit
import Foundation
import XCTest

@testable import FORMACore

/// The account as `server/workspace.ts` now answers it, including the light
/// calls: `?view=revision` and `?ack=minimal`. Built on `FakeServer`, so
/// revisions, replays and conflicts behave exactly as in `AccountSyncTests`.
/// `legacyProbe` makes it an account that predates the probe: it ignores the
/// query and sends the whole workspace.
actor LightServer: LightWorkspaceTransport {
  let inner: FakeServer
  private(set) var probes = 0
  private(set) var saves = 0
  private let legacyProbe: Bool

  init(_ inner: FakeServer, legacyProbe: Bool = false) {
    self.inner = inner
    self.legacyProbe = legacyProbe
  }

  func fetch() async throws -> RemoteWorkspace { try await inner.fetch() }
  func put(_ request: WorkspacePut) async throws -> RemoteWorkspace {
    try await inner.put(request)
  }

  func probeRevision() async throws -> WorkspaceRevisionProbe {
    probes += 1
    if legacyProbe { return .workspace(try await inner.fetch()) }
    return .revision(WorkspaceRevision(revision: await inner.revision))
  }

  func save(_ request: WorkspacePut) async throws -> WorkspaceRevision {
    saves += 1
    let full = try await inner.put(request)
    return WorkspaceRevision(revision: full.revision, updatedAt: full.updatedAt)
  }
}

/// Collects what a scheduled send reports.
actor Reports {
  private(set) var statuses: [SyncStatus] = []
  func add(_ status: SyncStatus) { statuses.append(status) }
}

final class LightSyncTests: XCTestCase, @unchecked Sendable {
  private func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "forma-light-sync-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  private struct Phone {
    var url: URL
    var store: WorkspaceStore
    var server: FakeServer
    var light: LightServer
    var sync: AccountSync
  }

  /// A signed-in phone whose member store holds the account's copy (revision 3).
  private func signedInPhone(legacyProbe: Bool = false) async throws -> Phone {
    let directory = try temporaryDirectory()
    let url = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "member-1")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    _ = try await store.load(seed: Workspace(profile: Profile(name: "Member", goal: 4)))
    var account = Fixtures.workspace()
    account.profile.name = "Account"
    let server = FakeServer(workspace: account, revision: 3)
    let light = LightServer(server, legacyProbe: legacyProbe)
    let ids = OperationIds("light")
    let sync = AccountSync(store: store, transport: light, makeOperationId: { ids.next() })
    let status = await sync.initialFetch()
    XCTAssertEqual(status, .idle)
    return Phone(url: url, store: store, server: server, light: light, sync: sync)
  }

  @discardableResult
  private func edit(_ store: WorkspaceStore, name: String) async throws -> Workspace {
    let current = try await store.load(seed: Workspace())
    var candidate = current
    candidate.profile.name = name
    return try await store.save(candidate, expectedRevision: current.revision, markingDirty: true)
  }

  private func waitUntil(
    timeout: TimeInterval = 5, _ condition: () async -> Bool
  ) async {
    let end = Date.now.addingTimeInterval(timeout)
    while Date.now < end {
      if await condition() { return }
      try? await Task.sleep(nanoseconds: 2_000_000)
    }
    XCTFail("Timed out waiting for the condition")
  }

  // MARK: Returning to the app (OPUS-19 P-03)

  func testRefreshWithNothingChangedDownloadsNothing() async throws {
    let phone = try await signedInPhone()
    let fetchesAfterSignIn = await phone.server.fetches

    let status = await phone.sync.refresh()

    XCTAssertEqual(status, .idle)
    let probes = await phone.light.probes
    let fetches = await phone.server.fetches
    XCTAssertEqual(probes, 1)
    XCTAssertEqual(fetches, fetchesAfterSignIn, "an unchanged account is not downloaded")
  }

  func testRefreshDownloadsOnlyWhenTheAccountMoved() async throws {
    let phone = try await signedInPhone()
    await phone.server.externalEdit(name: "From the website")
    let fetchesBefore = await phone.server.fetches

    let status = await phone.sync.refresh()

    XCTAssertEqual(status, .idle)
    let fetches = await phone.server.fetches
    XCTAssertEqual(fetches, fetchesBefore + 1)
    let local = try await phone.store.load(seed: Workspace())
    XCTAssertEqual(local.profile.name, "From the website")
    let metadata = try await phone.store.syncMetadata()
    XCTAssertEqual(metadata.serverRevision, 4)
  }

  func testRefreshWithUnsentWorkAndAMovedAccountShowsTheAccountsWholeCopy() async throws {
    let phone = try await signedInPhone()
    try await edit(phone.store, name: "Mine")
    await phone.server.externalEdit(name: "Theirs")

    let status = await phone.sync.refresh()

    guard case .conflict(let latest) = status else { return XCTFail("expected a conflict") }
    XCTAssertEqual(latest.revision, 4)
    XCTAssertEqual(latest.workspace.profile.name, "Theirs")
    let puts = await phone.server.puts.count
    XCTAssertEqual(puts, 0, "the conflict is found without uploading")
    let local = try await phone.store.load(seed: Workspace())
    XCTAssertEqual(local.profile.name, "Mine", "the local copy is untouched")
  }

  func testAnAccountThatPredatesTheProbeIsReadInFull() async throws {
    let phone = try await signedInPhone(legacyProbe: true)
    await phone.server.externalEdit(name: "Older account")
    let fetchesBefore = await phone.server.fetches

    let status = await phone.sync.refresh()

    XCTAssertEqual(status, .idle)
    let fetches = await phone.server.fetches
    XCTAssertEqual(fetches, fetchesBefore + 1, "one full read, no second download")
    let local = try await phone.store.load(seed: Workspace())
    XCTAssertEqual(local.profile.name, "Older account")
  }

  // MARK: Saving (OPUS-19 P-02)

  func testASaveIsAcknowledgedWithoutTheWorkspaceEchoedBack() async throws {
    let phone = try await signedInPhone()
    try await edit(phone.store, name: "Logged a set")

    let status = await phone.sync.flush()

    XCTAssertEqual(status, .idle)
    let saves = await phone.light.saves
    XCTAssertEqual(saves, 1, "the minimal acknowledgement is used")
    let metadata = try await phone.store.syncMetadata()
    XCTAssertEqual(metadata, SyncMetadata(serverRevision: 4, dirty: false, pending: nil))
    let stored = await phone.server.workspace
    XCTAssertEqual(stored.profile.name, "Logged a set")
  }

  func testNotingACommitWritesNothingAndShowsSaving() async throws {
    let phone = try await signedInPhone()
    try await edit(phone.store, name: "Saved with the dirty flag")
    let before = try await phone.store.syncMetadata()

    await phone.sync.noteLocalCommit()

    let after = try await phone.store.syncMetadata()
    XCTAssertEqual(after, before)
    XCTAssertTrue(after.dirty)
    let status = await phone.sync.status
    XCTAssertEqual(status, .saving)
  }

  // MARK: Coalescing during a workout

  func testScheduledSendsCoalesceIntoOneUpload() async throws {
    let phone = try await signedInPhone()
    let reports = Reports()
    for index in 1...5 {
      try await edit(phone.store, name: "Set \(index)")
      await phone.sync.noteLocalCommit()
      await phone.sync.scheduleFlush(after: .milliseconds(150), atMost: .seconds(5)) {
        await reports.add($0)
      }
    }
    let early = await phone.light.saves
    XCTAssertEqual(early, 0, "nothing is sent while the edits keep coming")

    await waitUntil { await reports.statuses.count == 1 }

    let statuses = await reports.statuses
    XCTAssertEqual(statuses, [.idle])
    let saves = await phone.light.saves
    XCTAssertEqual(saves, 1, "five edits, one upload")
    let stored = await phone.server.workspace
    XCTAssertEqual(stored.profile.name, "Set 5")
    try? await Task.sleep(nanoseconds: 300_000_000)
    let later = await phone.light.saves
    XCTAssertEqual(later, 1)
  }

  func testASteadyStreamOfEditsIsStillSentByTheDeadline() async throws {
    let phone = try await signedInPhone()
    let reports = Reports()
    let started = Date.now
    // Each edit comes before the quiet period ends, for longer than the bound.
    for index in 1...12 {
      try await edit(phone.store, name: "Set \(index)")
      await phone.sync.scheduleFlush(after: .milliseconds(400), atMost: .milliseconds(300)) {
        await reports.add($0)
      }
      try? await Task.sleep(nanoseconds: 50_000_000)
    }
    await waitUntil { await reports.statuses.isEmpty == false }
    XCTAssertLessThan(Date.now.timeIntervalSince(started), 3)
    let saves = await phone.light.saves
    XCTAssertGreaterThanOrEqual(saves, 1)
  }

  func testAnImmediateSendTakesOverAScheduledOne() async throws {
    let phone = try await signedInPhone()
    let reports = Reports()
    try await edit(phone.store, name: "Last set")
    await phone.sync.scheduleFlush(after: .milliseconds(200), atMost: .seconds(5)) {
      await reports.add($0)
    }
    var scheduled = await phone.sync.hasScheduledFlush
    XCTAssertTrue(scheduled)
    try await edit(phone.store, name: "Finished")

    let status = await phone.sync.flush()

    XCTAssertEqual(status, .idle)
    scheduled = await phone.sync.hasScheduledFlush
    XCTAssertFalse(scheduled)
    try? await Task.sleep(nanoseconds: 400_000_000)
    let saves = await phone.light.saves
    XCTAssertEqual(saves, 1, "the scheduled send was folded into the immediate one")
    let statuses = await reports.statuses
    XCTAssertTrue(statuses.isEmpty, "a cancelled send reports nothing")
  }

  func testAScheduledChangeSurvivesTheAppStoppingBeforeItIsSent() async throws {
    let phone = try await signedInPhone()
    try await edit(phone.store, name: "Logged, then the app was closed")
    await phone.sync.scheduleFlush(after: .seconds(30), atMost: .seconds(60)) { _ in }

    // The app is killed (the engine stops) before the send.
    await phone.sync.stop()
    let saves = await phone.light.saves
    XCTAssertEqual(saves, 0)
    let metadata = try await phone.store.syncMetadata()
    XCTAssertTrue(metadata.dirty, "the change is still recorded as unsent")

    // The next launch's engine over the same file sends it.
    let reopened = try WorkspaceStore(url: phone.url, catalog: Fixtures.catalog)
    let next = AccountSync(store: reopened, transport: phone.light)
    let status = await next.refresh()
    XCTAssertEqual(status, .idle)
    let stored = await phone.server.workspace
    XCTAssertEqual(stored.profile.name, "Logged, then the app was closed")
  }

  // MARK: Phone training import (OPUS-11 F3)

  func testAReplacementRefusedByTheAccountIsNotConfirmedThoughTheLocalCopyMatches() async throws {
    let phone = try await signedInPhone()
    var imported = Fixtures.workspace()
    imported.profile.name = "Phone training"
    let base = try await phone.store.syncMetadata().serverRevision
    await phone.server.externalEdit(name: "Moved on the website")

    let status = await phone.sync.replaceAccount(with: imported, reviewedRevision: base)

    guard case .conflict = status else { return XCTFail("expected a conflict") }
    // What the app used to check: the local copy is the import.
    var local = try await phone.store.load(seed: Workspace())
    var expected = imported
    expected.revision = local.revision
    XCTAssertEqual(local, expected)
    // What it checks now.
    var metadata = try await phone.store.syncMetadata()
    XCTAssertFalse(
      AccountSync.replacementConfirmed(
        status, base: base, after: metadata, local: local, imported: imported))

    // "Reload cloud data" undoes the import on this iPhone: still not confirmed.
    let reloaded = await phone.sync.resolveConflictUsingAccount()
    XCTAssertEqual(reloaded, .idle)
    local = try await phone.store.load(seed: Workspace())
    XCTAssertEqual(local.profile.name, "Moved on the website")
    metadata = try await phone.store.syncMetadata()
    XCTAssertFalse(
      AccountSync.replacementConfirmed(
        reloaded, base: base, after: metadata, local: local, imported: imported))
  }

  func testAReplacementTheAccountAcknowledgedIsConfirmed() async throws {
    let phone = try await signedInPhone()
    var imported = Fixtures.workspace()
    imported.profile.name = "Phone training"
    let base = try await phone.store.syncMetadata().serverRevision

    let status = await phone.sync.replaceAccount(with: imported, reviewedRevision: base)

    XCTAssertEqual(status, .idle)
    let metadata = try await phone.store.syncMetadata()
    let local = try await phone.store.load(seed: Workspace())
    func confirmed(_ status: SyncStatus, _ base: Int?, _ local: Workspace?) -> Bool {
      AccountSync.replacementConfirmed(
        status, base: base, after: metadata, local: local, imported: imported)
    }
    XCTAssertTrue(confirmed(status, base, local))
    XCTAssertFalse(confirmed(.waiting(.offline), base, local))
    XCTAssertFalse(confirmed(status, nil, local))
    XCTAssertFalse(confirmed(status, base, nil))
    var edited = local
    edited.profile.name = "Edited after the import"
    XCTAssertFalse(confirmed(status, base, edited))
  }

  func testAReplacementStillWaitingToBeSentIsNotConfirmed() async throws {
    let phone = try await signedInPhone()
    var imported = Fixtures.workspace()
    imported.profile.name = "Phone training"
    let base = try await phone.store.syncMetadata().serverRevision
    await phone.server.scriptPuts(.offline)

    let status = await phone.sync.replaceAccount(with: imported, reviewedRevision: base)

    XCTAssertEqual(status, .waiting(.offline))
    let metadata = try await phone.store.syncMetadata()
    XCTAssertNotNil(metadata.pending)
    let local = try await phone.store.load(seed: Workspace())
    XCTAssertFalse(
      AccountSync.replacementConfirmed(
        status, base: base, after: metadata, local: local, imported: imported))
  }

  // MARK: Wire

  func testWireReadsTheRevisionFromTheMinimalOrTheFullAnswer() throws {
    let minimal = Data(#"{"revision":7,"updatedAt":"2026-11-30T01:02:03.000004Z"}"#.utf8)
    XCTAssertEqual(
      try WorkspaceWire.decodeRevision(minimal),
      WorkspaceRevision(revision: 7, updatedAt: "2026-11-30T01:02:03.000004Z"))
    XCTAssertEqual(
      try WorkspaceWire.decodeProbe(minimal),
      .revision(WorkspaceRevision(revision: 7, updatedAt: "2026-11-30T01:02:03.000004Z")))

    var workspace = Fixtures.workspace()
    workspace.revision = 7
    let full = try JSONSerialization.data(withJSONObject: [
      "data": try JSONSerialization.jsonObject(with: JSONEncoder().encode(workspace)),
      "revision": 7, "updatedAt": "2026-11-30T01:02:03.000004Z",
    ])
    XCTAssertEqual(try WorkspaceWire.decodeRevision(full).revision, 7)
    guard case .workspace(let remote) = try WorkspaceWire.decodeProbe(full) else {
      return XCTFail("a full answer is a full read")
    }
    XCTAssertEqual(remote.revision, 7)
    XCTAssertEqual(remote.workspace.routines, workspace.routines)

    for bad in [#"{"revision":-1}"#, #"{"updatedAt":"x"}"#, "[]", "not json"] {
      XCTAssertThrowsError(try WorkspaceWire.decodeRevision(Data(bad.utf8)), bad)
      XCTAssertThrowsError(try WorkspaceWire.decodeProbe(Data(bad.utf8)), bad)
    }
    // Data that fails the workspace's own decoding is refused, not ignored.
    XCTAssertThrowsError(
      try WorkspaceWire.decodeProbe(Data(#"{"data":{"version":9},"revision":1}"#.utf8)))
  }

  // MARK: Local store (OPUS-19 P-01, OPUS-10 O10-04)

  func testLoggingASetDoesNotRewriteTheRecoveryCopy() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let seed = try await store.load(seed: Fixtures.workspace())
    var renamed = seed
    renamed.profile.name = "Before the workout"
    let beforeWorkout = try await store.save(renamed, expectedRevision: seed.revision)
    var starting = beforeWorkout
    starting.active = try WorkoutEngine.start(
      routine: starting.routines[0], now: 1_792_440_000_000, catalog: Fixtures.catalog)
    var current = try await store.save(starting, expectedRevision: beforeWorkout.revision)
    for set in 0..<3 {
      let next = try WorkoutEngine.toggleSet(
        in: current, entryIndex: 0, setIndex: set, now: 1_792_440_000_000 + Double(set) * 60_000,
        catalog: Fixtures.catalog)
      current = try await store.save(next, expectedRevision: current.revision)
    }

    // Starting the workout moved the recovery slot on; its sets did not copy
    // the history into it again.
    var previous = try await store.previousSnapshot()
    XCTAssertEqual(previous, beforeWorkout)
    XCTAssertEqual(current.active?.exercises[0].sets.filter(\.done).count, 3)

    // Finishing changes the history, so the slot moves on to the last
    // in-progress commit, exactly as any other change does.
    let finished = try WorkoutEngine.finish(
      current, now: 1_792_440_300_000, catalog: Fixtures.catalog)
    let saved = try await store.save(finished, expectedRevision: current.revision)
    previous = try await store.previousSnapshot()
    XCTAssertEqual(previous, current)
    let reopened = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let loaded = try await reopened.load(seed: Workspace())
    XCTAssertEqual(loaded, saved)
  }

  func testOnlyWorkoutChangedLooksAtEverythingButTheActiveSession() throws {
    let base = Fixtures.active(now: 1_792_440_000_000)
    var started = base
    started.revision += 1
    XCTAssertFalse(
      WorkspaceStore.onlyWorkoutChanged(from: Fixtures.workspace(), to: started),
      "starting a workout moves the recovery copy on")
    var discarded = base
    discarded.active = nil
    XCTAssertFalse(
      WorkspaceStore.onlyWorkoutChanged(from: base, to: discarded),
      "discarding a workout moves the recovery copy on")
    var other = base
    other.active?.id = "another-session"
    XCTAssertFalse(WorkspaceStore.onlyWorkoutChanged(from: base, to: other))
    var next = base
    next.revision += 1
    next.active?.exercises[0].sets[0].done = true
    XCTAssertTrue(WorkspaceStore.onlyWorkoutChanged(from: base, to: next))
    var profile = next
    profile.profile.goal = 6
    XCTAssertFalse(WorkspaceStore.onlyWorkoutChanged(from: base, to: profile))
    var schedule = next
    schedule.schedule = [1]
    XCTAssertFalse(WorkspaceStore.onlyWorkoutChanged(from: base, to: schedule))
    var routines = next
    routines.routines[0].name = "Renamed"
    XCTAssertFalse(WorkspaceStore.onlyWorkoutChanged(from: base, to: routines))
    var history = next
    history.history = [try WorkoutEngine.finish(next, now: 1_792_440_300_000).history[0]]
    history.active = nil
    XCTAssertFalse(WorkspaceStore.onlyWorkoutChanged(from: base, to: history))
  }

  func testResetCommitsEvenWhenARecoveryOriginalCannotBeRemoved() async throws {
    let directory = try temporaryDirectory()
    let url = directory.appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let original = try await store.load(seed: Fixtures.workspace())
    // A recovery original that this process cannot delete.
    let stuck = directory.appendingPathComponent(
      "workspace.sqlite.recovery-\(UUID().uuidString).json", isDirectory: true)
    try FileManager.default.createDirectory(at: stuck, withIntermediateDirectories: false)
    try Data("{}".utf8).write(to: stuck.appendingPathComponent("inner"))
    try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: stuck.path)
    addTeardownBlock {
      try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: stuck.path)
    }
    let removable = directory.appendingPathComponent(
      "workspace.sqlite.recovery-\(UUID().uuidString).json")
    try Data("{}".utf8).write(to: removable)

    // The deletion commits first; removing originals afterwards is best effort.
    let reset = try await store.reset(expectedRevision: original.revision)

    XCTAssertEqual(reset.revision, original.revision + 1)
    XCTAssertEqual(reset.profile.name, "Guest")
    let reopened = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let loaded = try await reopened.load(seed: Fixtures.workspace())
    XCTAssertEqual(loaded, reset)
    XCTAssertFalse(FileManager.default.fileExists(atPath: removable.path))
  }

  // MARK: Recovery copy during a workout (review L-02)

  /// A workout with `sets` logged, saved one set at a time like the app does.
  private func workoutWithSets(_ store: WorkspaceStore, sets: Int) async throws -> (
    beforeWorkout: Workspace, current: Workspace
  ) {
    let seed = try await store.load(seed: Fixtures.workspace())
    var renamed = seed
    renamed.profile.name = "Before the workout"
    let beforeWorkout = try await store.save(renamed, expectedRevision: seed.revision)
    var starting = beforeWorkout
    starting.active = try WorkoutEngine.start(
      routine: starting.routines[0], now: 1_792_440_000_000, catalog: Fixtures.catalog)
    var current = try await store.save(starting, expectedRevision: beforeWorkout.revision)
    for set in 0..<sets {
      let next = try WorkoutEngine.toggleSet(
        in: current, entryIndex: 0, setIndex: set, now: 1_792_440_000_000 + Double(set) * 60_000,
        catalog: Fixtures.catalog)
      current = try await store.save(next, expectedRevision: current.revision)
    }
    return (beforeWorkout, current)
  }

  func testGoingToTheBackgroundPutsTheWorkoutsSetsIntoTheRecoveryCopy() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let (_, current) = try await workoutWithSets(store, sets: 3)

    try await store.refreshRecoverySnapshot()

    let stored = try await store.previousSnapshot()
    let previous = try XCTUnwrap(stored)
    XCTAssertEqual(previous, current)
    XCTAssertEqual(previous.active?.exercises[0].sets.filter(\.done).count, 3)
    // What the recovery export writes ("FORMA last good save.json").
    let exported = try WorkspaceExport.encode(previous)
    let decoded = try JSONDecoder().decode(Workspace.self, from: exported)
    XCTAssertEqual(decoded.active?.exercises[0].sets.filter(\.done).count, 3)
  }

  func testAfterACrashMidWorkoutTheNextBackgroundStillUpdatesTheRecoveryCopy() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let current: Workspace
    do {
      let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
      current = try await workoutWithSets(store, sets: 2).current
    }
    // A new connection (the next launch) does not know the slot was left behind.
    let reopened = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    _ = try await reopened.load(seed: Workspace())
    try await reopened.refreshRecoverySnapshot()
    let previous = try await reopened.previousSnapshot()
    XCTAssertEqual(previous, current)
  }

  func testDiscardingAWorkoutKeepsItsSetsInTheRecoveryCopy() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let (_, current) = try await workoutWithSets(store, sets: 2)
    var discarded = current
    discarded.active = nil

    _ = try await store.save(discarded, expectedRevision: current.revision)

    let previous = try await store.previousSnapshot()
    XCTAssertEqual(previous, current, "the discarded workout's sets stay recoverable")
  }

  func testTheRecoveryCopyIsNeverReplacedWithADamagedSnapshot() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let (beforeWorkout, _) = try await workoutWithSets(store, sets: 2)
    var connection: OpaquePointer?
    XCTAssertEqual(sqlite3_open(url.path, &connection), SQLITE_OK)
    XCTAssertEqual(
      sqlite3_exec(connection, "UPDATE workspace SET snapshot = X'7B62726F6B656E'", nil, nil, nil),
      SQLITE_OK)
    sqlite3_close(connection)

    do {
      try await store.refreshRecoverySnapshot()
      XCTFail("a damaged snapshot must not be copied")
    } catch { XCTAssertEqual(error as? FormaError, .corruptStore) }

    let previous = try await store.previousSnapshot()
    XCTAssertEqual(previous, beforeWorkout)
  }

  func testWithoutAWorkoutTheBackgroundWritesNothing() async throws {
    let url = try temporaryDirectory().appendingPathComponent("workspace.sqlite")
    let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    let seed = try await store.load(seed: Fixtures.workspace())
    var renamed = seed
    renamed.profile.name = "Renamed"
    _ = try await store.save(renamed, expectedRevision: seed.revision)
    let reopened = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
    _ = try await reopened.load(seed: Workspace())

    try await reopened.refreshRecoverySnapshot()

    // The ordinary one-commit-behind recovery copy is kept as it was.
    let previous = try await reopened.previousSnapshot()
    XCTAssertEqual(previous, seed)
  }

  // MARK: Damaged member copy (review L-03)

  private func digest(_ url: URL) -> String? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }

  func testUnsentChangesInADamagedCopyAreReadWithoutWritingToIt() async throws {
    let directory = try temporaryDirectory()
    let url = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "member-9")
    do {
      let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
      let loaded = try await store.load(seed: Fixtures.workspace())
      _ = try await store.replaceWorkspace(with: loaded, serverRevision: 3)
      try await edit(store, name: "Never sent")
    }
    var connection: OpaquePointer?
    XCTAssertEqual(sqlite3_open(url.path, &connection), SQLITE_OK)
    XCTAssertEqual(
      sqlite3_exec(connection, "UPDATE workspace SET snapshot = X'7B62726F6B656E'", nil, nil, nil),
      SQLITE_OK)
    sqlite3_close(connection)
    // The database and its write-ahead log hold the evidence. (Any reader,
    // read-only or not, updates the -shm read marks: an index SQLite rebuilds.)
    let files = [url.path, url.path + "-wal"].map(URL.init(fileURLWithPath:))
    let before = files.map(digest)

    XCTAssertEqual(WorkspaceStore.unsentChanges(inDamagedStoreAt: url), true)

    XCTAssertEqual(files.map(digest), before, "the evidence is not written to")
  }

  func testACleanDamagedCopyReportsNoUnsentChangesAndUnreadableOnesAreUnknown() async throws {
    let directory = try temporaryDirectory()
    let url = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "member-8")
    do {
      let store = try WorkspaceStore(url: url, catalog: Fixtures.catalog)
      let loaded = try await store.load(seed: Fixtures.workspace())
      _ = try await store.replaceWorkspace(with: loaded, serverRevision: 3)
    }
    XCTAssertEqual(WorkspaceStore.unsentChanges(inDamagedStoreAt: url), false)

    let garbage = directory.appendingPathComponent("member-garbage.sqlite")
    try Data("not a database".utf8).write(to: garbage)
    XCTAssertNil(WorkspaceStore.unsentChanges(inDamagedStoreAt: garbage))
    XCTAssertNil(
      WorkspaceStore.unsentChanges(
        inDamagedStoreAt: directory.appendingPathComponent("missing.sqlite")))
  }
}
