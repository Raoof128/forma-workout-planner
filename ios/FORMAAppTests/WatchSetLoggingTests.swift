import FORMACore
import Foundation
import XCTest

@testable import FORMA

/// A mirrored session stand-in that keeps the set messages the iPhone sends.
/// Sends run off the main actor, so the list is behind a lock.
private final class SetSession: MirroredWorkoutSession, @unchecked Sendable {
  private let lock = NSLock()
  private var received: [WatchSetMessage] = []

  var setMessages: [WatchSetMessage] { lock.withLock { received } }

  func sendToRemoteWorkoutSession(data: Data) async throws {
    guard let message = WatchSetMessage(data: data) else { return }
    lock.withLock { received.append(message) }
  }

  var progress: [WatchSetProgress] {
    setMessages.compactMap { if case .progress(let value) = $0 { value } else { nil } }
  }

  /// The newest description: sends can land out of order, as on the Watch.
  var latest: WatchSetProgress? { progress.max { $0.sentAt < $1.sentAt } }

  var answers: [WatchSetOutcome] {
    setMessages.compactMap { if case .answer(_, let outcome) = $0 { outcome } else { nil } }
  }
}

/// Ticking a set and following the rest from the Apple Watch: what the iPhone
/// tells the Watch, and what it does with a tap there. Sends run in tasks, so
/// the tests wait (briefly) for them to land.
@MainActor
final class WatchSetLoggingTests: XCTestCase {
  private let catalog = [
    Exercise(id: "squat", name: "Squat", muscle: "Legs", equipment: "Barbell", description: "")
  ]
  private let recordingID = UUID()
  private let recordingStart = Date(timeIntervalSinceNow: -600)
  private var recordingKey: WatchRecordingKey {
    WatchRecordingKey(id: recordingID, start: recordingStart)
  }

  private func temporaryDirectory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  /// A guest-style model with a real store, an active squat workout of three
  /// sets bound to the Watch's recording, and the Watch followed live.
  private func following(bound: Bool = true) async throws -> (AppModel, SetSession) {
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    model.protectedDataAvailable = { true }
    model.useCatalogForTesting(catalog)
    let store = try WorkspaceStore(
      url: try temporaryDirectory().appendingPathComponent("sets.sqlite"), catalog: catalog)
    model.store = store
    model.workspace = try await store.load(
      seed: Workspace(
        revision: 1,
        active: WorkoutSession(
          id: "watched", name: "Legs", startedAt: AppModel.now - 600_000, restSeconds: 90,
          exercises: [
            SessionEntry(
              exerciseId: "squat", entryId: "entry-squat", restSeconds: 120,
              sets: Array(repeating: LoggedSet(weight: 60, reps: 8), count: 3))
          ])))
    model.watchRecording.remember(bound ? "watched" : "another", recording: recordingKey)
    let session = SetSession()
    model.watch.follow(session)
    // The Watch's first snapshot names its recording.
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: recordingStart, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    return (model, session)
  }

  private func settle(until done: () -> Bool) async throws {
    for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(10)) }
  }

  private var instance: (AppModel) -> UUID { { $0.watch.followedInstance! } }

  // MARK: - What the Watch is told

  func testTheWatchIsToldTheNextSetOnceItsRecordingIsKnown() async throws {
    let (_, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let progress = try XCTUnwrap(session.latest)
    XCTAssertEqual(progress.sessionID, "watched")
    XCTAssertEqual(progress.exercise, "Squat")
    XCTAssertEqual(progress.set?.number, 1)
    XCTAssertEqual(progress.set?.count, 3)
    XCTAssertEqual(progress.set?.identity.entryID, "entry-squat")
    XCTAssertNil(progress.rest)
    XCTAssertNil(progress.blocked)
  }

  func testAWorkoutNotBoundToTheRecordingTellsTheWatchNothing() async throws {
    let (model, session) = try await following(bound: false)
    model.syncWatchSetProgress(force: true)
    try await Task.sleep(for: .milliseconds(200))
    XCTAssertTrue(session.progress.isEmpty, "Never another workout's sets")
  }

  func testAnUnchangedWorkoutIsNotSentAgain() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let count = session.setMessages.count
    model.syncWatchSetProgress()
    model.syncWatchSetProgress()
    try await Task.sleep(for: .milliseconds(200))
    XCTAssertEqual(session.setMessages.count, count)
  }

  // MARK: - A tap on the Watch

  func testCompleteTicksExactlyThatSetStartsTheRestAndAnswers() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    let revision = model.workspace?.revision

    // Through the coordinator, as HealthKit delivers it.
    model.watch.didReceive([try WatchSetMessage.complete(identity).encoded()], from: session)
    try await settle { session.answers.contains(.logged) }

    let active = try XCTUnwrap(model.workspace?.active)
    XCTAssertEqual(active.exercises[0].sets.map(\.done), [true, false, false])
    XCTAssertNotNil(active.restEnd, "The rest starts as after a tap on the iPhone")
    XCTAssertNotEqual(model.workspace?.revision, revision, "Saved")
    try await settle { session.latest?.set?.number == 2 }
    let after = try XCTUnwrap(session.latest)
    XCTAssertEqual(after.set?.number, 2)
    XCTAssertEqual(after.rest?.totalSeconds, 120, "The squat's own rest")
    XCTAssertNotNil(after.rest?.endsAt)
    XCTAssertNil(model.errorMessage)
    XCTAssertEqual(model.hapticEvent?.kind, .started, "Felt on the iPhone as the rest begins")
  }

  func testTheSameTapTwiceTicksOneSet() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    let id = instance(model)
    await model.handleWatchSetRequest(.complete(identity), from: id)
    let revision = model.workspace?.revision
    await model.handleWatchSetRequest(.complete(identity), from: id)
    try await settle { session.answers.count == 2 }
    // Each answer is its own send, so they may land in either order.
    XCTAssertEqual(session.answers.sorted { $0.rawValue < $1.rawValue }, [.alreadyLogged, .logged])
    XCTAssertEqual(model.workspace?.active?.exercises[0].sets.map(\.done), [true, false, false])
    XCTAssertEqual(model.workspace?.revision, revision, "No second write")
  }

  func testATapForASetEditedOnTheIPhoneTicksNothing() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    // The person changed the weight on the iPhone before the tap arrived.
    await model.commit { $0.active?.exercises[0].sets[0].weight = 62.5 }
    await model.handleWatchSetRequest(.complete(identity), from: instance(model))
    try await settle { !session.answers.isEmpty }
    XCTAssertEqual(session.answers, [.changed])
    XCTAssertEqual(model.workspace?.active?.exercises[0].sets.map(\.done), [false, false, false])
    try await settle { session.latest?.set?.target.contains("62.5") == true }
    XCTAssertEqual(session.latest?.set?.number, 1, "The Watch is sent the set as it is now")
    XCTAssertNil(model.errorMessage, "A stale tap raises no alert on the iPhone")
  }

  /// The store opens while locked after the first unlock, so locking alone
  /// never blocks the Watch; files an earlier build left Complete-protected do.
  func testLockingBlocksOnlyWhenTheStoreCantOpenWhileLocked() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    model.storeOpensWhileLocked = { true }
    model.protectedDataLocking = true
    model.syncWatchSetProgress()
    XCTAssertTrue(model.canSaveForWatch)
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    await model.handleWatchSetRequest(.complete(identity), from: instance(model))
    try await settle { !session.answers.isEmpty }
    XCTAssertEqual(session.answers, [.logged], "A locked iPhone logs the set")

    model.storeOpensWhileLocked = { false }
    model.syncWatchSetProgress()
    XCTAssertFalse(model.canSaveForWatch)
    try await settle { session.latest?.blocked != nil }
    XCTAssertEqual(session.latest?.blocked, .iPhoneLocked)
  }

  /// Before the iPhone's first unlock after a restart nothing can be read: the
  /// Watch is told to unlock it once, and nothing is logged.
  func testBeforeTheFirstUnlockTheWatchIsToldToUnlockOnce() async throws {
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    model.protectedDataAvailable = { false }
    let session = SetSession()
    model.watch.follow(session)
    model.watch.apply(
      metrics: WatchMetrics(
        state: .running, startedAt: recordingStart, elapsed: 60, recordingID: recordingID),
      from: model.watch.followedInstance)
    await model.handleWatchSetRequest(.requestProgress, from: instance(model))
    XCTAssertTrue(model.waitingForProtectedData)
    XCTAssertNil(model.workspace)
    try await settle {
      session.setMessages.contains { if case .unavailable = $0 { true } else { false } }
    }
    XCTAssertTrue(
      session.setMessages.contains {
        if case .unavailable(_, .iPhoneLocked) = $0 { true } else { false }
      })
    XCTAssertTrue(session.progress.isEmpty)
  }

  /// The training can't be written now (an earlier build's Complete files on
  /// a locked iPhone): nothing is ticked and the Watch is told to unlock.
  func testUnwritableTrainingTicksNothingAndSaysWhy() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    model.protectedDataAvailable = { false }
    await model.handleWatchSetRequest(.complete(identity), from: instance(model))
    try await settle { !session.answers.isEmpty }
    XCTAssertEqual(session.answers, [.locked])
    XCTAssertEqual(model.workspace?.active?.exercises[0].sets.map(\.done), [false, false, false])
    try await settle { session.latest?.blocked != nil }
    XCTAssertEqual(session.latest?.blocked, .iPhoneLocked)

    model.protectedDataAvailable = { true }
    await model.protectedDataBecameAvailable()
    try await settle { session.latest?.blocked == nil }
    XCTAssertNil(session.latest?.blocked, "Unlocking lets the Watch log again")
  }

  func testARequestFromAnotherSessionIsIgnored() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    let sent = session.setMessages.count
    await model.handleWatchSetRequest(.complete(identity), from: UUID())
    try await Task.sleep(for: .milliseconds(200))
    XCTAssertEqual(model.workspace?.active?.exercises[0].sets.map(\.done), [false, false, false])
    XCTAssertEqual(session.setMessages.count, sent)
  }

  func testSkipRestEndsTheRunningRest() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    await model.handleWatchSetRequest(.complete(identity), from: instance(model))
    XCTAssertNotNil(model.workspace?.active?.restEnd)
    try await settle { session.latest?.rest?.skipRevision != nil }
    let revision = try XCTUnwrap(session.latest?.rest?.skipRevision)
    await model.handleWatchSetRequest(
      .skipRestAtRevision(sessionID: "watched", revision: revision), from: instance(model))
    XCTAssertNil(model.workspace?.active?.restEnd)
    try await settle { session.latest?.rest == nil && session.latest?.set?.number == 2 }
    XCTAssertNil(session.latest?.rest)
  }

  func testDelayedAndLegacySkipLeaveTheNewerRestRunning() async throws {
    let (model, session) = try await following()
    try await settle { session.latest?.set?.number == 1 }
    let first = try XCTUnwrap(session.latest?.set?.identity)
    await model.handleWatchSetRequest(.complete(first), from: instance(model))
    try await settle { session.latest?.set?.number == 2 && session.latest?.rest?.skipRevision != nil }
    let revision = try XCTUnwrap(session.latest?.rest?.skipRevision)
    let staleSkip = WatchSetMessage.skipRestAtRevision(sessionID: "watched", revision: revision)
    let second = try XCTUnwrap(session.latest?.set?.identity)
    await model.handleWatchSetRequest(.complete(second), from: instance(model))
    let newRest = try XCTUnwrap(model.workspace?.active?.restEnd)
    let newRevision = model.workspace?.revision

    await model.handleWatchSetRequest(staleSkip, from: instance(model))
    await model.handleWatchSetRequest(.skipRest(sessionID: "watched"), from: instance(model))
    XCTAssertEqual(model.workspace?.active?.restEnd, newRest)
    XCTAssertEqual(model.workspace?.revision, newRevision)
  }

  func testFinishingClearsTheWatchsSetsPage() async throws {
    let (model, session) = try await following()
    try await settle { !session.progress.isEmpty }
    let identity = try XCTUnwrap(session.latest?.set?.identity)
    await model.handleWatchSetRequest(.complete(identity), from: instance(model))
    await model.finish()
    try await settle {
      session.setMessages.contains { if case .cleared = $0 { true } else { false } }
    }
    XCTAssertTrue(session.setMessages.contains { if case .cleared = $0 { true } else { false } })
  }
}
