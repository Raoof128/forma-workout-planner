import FORMACore
import FORMASurfaces
import Foundation
import SwiftUI
import XCTest

@testable import FORMA

/// An activity left running by an earlier launch, to see whether launch ends it.
private final class LeftoverActivityHost: WorkoutActivityHost {
  var isForeground = true
  var areActivitiesEnabled = true
  var activities: [RunningWorkoutActivity] = []
  private(set) var ended: [String] = []

  func running() -> [RunningWorkoutActivity] { activities }

  func request(
    sessionID: String, ownerEpoch: String, state: WorkoutActivityState, staleDate: Date
  ) throws -> RunningWorkoutActivity {
    let activity = RunningWorkoutActivity(
      id: "new-\(activities.count)", sessionID: sessionID, ownerEpoch: ownerEpoch, state: state,
      phase: .active)
    activities.append(activity)
    return activity
  }

  func update(id: String, state: WorkoutActivityState, staleDate: Date) async {}

  func end(id: String) async {
    activities.removeAll { $0.id == id }
    ended.append(id)
  }

  func phases(of id: String) -> AsyncStream<RunningWorkoutActivity.Phase> { AsyncStream { _ in } }

  func leaveBehind(session: String) {
    let state = WorkoutActivityState(
      .init(
        sessionID: session, title: "Legs", exercise: "Squat", exerciseIndex: 0,
        exerciseCount: 1, nextSetIndex: 0, exerciseSetCount: 1, doneSets: 0, totalSets: 1,
        startedAt: .now, restEnd: nil, restPausedSeconds: nil, restSeconds: 90),
      now: .now)
    activities.append(
      RunningWorkoutActivity(
        id: "left", sessionID: session, ownerEpoch: "any", state: state, phase: .active))
  }
}

/// Launch, the store-failure screen and the app's lifecycle guards.
@MainActor
final class LaunchRecoveryTests: XCTestCase {
  private let catalog = [
    Exercise(id: "squat", name: "Squat", muscle: "Legs", equipment: "Barbell", description: "")
  ]

  private func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  /// Memory only: these tests never touch the app's real defaults (RN-09).
  private func model(host: any WorkoutActivityHost = InertWorkoutActivityHost()) -> AppModel {
    AppModel(
      liveActivity: WorkoutLiveActivityController(host: host),
      watchRecording: WatchRecordingMarker(defaults: nil))
  }

  // MARK: - Failure wording (OPUS-04 F1, OPUS-10 O10-01)

  func testLaunchFailureNeverShowsTheSaveMessageOrSystemText() throws {
    let store = URL(fileURLWithPath: "/tmp/workspace.sqlite")
    let storage = AppModel.launchFailureMessage(
      StoreOpenFailure(store: store, catalog: [], underlying: FormaError.storage("disk I/O error")))
    XCTAssertFalse(storage.contains("Your change could not be saved"), storage)
    XCTAssertFalse(storage.contains("Keep this screen open"), storage)
    XCTAssertFalse(storage.contains("disk I/O"), storage)
    XCTAssertTrue(storage.contains("Nothing on this iPhone has been replaced or deleted."))

    let system = AppModel.launchFailureMessage(NSError(domain: NSCocoaErrorDomain, code: 512))
    XCTAssertFalse(system.contains("NSCocoaErrorDomain"), system)
    XCTAssertFalse(system.contains("couldn’t be completed"), system)

    let decoding: any Error
    do {
      _ = try JSONDecoder().decode(Int.self, from: Data("x".utf8))
      return XCTFail("Expected a decoding error")
    } catch { decoding = error }
    let resource = AppModel.launchFailureMessage(decoding)
    XCTAssertFalse(resource.contains("correct format"), resource)

    let corrupt = AppModel.launchFailureMessage(
      StoreOpenFailure(store: store, catalog: [], underlying: FormaError.corruptStore))
    XCTAssertTrue(corrupt.contains("original is kept"), corrupt)
  }

  // MARK: - Test isolation (OPUS-20 F1)

  func testTestLaunchesNeverTouchTheRealTrainingOrKeychain() {
    let hosted = LaunchIsolation.resolve(
      arguments: [], environment: ["XCTestConfigurationFilePath": "/tmp/run.xctestconfiguration"])
    XCTAssertEqual(hosted, .hostedTests)
    XCTAssertEqual(hosted.directoryName, "FORMA-AppTests")
    XCTAssertTrue(hosted.usesMemorySession)

    let ui = LaunchIsolation.resolve(arguments: ["--ui-testing"], environment: [:])
    XCTAssertEqual(ui, .uiTests)
    XCTAssertEqual(ui.directoryName, "FORMA-UITests")
    XCTAssertTrue(ui.usesMemorySession)

    let member = LaunchIsolation.resolve(arguments: [], environment: [:])
    XCTAssertEqual(member, .standard)
    XCTAssertEqual(member.directoryName, "FORMA")
    XCTAssertFalse(member.usesMemorySession)

    // This very run is hosted in the app, so its launch must be isolated.
    XCTAssertNotEqual(LaunchIsolation.current, .standard)
  }

  // MARK: - Locked launch (OPUS-08 LA-2)

  func testALockedLaunchWaitsForUnlockAndKeepsTheLiveActivity() async {
    let host = LeftoverActivityHost()
    host.leaveBehind(session: "running")
    let model = model(host: host)
    model.protectedDataAvailable = { false }
    await model.load()
    XCTAssertNil(model.loadFailure, "A locked iPhone is not a broken store")
    XCTAssertTrue(model.waitingForProtectedData)
    XCTAssertFalse(model.launched)
    model.syncLiveActivity(force: true)
    await model.liveActivity.settle()
    XCTAssertEqual(host.activities.map(\.sessionID), ["running"])
    XCTAssertTrue(host.ended.isEmpty)
  }

  // MARK: - Launch runs once (OPUS-03 L-2)

  func testLaunchRunsOnceAndLeavesAMissingMemberCopyToTheGate() async throws {
    let model = model()
    await model.load()
    XCTAssertNotNil(model.workspace, "The isolated test store opens: \(model.loadFailure ?? "")")
    XCTAssertTrue(model.launched)
    let store = try XCTUnwrap(model.store)
    // The account-gate state: launched, but no workspace yet.
    model.accountGate = .loading
    model.workspace = nil
    await model.load()
    XCTAssertTrue(model.store === store, "A second load must not open a second store")
    XCTAssertNil(model.loadFailure)
  }

  // MARK: - Recovery export and Start fresh (OPUS-10 O10-01, OPUS-04 F1)

  func testPreservedCopiesExportAndAreSetAsideNotDeleted() async throws {
    let directory = try temporaryDirectory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    let garbage = Data("not a database".utf8)
    try garbage.write(to: store)
    let original = Data(#"{"damaged":true}"#.utf8)
    let recoveryName = "workspace.sqlite.recovery-\(UUID().uuidString).json"
    try original.write(to: directory.appendingPathComponent(recoveryName))

    let out = directory.appendingPathComponent("export", isDirectory: true)
    let copies = try await StoreRecovery.exportCopies(of: store, catalog: catalog, into: out)
    XCTAssertEqual(copies.count, 1, "The preserved snapshot, not the raw database")
    XCTAssertEqual(try Data(contentsOf: copies[0]), original)
    XCTAssertEqual(try Data(contentsOf: store), garbage, "Exporting changes nothing")

    try StoreSetAside.setAside(store, stamp: 42)
    XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    XCTAssertEqual(
      try Data(contentsOf: directory.appendingPathComponent("workspace.sqlite.unreadable-42")),
      garbage)
    // The preserved snapshot keeps its name, so Delete local data and member
    // removal own it (RN-03); it is still exported if the new store fails too.
    XCTAssertEqual(
      try Data(contentsOf: directory.appendingPathComponent(recoveryName)), original)
  }

  func testWithNothingElseKeptTheDatabaseItselfIsExported() async throws {
    let directory = try temporaryDirectory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    try Data("not a database".utf8).write(to: store)
    let copies = try await StoreRecovery.exportCopies(
      of: store, catalog: catalog, into: directory.appendingPathComponent("export"))
    XCTAssertEqual(copies.map(\.lastPathComponent), ["FORMA training store.sqlite"])
  }

  func testRecoveryExportDoesNotResumeAnInterruptedArchive() async throws {
    let directory = try temporaryDirectory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    let journal = directory.appendingPathComponent("workspace.sqlite-journal.unreadable-42")
    let pending = directory.appendingPathComponent("workspace.sqlite.set-aside-pending.json")
    let intent = Data(#"{"version":1,"stamp":42,"suffixes":["-journal",""]}"#.utf8)
    let original = Data("original database".utf8)
    let originalJournal = Data("original journal".utf8)
    try intent.write(to: pending)
    try original.write(to: store)
    try originalJournal.write(to: journal)

    let copies = try await StoreRecovery.exportCopies(
      of: store, catalog: catalog, into: directory.appendingPathComponent("export"))

    XCTAssertEqual(
      copies.map(\.lastPathComponent),
      ["FORMA training store.sqlite", "FORMA training store.sqlite-journal"])
    XCTAssertEqual(try Data(contentsOf: copies[0]), original)
    XCTAssertEqual(try Data(contentsOf: copies[1]), originalJournal)
    XCTAssertEqual(try Data(contentsOf: store), original)
    XCTAssertEqual(try Data(contentsOf: journal), originalJournal)
    XCTAssertEqual(try Data(contentsOf: pending), intent)
    XCTAssertFalse(FileManager.default.fileExists(atPath: store.path + ".unreadable-42"))
  }

  func testOnlyDismissalOfTheMemberRecoveryAlertAcknowledgesTheNotice() throws {
    let directory = try temporaryDirectory()
    let member = WorkspaceStore.memberStoreURL(directory: directory, memberReference: "member")
    try Data("original database".utf8).write(to: member)
    try StoreSetAside.setAside(member, stamp: 42, memberNotice: .confirmed)
    let model = model()
    model.reportMemberRecoveryNotice(.confirmed, for: member)
    model.reportFailure("Another alert", "Unrelated failure")

    model.dismissFailureAlert()
    XCTAssertNil(model.errorMessage)
    XCTAssertEqual(try StoreSetAside.memberNotice(for: member), .confirmed)

    model.reportMemberRecoveryNotice(.confirmed, for: member)
    model.dismissFailureAlert()
    XCTAssertNil(try StoreSetAside.memberNotice(for: member))
  }

  func testTheLastGoodSaveExportsAsABackup() async throws {
    let directory = try temporaryDirectory()
    let url = directory.appendingPathComponent("workspace.sqlite")
    do {
      let store = try WorkspaceStore(url: url, catalog: catalog)
      let first = try await store.load(
        seed: Workspace(revision: 1, profile: Profile(name: "Before the edit", goal: 4)))
      // An edit is saved at the revision it was made from (the store advances
      // it), so the seed becomes the previous, last good save.
      var next = first
      next.profile.name = "After the edit"
      _ = try await store.save(next, expectedRevision: first.revision)
    }
    let copies = try await StoreRecovery.exportCopies(
      of: url, catalog: catalog, into: directory.appendingPathComponent("export"))
    XCTAssertEqual(copies.map(\.lastPathComponent), ["FORMA last good save.json"])
    let exported = String(decoding: try Data(contentsOf: copies[0]), as: UTF8.self)
    XCTAssertTrue(exported.contains("Before the edit"), "The save before the latest one")
    XCTAssertFalse(exported.contains("After the edit"))
  }

  // MARK: - The Watch's final reading (OPUS-03 L-3, OPUS-10 O10-03)

  private func finishedWorkspace() throws -> Workspace {
    var workspace = Workspace(
      revision: 1,
      active: WorkoutSession(
        id: "done", name: "Legs", startedAt: AppModel.now - 600_000,
        exercises: [SessionEntry(exerciseId: "squat", sets: [LoggedSet(weight: 40, done: false)])]))
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: AppModel.now, catalog: catalog)
    return try WorkoutEngine.finish(workspace, now: AppModel.now, catalog: catalog, watch: nil)
  }

  private let recording = Date(timeIntervalSinceNow: -3_600)
  private let recordingID = UUID()
  private var recordingKey: WatchRecordingKey { WatchRecordingKey(id: recordingID, start: recording) }
  /// What the marker keeps of it: the identifier alone (RL2-02).
  private var storedKey: WatchRecordingKey { WatchRecordingKey(id: recordingID) }

  func testAFinalWatchReadingIsKeptUntilItSavesAndRaisesNoAlert() async throws {
    let model = model()
    let finished = try finishedWorkspace()
    model.workspace = finished
    model.watchSummaryTarget = WatchSummaryTarget(
      sessionID: "done", owner: model.storeIdentity, recording: recordingKey, instance: nil)
    let summary = WorkoutWatchSummary(elapsedSeconds: 600, averageHeartRate: 120)

    // No store to write to, as when the iPhone is locked: nothing is lost.
    await model.storeFinalWatchSummary(summary, recording: recordingKey, instance: nil)
    XCTAssertEqual(model.watchSummaryTarget?.sessionID, "done")
    XCTAssertEqual(model.unsavedWatchSummary?.summary, summary)
    XCTAssertNil(model.errorMessage, "A background write the person didn't ask for raises no alert")

    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("summary.sqlite"), catalog: catalog)
    model.store = store
    model.workspace = try await store.load(seed: finished)
    await model.retryUnsavedWatchSummary()
    XCTAssertNil(model.watchSummaryTarget)
    XCTAssertNil(model.unsavedWatchSummary)
    XCTAssertEqual(model.workspace?.history.first { $0.id == "done" }?.watch, summary)
  }

  /// RN-02: a different recording's final numbers never land on this workout.
  func testAnotherRecordingsReadingNeverLandsOnAFinishedWorkout() async throws {
    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("other.sqlite"), catalog: catalog)
    let model = model()
    model.store = store
    model.workspace = try await store.load(seed: try finishedWorkspace())
    model.watchSummaryTarget = WatchSummaryTarget(
      sessionID: "done", owner: model.storeIdentity, recording: recordingKey, instance: nil)

    let later = WorkoutWatchSummary(elapsedSeconds: 1_800, averageHeartRate: 150)
    await model.storeFinalWatchSummary(
      later, recording: WatchRecordingKey(id: UUID(), start: recording.addingTimeInterval(1_800)),
      instance: nil)
    XCTAssertNil(model.workspace?.history.first { $0.id == "done" }?.watch)
    XCTAssertNil(model.watchSummaryTarget, "Its own reading is not coming any more")
    XCTAssertNil(model.unsavedWatchSummary)
  }

  /// OPUS-23 O23-02: a recording discarded on the Watch after its final
  /// reading was stored leaves no numbers on the workout, in the store too.
  func testADiscardedRecordingsStoredSummaryIsRemoved() async throws {
    let directory = try temporaryDirectory()
    let url = directory.appendingPathComponent("discarded.sqlite")
    let store = try WorkspaceStore(url: url, catalog: catalog)
    let model = model()
    model.store = store
    model.workspace = try await store.load(seed: try finishedWorkspace())
    let target = WatchSummaryTarget(
      sessionID: "done", owner: model.storeIdentity, recording: recordingKey, instance: nil)
    model.watchSummaryTarget = target
    model.lastWatchSummaryTarget = target
    let summary = WorkoutWatchSummary(elapsedSeconds: 600, averageHeartRate: 120)
    await model.storeFinalWatchSummary(summary, recording: recordingKey, instance: nil)
    XCTAssertEqual(model.workspace?.history.first { $0.id == "done" }?.watch, summary)

    // Another recording's discard leaves it alone.
    await model.removeDiscardedWatchSummary(
      recording: WatchRecordingKey(id: UUID(), start: recording.addingTimeInterval(3_600)),
      instance: nil)
    XCTAssertEqual(model.workspace?.history.first { $0.id == "done" }?.watch, summary)

    await model.removeDiscardedWatchSummary(recording: recordingKey, instance: nil)
    XCTAssertNil(model.workspace?.history.first { $0.id == "done" }?.watch)
    let reopened = try WorkspaceStore(url: url, catalog: catalog)
    let saved = try await reopened.load(seed: Workspace())
    XCTAssertNil(saved.history.first { $0.id == "done" }?.watch, "Removed in the store too")
    XCTAssertNil(model.unremovedWatchSummary)
  }

  /// R5-01: the Watch's queued discard notice, arriving after the session
  /// has ended, still removes the stored summary from the workout.
  func testTheWatchsDiscardNoticeRemovesTheStoredSummary() async throws {
    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("notice.sqlite"), catalog: catalog)
    let model = model()
    model.store = store
    model.workspace = try await store.load(seed: try finishedWorkspace())
    let target = WatchSummaryTarget(
      sessionID: "done", owner: model.storeIdentity, recording: storedKey, instance: nil)
    model.watchSummaryTarget = target
    model.lastWatchSummaryTarget = target
    let summary = WorkoutWatchSummary(elapsedSeconds: 600, averageHeartRate: 120)
    await model.storeFinalWatchSummary(summary, recording: recordingKey, instance: nil)
    XCTAssertEqual(model.workspace?.history.first { $0.id == "done" }?.watch, summary)

    let notice = try XCTUnwrap(WatchDiscardNotice(recordingID: recordingID, start: nil))
    model.watch.receivedDiscardNotice(notice)
    for _ in 0..<200 where model.workspace?.history.first(where: { $0.id == "done" })?.watch != nil {
      try await Task.sleep(for: .milliseconds(10))
    }
    XCTAssertNil(model.workspace?.history.first { $0.id == "done" }?.watch)
  }

  /// R6-01: End and Save on the Watch fails, the person discards there, the
  /// discard notice arrives before any workout is bound, then Finish on the
  /// iPhone: the workout keeps none of that recording's numbers.
  func testAFinishAfterTheWatchsDiscardNoticeAttachesNoSummary() async throws {
    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("notice-first.sqlite"), catalog: catalog)
    let model = model()
    var workspace = Workspace(
      revision: 1,
      active: WorkoutSession(
        id: "watched", name: "Legs", startedAt: AppModel.now - 600_000,
        exercises: [SessionEntry(exerciseId: "squat", sets: [LoggedSet(weight: 40, done: false)])]))
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: AppModel.now, catalog: catalog)
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: workspace)
    model.watchRecording.remember("watched", recording: recordingKey)
    var reported: [WorkoutWatchSummary] = []
    model.watch.onRecordingEnded = { summary, _, _ in reported.append(summary) }

    let session = RecordingSession()
    model.watch.follow(session)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: recording, elapsed: 60, heartRate: 150, averageHeartRate: 140,
        recordingID: recordingID),
      from: model.watch.followedInstance)
    // The Watch's save failed: its final reading says ended, not discarded.
    model.watch.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: recording, elapsed: 600, averageHeartRate: 140,
        recordingID: recordingID),
      from: model.watch.followedInstance)
    XCTAssertEqual(reported.count, 1)
    // "Discard recording" on the Watch; only the queued notice arrives.
    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingID, start: nil)))
    XCTAssertNil(model.watch.summary(of: recordingKey))

    await model.finish()
    XCTAssertNil(model.workspace?.active)
    XCTAssertNil(model.workspace?.history.first { $0.id == "watched" }?.watch)
    XCTAssertNil(model.watchSummaryTarget, "Nothing from a discarded recording is waited for")
    XCTAssertEqual(
      session.sent, [.end(save: false, recording: recordingID)],
      "Finish never asks the Watch to save a recording it discarded")
  }

  /// R6-02: a notice naming a recording only by its start settles ends for
  /// that very recording, never an end that didn't know its recording.
  func testAStartOnlyNoticeNeverSettlesAnEndByGuess() async throws {
    let model = model()
    await model.watch.end(save: false, recordingExpected: true, expectedRecording: nil)
    XCTAssertEqual(model.watch.unsentEnds.count, 1)
    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: nil, start: recording)))
    XCTAssertEqual(model.watch.unsentEnds.count, 1, "Left to that recording's own snapshots")

    // A recording that started after that first request, named by its start.
    let later = Date.now.addingTimeInterval(60)
    await model.watch.end(
      save: false, recordingExpected: true, expectedRecording: WatchRecordingKey(start: later))
    XCTAssertEqual(model.watch.unsentEnds.count, 2)
    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: nil, start: later)))
    XCTAssertEqual(model.watch.unsentEnds.count, 1, "The end for that start is settled")
    XCTAssertFalse(model.watch.unsentEnds[0].recording.isKnown)
  }

  // MARK: - Finish after this app lost the Watch's session (OPUS-05 W-05)

  func testFinishAfterARelaunchTellsThePersonTheWatchMayStillRecord() async throws {
    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("finish.sqlite"), catalog: catalog)
    let model = model()
    var workspace = Workspace(
      revision: 1,
      active: WorkoutSession(
        id: "watched", name: "Legs", startedAt: AppModel.now - 600_000,
        exercises: [SessionEntry(exerciseId: "squat", sets: [LoggedSet(weight: 40, done: false)])]))
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: AppModel.now, catalog: catalog)
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: workspace)
    model.watchRecording.remember("watched", recording: recordingKey)
    XCTAssertEqual(model.watch.phase, .idle, "Relaunched: this iPhone isn't following the Watch")

    await model.finish()
    XCTAssertNil(model.workspace?.active)
    let unsent = try XCTUnwrap(model.watch.unsentEnd, "The person is told to end it on the Watch")
    XCTAssertTrue(unsent.save)
    XCTAssertEqual(unsent.recording, recordingKey, "Owed to that recording only")
    XCTAssertTrue(unsent.notice.contains("isn't connected"), unsent.notice)
    XCTAssertEqual(model.watchSummaryTarget?.recording, recordingKey)
    XCTAssertFalse(model.watchRecording.isRecording("watched"))
    XCTAssertEqual(
      model.watchRecording.unsentEnd?.pending, unsent.pending,
      "The workout is forgotten; the end the Watch didn't get is kept (RN2-02)")
  }

  /// RN2-02: a Discard the Watch never got outlives the app being terminated,
  /// reaches its recording when it mirrors again, and a later Finish of that
  /// recording never saves it.
  func testAnUnsentDiscardOutlivesARelaunch() async throws {
    let name = "forma-relaunch-\(UUID().uuidString)"
    addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    let before = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: defaults))
    await before.watch.end(save: false, recordingExpected: true, expectedRecording: recordingKey)
    XCTAssertEqual(before.watch.unsentEnd?.save, false)

    // iOS terminated the app; this is the next launch.
    let after = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: defaults))
    let restored = try XCTUnwrap(after.watch.unsentEnd, "Still owed after the relaunch")
    XCTAssertFalse(restored.save)
    XCTAssertEqual(restored.recording, recordingKey)

    // The recording mirrors again, and the person starts a FORMA workout
    // alongside it; its Finish still discards, never saves.
    let session = RecordingSession()
    session.fails = true
    after.watch.follow(session)
    after.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: recording, elapsed: 60, recordingID: recordingID),
      from: after.watch.followedInstance)
    await after.watch.resend?.value
    XCTAssertEqual(after.watch.unsentEnd?.save, false, "The resend failed: still owed")
    session.fails = false
    await after.watch.end(save: true)
    XCTAssertEqual(session.sent, [.end(save: false, recording: recordingID)])
    XCTAssertNotNil(after.watch.unsentEnd, "Mirrored delivery does not acknowledge the discard")
    after.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingID, start: nil)))
    XCTAssertNil(after.watch.unsentEnd)
    XCTAssertNil(WatchRecordingMarker(defaults: defaults).unsentEnd, "Nothing left to keep")
  }

  /// RN3-03: a launch before the first unlock reads the app's defaults as
  /// empty; the owed ends are read again once protected data is available.
  func testOwedWatchEndsAreReadAgainAfterTheFirstUnlock() async throws {
    let name = "forma-unlock-\(UUID().uuidString)"
    addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: defaults))
    XCTAssertNil(model.watch.unsentEnd, "Nothing readable at this launch")

    // What the earlier run kept, readable now that the iPhone is unlocked.
    let owed = PendingWatchEnd(recording: storedKey, save: false, requestedAt: recording)
    WatchRecordingMarker(defaults: defaults).keepOwedState(
      [OwedWatchEnd(pending: owed, acknowledged: true)], reportUnread: false)
    await model.protectedDataBecameAvailable()
    XCTAssertEqual(model.watch.unsentEnd?.pending, owed)
    XCTAssertEqual(model.watch.unsentEnd?.acknowledged, true)
  }

  /// RN3-04: a report that a Discard never arrived is kept until it is read,
  /// even if the app is terminated first.
  func testAnUnreadDiscardReportOutlivesARelaunch() async throws {
    let name = "forma-report-\(UUID().uuidString)"
    addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
    let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
    let before = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: defaults))
    await before.watch.end(save: false, recordingExpected: true, expectedRecording: recordingKey)
    // The recording ends on the Watch without the Discard: maybe saved.
    before.watch.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: recording, elapsed: 600, recordingID: recordingID))
    XCTAssertNotNil(before.watch.endReport)
    XCTAssertNil(before.watch.unsentEnd)

    let after = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: defaults))
    XCTAssertEqual(after.watch.endReport, WatchWorkoutCoordinator.unsentDiscardReport)
    after.watch.acknowledgeEndReport()
    XCTAssertFalse(WatchRecordingMarker(defaults: defaults).owedState.reportUnread)
    XCTAssertNil(defaults.string(forKey: "watchRecordingSessionID"), "Nothing left to keep")
  }

  /// RN2-04: a FORMA workout finished while the Watch is only saving an earlier
  /// recording takes neither that recording's reading nor its final one.
  func testAFinishWhileTheWatchSavesAnEarlierRecordingTakesNoneOfItsNumbers() async throws {
    let directory = try temporaryDirectory()
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("ending.sqlite"), catalog: catalog)
    let model = model()
    var workspace = Workspace(
      revision: 1,
      active: WorkoutSession(
        id: "phone", name: "Legs", startedAt: AppModel.now - 600_000,
        exercises: [SessionEntry(exerciseId: "squat", sets: [LoggedSet(weight: 40, done: false)])]))
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: AppModel.now, catalog: catalog)
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: workspace)
    let earlier = RecordingSession()
    model.watch.follow(earlier)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: recording, elapsed: 60, heartRate: 150, averageHeartRate: 140,
        recordingID: recordingID),
      from: model.watch.followedInstance)
    model.watch.didChange(to: .stopped, from: earlier)
    XCTAssertEqual(model.watch.phase, .ending)

    await model.finish()
    XCTAssertNil(model.workspace?.history.first { $0.id == "phone" }?.watch)
    XCTAssertNil(model.watchSummaryTarget, "Not this workout's recording")
  }

  /// RL2-02: signing out forgets the departing member's workout marker, and
  /// keeps an end the Watch never got, so a discarded recording is still
  /// discarded when it reconnects.
  func testSigningOutForgetsTheWorkoutMarkerButNotAnOwedEnd() async {
    let model = model()
    model.watchRecording.remember("members-workout", recording: recordingKey)
    await model.watch.end(save: false, recordingExpected: true, expectedRecording: recordingKey)
    XCTAssertNotNil(model.watchRecording.unsentEnd)

    await model.accountDidSignOut(removeLocalCopy: false)
    XCTAssertFalse(model.watchRecording.isRecording("members-workout"))
    XCTAssertEqual(model.watchRecording.unsentEnd?.pending.save, false)
    XCTAssertEqual(model.watch.unsentEnd?.save, false)
  }

  func testTheRecordingMarkerHoldsOneSessionAndItsRecording() {
    let marker = WatchRecordingMarker(defaults: nil)
    XCTAssertFalse(marker.isRecording("a"))
    marker.remember("a", recording: recordingKey)
    XCTAssertTrue(marker.isRecording("a"))
    XCTAssertEqual(marker.recording(for: "a"), recordingKey)
    XCTAssertNil(marker.recording(for: "b"))
    XCTAssertFalse(marker.isRecording("b"))
    marker.remember("c", recording: nil)
    XCTAssertTrue(marker.isRecording("c"))
    XCTAssertNil(marker.recording(for: "c"))
    let owed = PendingWatchEnd(recording: recordingKey, save: false, requestedAt: .now)
    marker.unsentEnd = (owed, false)
    marker.forget()
    XCTAssertFalse(marker.isRecording("c"))
    XCTAssertEqual(marker.unsentEnd?.pending.recording, recordingKey)
    XCTAssertEqual(marker.unsentEnd?.pending.save, false, "Forgetting the workout keeps the end")
    marker.unsentEnd = nil
    XCTAssertNil(marker.unsentEnd)
  }

  /// The stored value is one key, readable by the format an earlier build wrote.
  func testTheMarkerKeepsItsOneKey() {
    let name = "forma-marker-\(UUID().uuidString)"
    addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
    let defaults = UserDefaults(suiteName: name)!
    defaults.set("old-session", forKey: "watchRecordingSessionID")
    let marker = WatchRecordingMarker(defaults: defaults)
    XCTAssertTrue(marker.isRecording("old-session"))
    marker.remember("s", recording: recordingKey)
    marker.unsentEnd = (PendingWatchEnd(recording: recordingKey, save: false, requestedAt: .now), true)
    XCTAssertEqual(marker.unsentEnd?.acknowledged, true)
    let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("watchRecording") }
    XCTAssertEqual(keys, ["watchRecordingSessionID"])
  }

  // MARK: - Hosted test runs leave the real app state alone (RN-09)

  func testHostedTestsUseNoRealDefaultsOrWidgetFile() throws {
    XCTAssertNil(WatchRecordingMarker.defaultStore(isolation: .hostedTests))
    XCTAssertTrue(WatchRecordingMarker.defaultStore(isolation: .standard) === UserDefaults.standard)
    let group = URL(fileURLWithPath: "/private/var/group.example")
    let real = try XCTUnwrap(WidgetSnapshotBridge.snapshotURL(group: group, isolation: .standard))
    XCTAssertTrue(real.path.hasPrefix(group.path))
    let test = try XCTUnwrap(
      WidgetSnapshotBridge.snapshotURL(group: group, isolation: .hostedTests))
    XCTAssertFalse(test.path.hasPrefix(group.path), "Never the file the real widget reads")
    XCTAssertNil(WidgetSnapshotBridge.snapshotURL(group: nil, isolation: .standard))
  }

  // MARK: - App-switcher snapshot (OPUS-14 S14-01)

  func testThePrivacyCoverIsUpWheneverTheAppIsNotActive() {
    XCTAssertTrue(PrivacyShield.covers(.inactive))
    XCTAssertTrue(PrivacyShield.covers(.background))
    // RN-10: the keyboard window sits above the cover, so it is put away on
    // the way to the background (not for Control Center's `.inactive`).
    XCTAssertTrue(PrivacyShield.dismissesKeyboard(.background))
    XCTAssertFalse(PrivacyShield.dismissesKeyboard(.inactive))
    XCTAssertFalse(PrivacyShield.dismissesKeyboard(.active))
    XCTAssertFalse(PrivacyShield.covers(.active))
  }

  // MARK: - Start sheet (OPUS-04 F4, F5)

  func testTheStartSheetCannotBeCancelledWhileAStartIsSaving() {
    XCTAssertFalse(StartWorkoutSheet.canDismiss(starting: true, opening: false))
    XCTAssertFalse(StartWorkoutSheet.canDismiss(starting: false, opening: true))
    XCTAssertTrue(StartWorkoutSheet.canDismiss(starting: false, opening: false))
  }

  func testAStartFailureShownInTheSheetIsTakenFromTheRootAlert() {
    XCTAssertEqual(StartWorkoutSheet.inlineFailure(for: "Not saved."), "Not saved.")
    XCTAssertNil(StartWorkoutSheet.inlineFailure(for: nil), "Clearing it shows nothing")
    XCTAssertNil(StartWorkoutSheet.inlineFailure(for: ""))
  }
}

/// A mirrored session stand-in for these tests (the coordinator tests keep their own).
private final class RecordingSession: MirroredWorkoutSession, @unchecked Sendable {
  var fails = false
  private(set) var sent: [WatchWorkoutMessage] = []

  func sendToRemoteWorkoutSession(data: Data) async throws {
    if fails { throw CocoaError(.featureUnsupported) }
    if let message = WatchWorkoutMessage.decode(data) { sent.append(message) }
  }
}
