import FORMACore
import Foundation
import XCTest

@testable import FORMA

private final class EndSession: MirroredWorkoutSession, @unchecked Sendable {
  var fails = false
  private(set) var sent: [WatchWorkoutMessage] = []

  func sendToRemoteWorkoutSession(data: Data) async throws {
    if fails { throw CocoaError(.featureUnsupported) }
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
  private func model(
    done: Int, following: Bool = true, marker: WatchRecordingMarker? = nil
  ) async throws -> (AppModel, EndSession) {
    let store = try WorkspaceStore(
      url: try directory().appendingPathComponent("watch-end.sqlite"), catalog: catalog)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: marker ?? WatchRecordingMarker(defaults: nil))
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

  /// Exercise the same reviewed start ticket as the Watch sheet.
  private func begin(
    _ routine: Routine, on model: AppModel, alongside target: AppModel.WatchStartTarget?
  ) async throws {
    if model.workspace?.routines.contains(routine) != true {
      let saved = await model.commit { $0.routines.append(routine) }
      XCTAssertTrue(saved)
    }
    let workspace = try XCTUnwrap(model.workspace)
    let request = try WorkoutStart(
      source: routine, restSeconds: workspace.profile.restSeconds, owner: model.storeIdentity,
      epoch: model.widgets.epoch)
    model.pendingStart = request
    if target != nil { XCTAssertTrue(model.approveWatchLink(for: request)) }
    await model.startPending(request, alongside: target)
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

  func testSupersededWatchFinishLeavesTheCurrentRequestPendingAfterWaiting() async throws {
    let (model, _) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    let request = try XCTUnwrap(model.watchEndedRequest)
    let replacement = WatchEndedRequest(sessionID: request.sessionID, event: request.event)

    await model.mutationGate.acquire()
    let finishing = Task { await model.finishAfterWatchEnd() }
    do {
      try await settle { model.pendingMutations > 0 }
      XCTAssertGreaterThan(model.pendingMutations, 0)
    } catch {
      model.mutationGate.release()
      throw error
    }
    model.watchEndedRequest = replacement
    model.mutationGate.release()
    await finishing.value

    XCTAssertEqual(model.watchEndedRequest, replacement)
    XCTAssertEqual(model.workspace?.active?.id, request.sessionID)
    XCTAssertTrue(model.workspace?.history.isEmpty == true)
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
  func testTheNoteForAnEndTheIPhoneAskedForAttachesOnlyTheConfirmedSummary() async throws {
    let (model, session) = try await model(done: 1)
    await model.finish()
    XCTAssertNil(model.workspace?.active)
    XCTAssertEqual(session.sent.count, 1)
    XCTAssertNil(model.workspace?.history.first?.watch)
    model.watch.receivedEndNotice(try saved())
    try await settle { model.workspace?.history.first?.watch?.elapsedSeconds == 1_800 }
    // The receipt updates that one finished workout.
    XCTAssertEqual(model.workspace?.history.count, 1)
    XCTAssertNil(model.workspace?.active)
    XCTAssertEqual(model.workspace?.history.first?.watch?.elapsedSeconds, 1_800)
    XCTAssertNil(model.errorMessage)
  }

  func testOlderWatchReceiptFencesAnAccountReplacementItLoadsIntoTheEditor() async throws {
    let (model, _) = try await model(done: 1)
    let store = try XCTUnwrap(model.store)
    let finished = await model.finish()
    XCTAssertTrue(finished)
    var next = try XCTUnwrap(model.workspace)
    next.active = WorkoutSession(
      id: "next-workout", name: "Legs", startedAt: AppModel.now,
      exercises: [
        SessionEntry(
          exerciseId: "squat",
          sets: [LoggedSet(weight: 30, reps: 5), LoggedSet(weight: 40, reps: 8)])
      ])
    let started = await model.commit { $0.active = next.active }
    XCTAssertTrue(started)
    let original = try XCTUnwrap(model.workspace)
    let basis = WorkoutDraftBasis(
      sessionID: "next-workout", reloadGeneration: model.workoutReloadGeneration)

    var replacement = original
    replacement.active?.exercises[0].sets.swapAt(0, 1)
    let savedRemotely = try await store.replaceWorkspace(with: replacement, serverRevision: 3)
    XCTAssertNotNil(savedRemotely)
    XCTAssertTrue(basis.matches(model.workspace, generation: model.workoutReloadGeneration))

    model.watch.receivedEndNotice(try saved())
    try await settle { model.workspace?.history.first?.watch != nil }
    XCTAssertEqual(model.workspace?.history.first?.watch?.elapsedSeconds, 1_800)
    XCTAssertEqual(model.workspace?.active?.exercises, replacement.active?.exercises)
    XCTAssertFalse(basis.matches(model.workspace, generation: model.workoutReloadGeneration))
  }

  func testAConfirmedReceiptQueuedBehindFinishStillAttachesOnce() async throws {
    let (model, session) = try await model(done: 1)
    let store = try XCTUnwrap(model.store)
    let notice = try saved()
    await model.mutationGate.acquire()
    let finishing = Task { await model.finish() }
    do {
      try await settle { model.pendingMutations > 0 }
    } catch {
      model.mutationGate.release()
      throw error
    }
    model.watch.receivedEndNotice(notice)
    model.mutationGate.release()
    let finished = await finishing.value
    XCTAssertTrue(finished)
    try await settle { model.workspace?.history.first?.watch?.elapsedSeconds == 1_800 }

    let savedWorkout = try await store.load(seed: Workspace())
    XCTAssertEqual(savedWorkout.history.count, 1)
    XCTAssertEqual(savedWorkout.history.first?.watch?.elapsedSeconds, 1_800)
    XCTAssertTrue(session.sent.isEmpty, "The Watch already confirmed its save")
    model.watch.receivedEndNotice(notice)
    let repeated = try await store.applyWatchSummaryReceipt(
      recording: key, summary: WorkoutWatchSummary(elapsedSeconds: 300), markingDirty: false)
    XCTAssertNil(repeated, "The receipt consumed the binding")
  }

  func testAFailedWatchSaveAndLaterDiscardNeverWriteAProvisionalSummary() async throws {
    let (model, session) = try await model(done: 1)
    let store = try XCTUnwrap(model.store)
    let finished = await model.finish()
    XCTAssertTrue(finished)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: started, elapsed: 600, averageHeartRate: 140,
        recordingID: recordingID),
      from: model.watch.followedInstance)
    model.watch.didChange(to: .ended, from: session)
    let beforeDiscard = try await store.load(seed: Workspace())
    XCTAssertNil(beforeDiscard.history.first?.watch)

    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingID, start: nil)))
    // Wait for the queued receipt through the same gate as Finish.
    await model.protectedDataBecameAvailable()
    let afterDiscard = try await store.load(seed: Workspace())
    XCTAssertEqual(afterDiscard, beforeDiscard)
    XCTAssertTrue(afterDiscard.history.first?.exercises.first?.sets.first?.done == true)
  }

  // MARK: - Round 2

  /// A marker as the app's defaults keep it between launches.
  private func persistentMarker() throws -> WatchRecordingMarker {
    let name = "forma-watch-end-\(UUID().uuidString)"
    addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
    return WatchRecordingMarker(defaults: try XCTUnwrap(UserDefaults(suiteName: name)))
  }

  /// H1: iOS launched the app for the Watch's note and suspended it before the
  /// workout was finished. The marker kept which recording ended.
  func testTheEndedRecordingIsKeptAtOnceSoASuspensionCannotLoseIt() async throws {
    let marker = try persistentMarker()
    let (model, _) = try await model(done: 1, marker: marker)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    XCTAssertNotNil(model.workspace?.active, "Not finished yet: as if suspended here")
    let ended = try XCTUnwrap(marker.endedRecording(for: "watched"))
    XCTAssertEqual(ended.recording.id, recordingID)
    XCTAssertFalse(ended.discarded)
  }

  func testARelaunchFinishesTheWorkoutTheWatchEndedWithoutAskingTheWatch() async throws {
    let marker = try persistentMarker()
    let (first, _) = try await model(done: 1, marker: marker)
    let workspace = try XCTUnwrap(first.workspace)
    marker.noteEnded(key, discarded: false)

    let relaunched = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: marker)
    relaunched.useCatalogForTesting(catalog)
    relaunched.store = first.store
    XCTAssertEqual(relaunched.pendingWatchEnds.count, 1, "Read from the marker at launch")
    relaunched.workspace = workspace
    try await settle { relaunched.workspace?.active == nil }
    XCTAssertNil(relaunched.workspace?.active)
    XCTAssertEqual(relaunched.workspace?.history.count, 1)
    XCTAssertNil(relaunched.watch.unsentEnd)
    XCTAssertNil(marker.endedRecording(for: "watched"), "Forgotten with the workout")
  }

  func testARelaunchAfterTheWatchDiscardedLeavesTheWorkoutOpenWithItsNote() async throws {
    let marker = try persistentMarker()
    let (first, _) = try await model(done: 1, marker: marker)
    let workspace = try XCTUnwrap(first.workspace)
    marker.noteEnded(key, discarded: true)

    let relaunched = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: marker)
    relaunched.useCatalogForTesting(catalog)
    relaunched.store = first.store
    relaunched.workspace = workspace
    try await settle { relaunched.watchEndNotice != nil }
    XCTAssertEqual(relaunched.watchEndNotice, AppModel.watchDiscardedNotice)
    XCTAssertNotNil(relaunched.workspace?.active)
  }

  /// After a relaunch that lost the event, a Finish or Discard the person taps
  /// still knows the Watch ended and saved: nothing is owed, nothing alarms.
  func testAFinishOrDiscardAfterARelaunchNeverAsksAWatchThatAlreadyEnded() async throws {
    for discard in [false, true] {
      let marker = try persistentMarker()
      let (first, _) = try await model(done: 1, marker: marker)
      let workspace = try XCTUnwrap(first.workspace)
      marker.noteEnded(key, discarded: false)
      let relaunched = AppModel(
        liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
        watchRecording: marker)
      relaunched.useCatalogForTesting(catalog)
      relaunched.store = first.store
      relaunched.pendingWatchEnds = []  // the event itself was lost
      relaunched.workspace = workspace
      let active = try XCTUnwrap(relaunched.workspace?.active)
      XCTAssertNotNil(relaunched.boundSavedWatchEnd(for: active))

      if discard {
        _ = await relaunched.discardActive()
        XCTAssertNotNil(relaunched.watch.endReport, "It may be in Apple Health")
      } else {
        await relaunched.finish()
        XCTAssertNil(relaunched.watch.endReport)
      }
      XCTAssertNil(relaunched.watch.unsentEnd, "Nothing is owed to a recording that ended")
      XCTAssertNil(relaunched.workspace?.active)
    }
  }

  /// M2c: the Watch saved, then the person discards the workout here.
  func testDiscardingAfterTheWatchSavedAsksNothingAndSaysItMayBeInHealth() async throws {
    let (model, session) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    let discarded = await model.discardActive()
    XCTAssertTrue(discarded)
    XCTAssertNil(model.workspace?.active)
    XCTAssertTrue(session.sent.isEmpty, "The Watch can't discard what it saved")
    XCTAssertNil(model.watch.unsentEnd)
    XCTAssertNotNil(model.watch.endReport)
  }

  func testFinishingAnUnboundWorkoutLeavesTheLiveWatchAndItsSummaryAlone() async throws {
    let (model, session) = try await model(done: 1)
    model.watchRecording.forget()
    let finished = await model.finish()
    XCTAssertTrue(finished)
    XCTAssertEqual(model.workspace?.history.first?.id, "watched")
    XCTAssertNil(model.workspace?.history.first?.watch)
    XCTAssertTrue(session.sent.isEmpty)
    XCTAssertEqual(model.watch.phase, .recording)
  }

  func testDiscardingAnUnboundOrUnnamedWorkoutCannotStopAnUnrelatedWatch() async throws {
    for unnamedBinding in [false, true] {
      let (model, session) = try await model(done: 1)
      model.watchRecording.forget()
      if unnamedBinding { model.watchRecording.remember("watched", recording: nil) }
      let discarded = await model.discardActive()
      XCTAssertTrue(discarded)
      XCTAssertNil(model.workspace?.active)
      XCTAssertTrue(session.sent.isEmpty)
      XCTAssertNil(model.watch.unsentEnd)
      XCTAssertEqual(model.watch.phase, .recording)
    }
  }

  func testResettingGuestDataDoesNotEndAnUnboundWatch() async throws {
    let (model, session) = try await model(done: 1)
    let store = try XCTUnwrap(model.store)
    model.watchRecording.forget()
    await model.deleteLocalData()
    XCTAssertNil(model.workspace?.active)
    XCTAssertTrue(session.sent.isEmpty)
    XCTAssertEqual(model.watch.phase, .recording)
    let pending = try await store.pendingWatchDiscards()
    XCTAssertTrue(pending.isEmpty)
  }

  func testCommittedDiscardReplaysOnRelaunchAndWaitsForItsOwnReceipt() async throws {
    let url = try directory().appendingPathComponent("interrupted-discard.sqlite")
    let before = try WorkspaceStore(url: url, catalog: catalog)
    let active = WorkoutSession(
      id: "watched", name: "Legs", startedAt: AppModel.now - 600_000,
      exercises: [SessionEntry(exerciseId: "squat", sets: [LoggedSet(weight: 40, done: false)])])
    let initial = try await before.load(seed: Workspace(active: active))
    let discard = CommittedWatchDiscard(sessionID: active.id, recording: key, requestedAt: .now)
    var removed = initial
    removed.active = nil
    _ = try await before.save(removed, expectedRevision: initial.revision, watchDiscard: discard)

    // Termination between SQLite COMMIT and the first request to the Watch.
    let reopened = try WorkspaceStore(url: url, catalog: catalog)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    let session = EndSession()
    model.watch.follow(session)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: started, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    model.store = reopened
    model.workspace = try await reopened.load(seed: Workspace())
    await model.restoreCommittedWatchDiscards()
    try await settle { !session.sent.isEmpty }
    XCTAssertEqual(session.sent, [.end(save: false, recording: recordingID)])
    XCTAssertTrue(model.watchRecording.owedState.ends.isEmpty, "SQLite owns the discard")

    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: UUID(), start: nil)))
    let stillPending = try await reopened.pendingWatchDiscards()
    XCTAssertEqual(stillPending, [discard])
    model.watch.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingID, start: nil)))
    let afterPrivacyNotice = try await reopened.pendingWatchDiscards()
    XCTAssertEqual(
      afterPrivacyNotice, [discard], "The privacy notice can precede a completed discard")
    model.watch.receivedEndNotice(
      try XCTUnwrap(
        WatchEndedNotice(
          recordingID: recordingID, start: started, discarded: true, confirmedDisposition: true)))
    for _ in 0..<100 {
      if try await reopened.pendingWatchDiscards().isEmpty { break }
      try await Task.sleep(for: .milliseconds(10))
    }
    let settled = try await reopened.pendingWatchDiscards()
    XCTAssertTrue(settled.isEmpty)
  }

  func testStoreSwitchInvalidatesWatchRegistrationsWhileTheWorkspaceIsMissing() async throws {
    let (model, _) = try await model(done: 1)
    let old = CommittedWatchDiscard(sessionID: "workout", recording: key, requestedAt: .now)
    XCTAssertTrue(model.watch.registerCommittedDiscard(old))
    model.workspace = nil
    XCTAssertNotNil(model.watch.unsentEnd, "The previous owner is still open")

    model.store = try WorkspaceStore(
      url: try directory().appendingPathComponent("next-owner.sqlite"), catalog: catalog)
    XCTAssertNil(model.workspace, "The new owner's workspace has not downloaded")
    XCTAssertNil(model.watch.unsentEnd, "The previous owner's SQLite registration was revoked")
  }

  func testFailedLocalDiscardRollsBackOnlyItsNewSaveVeto() async throws {
    for existing in [false, true] {
      let (model, session) = try await model(done: 1)
      if existing { XCTAssertTrue(try model.watch.stageSaveVeto(for: key)) }
      let store = try XCTUnwrap(model.store)
      let stale = try XCTUnwrap(model.workspace)
      _ = try await store.save(stale, expectedRevision: stale.revision)

      let discarded = await model.discardActive()
      XCTAssertFalse(discarded, "The workout revision advanced before this removal")
      let persisted = try await store.load(seed: Workspace())
      XCTAssertEqual(persisted.active?.id, "watched")
      XCTAssertTrue(session.sent.isEmpty)
      XCTAssertEqual(model.watch.isOwedAnEnd(recording: key, instance: nil), existing)
    }
  }

  /// M3: a workout started while the followed recording has an end owed is not
  /// logged alongside it, so that recording's end can't finish it.
  func testAWorkoutStartedAlongsideARecordingOwedAnEndIsNotBoundToIt() async throws {
    let store = try WorkspaceStore(
      url: try directory().appendingPathComponent("watch-start.sqlite"), catalog: catalog)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    let routine = Routine(
      id: "legs", name: "Legs", exercises: [Prescription(exerciseId: "squat", sets: 2)])
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: Workspace(revision: 1, routines: [routine]))
    let session = EndSession()
    model.watch.follow(session)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: started, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    // The iPhone asked this recording to end and the Watch didn't get it.
    session.fails = true
    await model.watch.end(
      save: true, recordingExpected: true, expectedRecording: key)
    XCTAssertTrue(
      model.watch.isOwedAnEnd(
        recording: model.watch.followedRecording, instance: model.watch.followedInstance))

    try await begin(routine, on: model, alongside: model.watchStartTarget)
    let active = try XCTUnwrap(model.workspace?.active)
    XCTAssertFalse(
      model.watchRecording.isRecording(active.id), "Not bound to a recording about to end")
  }

  func testStartOnIPhoneOnlyDoesNotAdoptALaterWatchRecording() async throws {
    let (model, session) = try await model(done: 0, following: false)
    model.watchRecording.forget("watched")
    let cleared = await model.discardActive()
    XCTAssertTrue(cleared)
    let routine = Routine(
      id: "legs", name: "Legs", exercises: [Prescription(exerciseId: "squat", sets: 2)])
    let selectedWatch = model.watchStartTarget
    XCTAssertNil(selectedWatch)

    model.watch.follow(session)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: started, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    XCTAssertNotNil(model.watchStartTarget, "The recording appeared after the iPhone-only choice")
    try await begin(routine, on: model, alongside: selectedWatch)

    let active = try XCTUnwrap(model.workspace?.active)
    XCTAssertFalse(model.watchRecording.isRecording(active.id))
    XCTAssertFalse(model.showsLinkedWatchReadings)
  }

  func testStartAlongsideAWatchDoesNotAdoptAReplacementRecording() async throws {
    let (model, _) = try await model(done: 0, following: false)
    model.watchRecording.forget("watched")
    let cleared = await model.discardActive()
    XCTAssertTrue(cleared)
    let routine = Routine(
      id: "legs", name: "Legs", exercises: [Prescription(exerciseId: "squat", sets: 2)])

    model.watch.follow(EndSession())
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: started, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    let selectedWatch = try XCTUnwrap(model.watchStartTarget)
    model.watch.follow(EndSession())
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: started.addingTimeInterval(120), elapsed: 10,
        recordingID: UUID()),
      from: model.watch.followedInstance)
    try await begin(routine, on: model, alongside: selectedWatch)

    let active = try XCTUnwrap(model.workspace?.active)
    XCTAssertFalse(model.watchRecording.isRecording(active.id))
    XCTAssertFalse(model.showsLinkedWatchReadings)
  }

  /// M3: a note that settles an end this iPhone asked for is not news about
  /// a workout that is open.
  func testANoteForAnEndThisIPhoneAskedForNeverFinishesAnOpenWorkout() async throws {
    let (model, session) = try await model(done: 1)
    session.fails = true
    await model.watch.end(save: true, recordingExpected: true, expectedRecording: key)
    XCTAssertNotNil(model.watch.unsentEnd)
    model.watch.receivedEndNotice(try saved())
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertNotNil(model.workspace?.active)
    XCTAssertNil(model.watchEndedRequest)
    XCTAssertTrue(model.pendingWatchEnds.isEmpty)
  }

  /// L1: a request for one workout never finishes another.
  func testARequestIsBoundToItsWorkout() async throws {
    let (model, _) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    var request = try XCTUnwrap(model.watchEndedRequest)
    XCTAssertEqual(request.sessionID, "watched")
    request = WatchEndedRequest(sessionID: "another", event: request.event)
    model.watchEndedRequest = request
    await model.finishAfterWatchEnd()
    XCTAssertNotNil(model.workspace?.active, "Another workout's request finishes nothing")
    XCTAssertNil(model.watchEndedRequest)
  }

  /// L6: the save failed (the store can't be written), so the request is kept,
  /// the person is told, and a later try finishes it.
  func testAFailedFinishAfterTheWatchEndedKeepsTheRequestAndTellsThePerson() async throws {
    let (model, _) = try await model(done: 1)
    model.workoutPresented = true
    model.watch.receivedEndNotice(try saved())
    try await settle { model.watchEndedRequest != nil }
    let store = try XCTUnwrap(model.store)
    model.store = nil  // the write can't happen
    await model.finishAfterWatchEnd()
    XCTAssertNotNil(model.watchEndedRequest, "Kept for another try")
    XCTAssertEqual(model.watchEndNotice, AppModel.watchEndFinishFailedNotice)
    XCTAssertNotNil(model.workspace?.active)

    model.store = store
    await model.finishAfterWatchEnd()
    XCTAssertNil(model.workspace?.active)
    XCTAssertNil(model.watchEndedRequest)
    XCTAssertNil(model.watchEndNotice)
  }

  // MARK: - Round 3

  private func relaunched(
    marker: WatchRecordingMarker, store: WorkspaceStore?, workspace: Workspace
  ) -> AppModel {
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: marker)
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = workspace
    return model
  }

  /// N1: the Watch ended with no sets done, so the workout was left open. Sets
  /// logged afterwards must never finish it, on any later launch.
  func testSetsLoggedAfterAZeroSetWatchEndNeverFinishTheWorkoutOnALaterLaunch() async throws {
    let marker = try persistentMarker()
    let (first, _) = try await model(done: 0, marker: marker)
    first.watch.receivedEndNotice(try saved())
    try await settle { first.watchEndNotice != nil }
    XCTAssertEqual(marker.endedRecording(for: "watched")?.handled, true)

    let second = relaunched(
      marker: marker, store: first.store, workspace: try XCTUnwrap(first.workspace))
    XCTAssertTrue(second.pendingWatchEnds.isEmpty, "Handled: not read again at launch")
    await second.commit { value in
      value = try WorkoutEngine.toggleSet(
        in: value, entryIndex: 0, setIndex: 0, now: AppModel.now, catalog: self.catalog)
    }
    XCTAssertEqual(WorkoutEngine.completedSets(try XCTUnwrap(second.workspace?.active)), 1)

    let third = relaunched(
      marker: marker, store: second.store, workspace: try XCTUnwrap(second.workspace))
    third.watch.receivedEndNotice(try saved())
    await third.processWatchEnds()
    try await Task.sleep(for: .milliseconds(150))
    XCTAssertNotNil(third.workspace?.active, "A redelivered receipt must not finish later sets")
    XCTAssertTrue(third.pendingWatchEnds.isEmpty)
    XCTAssertNil(third.watchEndedRequest)
    XCTAssertTrue(third.workspace?.history.isEmpty == true)

    // The person can still discard it, and is told the recording was saved.
    _ = await third.discardActive()
    XCTAssertNotNil(third.watch.endReport)
  }

  func testAnUnrelatedEndNoteNeverCreatesOrReplacesABoundEnd() throws {
    let marker = try persistentMarker()
    let bound = WatchRecordingKey(id: recordingID, start: started)
    marker.remember("watched", recording: bound)
    let earlier = WatchRecordingKey(id: UUID(), start: started.addingTimeInterval(-7_200))
    let later = WatchRecordingKey(id: UUID(), start: started.addingTimeInterval(600))
    marker.noteEnded(later, discarded: false, fromOriginalInstance: true)
    marker.noteEnded(earlier, discarded: true)
    XCTAssertNil(marker.endedRecording(for: "watched"))

    marker.noteEnded(WatchRecordingKey(start: started), discarded: false)
    marker.noteEnded(earlier, discarded: true)
    marker.noteEnded(later, discarded: true)
    XCTAssertEqual(marker.recording(for: "watched"), bound)
    XCTAssertEqual(marker.endedRecording(for: "watched")?.recording.id, recordingID)
    XCTAssertEqual(marker.endedRecording(for: "watched")?.discarded, false)
  }

  func testOnlyTheOriginalMirrorCanIdentifyAnUnnamedBindingAtItsEnd() throws {
    let marker = try persistentMarker()
    marker.remember("watched", recording: nil)
    let bound = WatchRecordingKey(id: recordingID, start: started)
    marker.noteEnded(bound, discarded: false)
    XCTAssertNil(marker.endedRecording(for: "watched"))
    marker.noteEnded(bound, discarded: false, fromOriginalInstance: true)
    XCTAssertEqual(marker.recording(for: "watched"), bound)
    XCTAssertEqual(marker.endedRecording(for: "watched")?.recording.id, recordingID)
  }
}
