import FORMACore
import Foundation
import XCTest

@testable import FORMA

private final class EndSession: MirroredWorkoutSession, @unchecked Sendable {
  private(set) var sent: [WatchWorkoutMessage] = []

  func sendToRemoteWorkoutSession(data: Data) async throws {
    if let message = WatchWorkoutMessage.decode(data) { sent.append(message) }
  }
}

/// Report 2 on the iPhone: the person ended (or discarded) the recording on
/// the Watch, and the FORMA workout must follow without losing a set.
@MainActor
final class WatchEndFinishTests: XCTestCase {
  private let catalog = [
    Exercise(id: "squat", name: "Squat", muscle: "Legs", equipment: "Barbell", description: "")
  ]
  private let recordingID = UUID()
  private let started = Date(timeIntervalSinceNow: -3_600)
  private var key: WatchRecordingKey { WatchRecordingKey(id: recordingID) }

  private func directory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  /// A model with one active workout logged alongside the Watch recording,
  /// with `done` sets ticked. `following`: the mirrored session is live.
  private func model(done: Int, following: Bool = true) async throws -> (AppModel, EndSession) {
    let store = try WorkspaceStore(
      url: try directory().appendingPathComponent("watch-end.sqlite"), catalog: catalog)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    var workspace = Workspace(
      revision: 1,
      active: WorkoutSession(
        id: "watched", name: "Legs", startedAt: AppModel.now - 600_000,
        exercises: [
          SessionEntry(
            exerciseId: "squat",
            sets: [LoggedSet(weight: 40, done: false), LoggedSet(weight: 40, done: false)])
        ]))
    for index in 0..<done {
      workspace = try WorkoutEngine.toggleSet(
        in: workspace, entryIndex: 0, setIndex: index, now: AppModel.now, catalog: catalog)
    }
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: workspace)
    model.watchRecording.remember("watched", recording: key)
    let session = EndSession()
    if following {
      model.watch.follow(session)
      model.watch.apply(
        metrics: WatchMetrics(
          state: .running, startedAt: started, elapsed: 60, recordingID: recordingID),
        from: model.watch.followedInstance)
    }
    return (model, session)
  }

  private func saved(
    _ id: UUID? = nil, elapsed: Double = 1_800
  ) throws -> WatchEndedNotice {
    try XCTUnwrap(
      WatchEndedNotice(
        recordingID: id ?? recordingID, start: nil, discarded: false, elapsed: elapsed,
        averageHeartRate: 130, maxHeartRate: 170, activeEnergy: 250))
  }

  private func settle(_ condition: () -> Bool) async throws {
    for _ in 0..<200 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
  }

  func testEndingOnTheWatchFinishesTheWorkoutWithItsNumbersAndAsksNothingOfTheWatch() async throws {
    let (model, session) = try await model(done: 1)
    model.watch.receivedEndNotice(try saved())
    try await settle { model.workspace?.active == nil }

    XCTAssertNil(model.workspace?.active)
    let finished = try XCTUnwrap(model.workspace?.history.first { $0.id == "watched" })
    XCTAssertEqual(finished.watch?.elapsedSeconds, 1_800)
    XCTAssertEqual(finished.watch?.maxHeartRate, 170)
    XCTAssertTrue(session.sent.isEmpty, "The Watch already saved it: no end is sent back")
    XCTAssertNil(model.watch.unsentEnd, "Nothing is owed to a recording that ended")
    XCTAssertFalse(model.watchRecording.isRecording("watched"))
  }

  func testWithTheWorkoutScreenOpenTheScreenFinishesItAfterSavingWhatIsTyped() async throws {
    let (model, _) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    XCTAssertNotNil(model.watchEndedRequest)
    XCTAssertNotNil(model.workspace?.active, "The screen saves its drafts first")

    await model.finishAfterWatchEnd()
    XCTAssertNil(model.workspace?.active)
    XCTAssertNil(model.watchEndedRequest)
    XCTAssertEqual(model.workspace?.history.count, 1, "One finished workout")
  }

  func testClosingTheWorkoutScreenAfterTheWatchEndedFinishesIt() async throws {
    let (model, _) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    model.workoutPresented = false
    try await settle { model.workspace?.active == nil }
    XCTAssertNil(model.workspace?.active)
    XCTAssertEqual(model.workspace?.history.count, 1)
  }

  func testAFinishTappedAfterTheWatchEndedNeverTellsThePersonTheWatchMayStillRecord() async throws {
    let (model, session) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }

    await model.finish()
    XCTAssertNil(model.workspace?.active)
    XCTAssertNil(model.watch.unsentEnd)
    XCTAssertTrue(session.sent.isEmpty)
    XCTAssertEqual(model.workspace?.history.first?.watch?.elapsedSeconds, 1_800)
  }

  func testDiscardingOnTheWatchLeavesTheWorkoutOpenWithItsSets() async throws {
    let (model, _) = try await model(done: 1)
    model.watch.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingID, start: nil, discarded: true)))
    try await settle { model.watchEndNotice != nil }

    let active = try XCTUnwrap(model.workspace?.active, "Never finished on a discard's say-so")
    XCTAssertEqual(WorkoutEngine.completedSets(active), 1, "The logged set stays")
    XCTAssertEqual(model.watchEndNotice, AppModel.watchDiscardedNotice)
    XCTAssertTrue(model.workspace?.history.isEmpty == true)
    XCTAssertFalse(model.watchRecording.isRecording("watched"), "No Watch recording is owed an end")

    // Finishing it afterwards is the person's own choice, and attaches nothing.
    await model.finish()
    XCTAssertNil(model.workspace?.active)
    XCTAssertNil(model.workspace?.history.first?.watch)
    XCTAssertNil(model.watch.unsentEnd)
  }

  func testEndingOnTheWatchWithNoSetsDoneLeavesTheWorkoutForThePersonToDecide() async throws {
    let (model, _) = try await model(done: 0)
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndNotice != nil }
    XCTAssertNotNil(model.workspace?.active, "Nothing to finish, and no discard made for them")
    XCTAssertEqual(model.watchEndNotice, AppModel.watchEndedEmptyNotice)
  }

  func testAnotherRecordingsEndNeverTouchesThisWorkout() async throws {
    let (model, _) = try await model(done: 1)
    model.watch.receivedEndNotice(try saved(UUID()))
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertNotNil(model.workspace?.active)
    XCTAssertNil(model.watchEndNotice)
  }

  /// A relaunch to deliver the Watch's queued note: the training isn't open yet.
  func testANoteThatArrivesBeforeTheTrainingOpensWaitsForIt() async throws {
    let (opened, _) = try await model(done: 1, following: false)
    let workspace = try XCTUnwrap(opened.workspace)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    model.useCatalogForTesting(catalog)
    model.store = opened.store
    model.watchRecording.remember("watched", recording: key)
    model.watch.receivedEndNotice(try saved())
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(model.pendingWatchEnds.count, 1, "Held while there is no workspace")

    model.workspace = workspace
    try await settle { model.workspace?.active == nil }
    XCTAssertNil(model.workspace?.active)
    XCTAssertTrue(model.pendingWatchEnds.isEmpty)
    XCTAssertEqual(model.workspace?.history.first?.watch?.elapsedSeconds, 1_800)
  }

  /// The iPhone's own Finish or Discard also ends the Watch recording, and
  /// the Watch's note about it must not act on a workout that is already gone.
  func testTheNoteForAnEndTheIPhoneAskedForChangesNothing() async throws {
    let (model, session) = try await model(done: 1)
    await model.finish()
    XCTAssertNil(model.workspace?.active)
    XCTAssertEqual(session.sent.count, 1)
    let history = model.workspace?.history
    model.watch.receivedEndNotice(try saved())
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(model.workspace?.history, history, "Not finished twice")
    XCTAssertNil(model.errorMessage)
  }
}
