import FORMACore
import Foundation
import XCTest

@testable import FORMA

/// Stands in for WatchConnectivity: what the iPhone asked the Watch, and how
/// the Watch answered. Touched only from the main actor.
@MainActor
private final class FakeChannel: WatchCompanionChannel {
  var isReachable = false
  var canQueue = true
  var reply: WatchEndRequest.Reply? = .accepted
  /// What the Watch says it ended last, alongside its reply.
  var endedRecording: (id: UUID, discarded: Bool)?
  var endedDispositionConfirmed = false
  var beforeReply: (() async -> Void)?
  private(set) var messages: [WatchEndRequest] = []
  private(set) var queued: [WatchEndRequest] = []

  func sendMessage(_ info: [String: Any]) async -> [String: Any]? {
    guard isReachable, let request = WatchEndRequest(userInfo: info) else { return nil }
    messages.append(request)
    await beforeReply?()
    return reply.map {
      WatchEndRequest.replyInfo(
        $0, endedRecording: endedRecording?.id, endedDiscarded: endedRecording?.discarded,
        confirmedDisposition: endedDispositionConfirmed)
    }
  }

  func queue(_ info: [String: Any]) -> Bool {
    guard canQueue, let request = WatchEndRequest(userInfo: info) else { return false }
    queued.append(request)
    return true
  }
}

/// A mirrored session that records every message, both kinds.
private final class SyncSession: MirroredWorkoutSession, @unchecked Sendable {
  var fails = false
  var beforeFailure: (@MainActor () async -> Void)?
  private let lock = NSLock()
  private var endMessages: [WatchWorkoutMessage] = []
  private var setMessages: [WatchSetMessage] = []
  var ends: [WatchWorkoutMessage] { lock.withLock { endMessages } }
  var sets: [WatchSetMessage] { lock.withLock { setMessages } }

  /// Sends run on their own tasks, so they can land in any order, as they can
  /// over the air.
  func sendToRemoteWorkoutSession(data: Data) async throws {
    if fails {
      await beforeFailure?()
      throw CocoaError(.featureUnsupported)
    }
    lock.withLock {
      if let message = WatchWorkoutMessage.decode(data) { endMessages.append(message) }
      if let message = WatchSetMessage(data: data) { setMessages.append(message) }
    }
  }
}

/// iPhone and Watch in step: Finish and Discard that reach a Watch whose
/// mirrored session is gone, and the Watch's own end reaching the iPhone.
@MainActor
final class WatchSyncCoordinatorTests: XCTestCase {
  private let start = Date(timeIntervalSinceNow: -3_600)
  private let recordingA = UUID()
  private let recordingB = UUID()
  private var keyA: WatchRecordingKey { WatchRecordingKey(id: recordingA, start: start) }

  private func coordinator(channel: FakeChannel) -> WatchWorkoutCoordinator {
    WatchWorkoutCoordinator(channel: channel)
  }

  private func hear(
    _ coordinator: WatchWorkoutCoordinator, recording: UUID, state: WatchMetrics.State = .running
  ) {
    coordinator.apply(
      metrics: WatchMetrics(state: state, startedAt: start, elapsed: 120, recordingID: recording),
      from: coordinator.followedInstance)
  }

  // MARK: - iPhone ends reach the Watch without the mirrored session

  /// Report 1: the iPhone was relaunched, so it isn't following the Watch's
  /// recording. Finish used to be kept until the Watch mirrored again.
  func testFinishAfterARelaunchAsksTheReachableWatchAndIsDone() async throws {
    let channel = FakeChannel()
    channel.isReachable = true
    let coordinator = coordinator(channel: channel)
    let outcome = await coordinator.end(
      save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .delivered(save: true))
    XCTAssertEqual(channel.messages.count, 1)
    XCTAssertEqual(channel.messages.first?.recordingID, recordingA)
    XCTAssertEqual(channel.messages.first?.save, true)
    XCTAssertNil(coordinator.unsentEnd, "The Watch is ending it: nothing is owed")
    XCTAssertTrue(channel.queued.isEmpty, "An accepted message needs no queued copy")
  }

  func testAWatchOutOfReachGetsTheEndQueuedAndTheEndStaysOwed() async {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    let outcome = await coordinator.end(
      save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .notDelivered)
    XCTAssertEqual(channel.queued.map(\.recordingID), [recordingA])
    XCTAssertEqual(channel.queued.first?.save, false)
    XCTAssertEqual(coordinator.unsentEnd?.save, false, "Kept until the Watch says it ended")
    XCTAssertTrue(coordinator.notice?.contains("queued") == true, coordinator.notice ?? "")
  }

  func testAnEndIsNotQueuedWhenWatchConnectivityIsNotActiveYetThenSentOnActivation() async {
    let channel = FakeChannel()
    channel.canQueue = false
    let coordinator = coordinator(channel: channel)
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertNotNil(coordinator.unsentEnd)
    XCTAssertFalse(coordinator.notice?.contains("queued") == true, "Nothing was queued to promise")

    channel.canQueue = true
    await coordinator.deliverOwedOverCompanion()
    XCTAssertEqual(channel.queued.map(\.recordingID), [recordingA])
  }

  func testTheWatchComingBackIntoReachClearsWhatWasOwed() async {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertNotNil(coordinator.unsentEnd)

    channel.isReachable = true
    await coordinator.deliverOwedOverCompanion()
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(channel.messages.map(\.recordingID), [recordingA])
  }

  func testAWatchThatRecordsSomethingElseDoesNotClearWhatIsOwed() async {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .notThisRecording
    let coordinator = coordinator(channel: channel)
    let outcome = await coordinator.end(
      save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .notDelivered)
    XCTAssertNotNil(coordinator.unsentEnd)
    XCTAssertEqual(channel.queued.count, 1, "Queued as well: the Watch may mirror and take it later")
  }

  func testAFailedMirroredSendFallsBackToWatchConnectivity() async {
    let channel = FakeChannel()
    channel.isReachable = true
    let coordinator = coordinator(channel: channel)
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)
    session.fails = true

    let outcome = await coordinator.end(save: true)
    XCTAssertEqual(outcome, .delivered(save: true))
    XCTAssertEqual(channel.messages.first?.recordingID, recordingA)
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(coordinator.phase, .ending, "The Watch's note moves the phase on")
  }

  /// A Discard stays a Discard on every channel: a later Finish of the same
  /// recording never asks the Watch to save what the person threw away.
  func testALaterFinishNeverAsksTheWatchToSaveARecordingOwedADiscard() async {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(Set(channel.queued.map(\.save)), [false])
    XCTAssertTrue(channel.queued.allSatisfy { $0.recordingID == recordingA })
  }

  func testAFinishHeldForAnUnnamedRecordingIsNotSentWhileADiscardIsOwed() async {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .notThisRecording
    let coordinator = coordinator(channel: channel)
    await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    let sentBefore = channel.messages.count
    // A Finish that names no recording, held behind that Discard.
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: nil)
    channel.isReachable = true
    await coordinator.deliverOwedOverCompanion()
    XCTAssertFalse(
      channel.messages.dropFirst(sentBefore).contains { $0.save && $0.recordingID == nil },
      "An unnamed Finish could save the recording that owes a Discard")
  }

  // MARK: - The Watch's own end reaches the iPhone

  /// Report 2: the Watch ended the recording while the mirrored session was
  /// gone, so no `.ended` state ever came. The Watch's note says so.
  func testTheWatchsNoteEndsAFollowedRecordingTheMirroredSessionNeverReported() throws {
    let coordinator = coordinator(channel: FakeChannel())
    var events: [WatchEndEvent] = []
    coordinator.onWatchEnded = { events.append($0) }
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)
    XCTAssertEqual(coordinator.phase, .recording)

    let notice = try XCTUnwrap(
      WatchEndedNotice(
        recordingID: recordingA, start: nil, discarded: false, elapsed: 1_800,
        averageHeartRate: 130, maxHeartRate: 170, activeEnergy: 250))
    coordinator.receivedEndNotice(notice)
    coordinator.receivedEndNotice(notice)
    XCTAssertEqual(coordinator.phase, .ended)
    XCTAssertFalse(coordinator.isFollowingLiveRecording)
    XCTAssertEqual(events.count, 1, "However many copies arrive, an end is reported once")
    XCTAssertEqual(events.first?.discarded, false)
    XCTAssertEqual(events.first?.summary?.elapsedSeconds, 1_800)
    XCTAssertEqual(events.first?.summary?.maxHeartRate, 170)
  }

  func testANoteForAnotherRecordingLeavesTheFollowedOneRunning() throws {
    let coordinator = coordinator(channel: FakeChannel())
    coordinator.follow(SyncSession())
    hear(coordinator, recording: recordingA)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingB, start: nil, discarded: false)))
    XCTAssertEqual(coordinator.phase, .recording)
    XCTAssertTrue(coordinator.isFollowingLiveRecording)
  }

  func testTheWatchsNoteSettlesAnEndThatNeverGotAnswered() async throws {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertNotNil(coordinator.unsentEnd)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: nil, discarded: false)))
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertNil(coordinator.endReport, "A Finish the Watch carried out needs no report")
  }

  func testADiscardCarriedOutOnTheWatchIsSettledAndReportedOnce() async throws {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    var discards = 0
    coordinator.onRecordingDiscarded = { _, _ in discards += 1 }
    await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: nil, discarded: true)))
    coordinator.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingA, start: nil)))
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertNil(coordinator.endReport, "The Watch discarded it, as asked")
    XCTAssertEqual(discards, 1)
  }

  func testADiscardTheWatchSavedAnywayIsReported() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: nil, discarded: false)))
    XCTAssertNotNil(coordinator.endReport)
  }

  func testMirroredDeliveryKeepsADiscardOwedWhenTheWatchCannotPersistIt() async throws {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .held
    let coordinator = coordinator(channel: channel)
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)

    let outcome = await coordinator.end(save: false)
    XCTAssertEqual(outcome, .delivered(save: false), "HealthKit accepted the message")
    XCTAssertEqual(session.ends, [.end(save: false, recording: recordingA)])
    XCTAssertEqual(coordinator.unsentEnd?.recording, keyA)

    coordinator.didChange(to: .ended, from: session)
    XCTAssertEqual(coordinator.unsentEnd?.recording, keyA, "The transport ended without an outcome")
    await coordinator.deliverOwedOverCompanion()
    for _ in 0..<20 where channel.queued.isEmpty {
      try await Task.sleep(for: .milliseconds(10))
    }
    XCTAssertEqual(channel.queued.first?.recordingID, recordingA)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: true)))
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertNil(coordinator.endReport)
  }

  // MARK: - The Watch's page follows the iPhone

  /// Report 3: a send that failed was never tried again until something else
  /// changed, so the Watch stayed on the old set.
  func testAFailedProgressSendAsksTheAppForTheCurrentStateAgain() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    coordinator.shareRetryDelays = [.milliseconds(10), .milliseconds(10)]
    let session = SyncSession()
    session.fails = true
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)
    var asked = 0
    coordinator.onSetProgressNeeded = { asked += 1 }

    coordinator.shareSetProgress(.unavailable(.iPhoneLocked))
    for _ in 0..<100 where asked == 0 { try await Task.sleep(for: .milliseconds(10)) }
    XCTAssertEqual(asked, 1)
  }

  func testEachProgressMessageIsLaterThanTheLastSoTheWatchNeverKeepsAnOlderOne() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)

    coordinator.shareSetProgress(.unavailable(.iPhoneLocked))
    coordinator.shareSetProgress(.none)
    coordinator.shareSetProgress(.unavailable(.iPhoneLocked))
    for _ in 0..<100 where session.sets.count < 3 { try await Task.sleep(for: .milliseconds(10)) }
    let moments = session.sets.compactMap { message -> Date? in
      switch message {
      case .unavailable(let sentAt, _), .cleared(let sentAt): sentAt
      default: nil
      }
    }
    XCTAssertEqual(moments.count, 3)
    XCTAssertEqual(Set(moments).count, 3, "No two messages tie, whatever order they land in")
    let ordered = moments.sorted()
    XCTAssertTrue(
      zip(ordered, ordered.dropFirst()).allSatisfy { $1.timeIntervalSince($0) >= 0.0005 },
      "Each is later than the one before")
  }

  // MARK: - Round 2

  /// M2a: an end asked while a recording ran, before the Watch said which one
  /// it was, settles against that recording's ended note by its start.
  func testAnEndThatNeverKnewItsRecordingSettlesAgainstTheNotesStart() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: nil)
    XCTAssertNotNil(coordinator.unsentEnd)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)))
    XCTAssertNil(coordinator.unsentEnd, "It could never be settled otherwise, and would alert forever")
  }

  /// M2b: the Watch has no recording, but says which it ended last.
  func testAnEndForARecordingTheWatchAlreadyEndedIsSettledFromItsReply() async {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .nothingRecording
    channel.endedRecording = (recordingA, false)
    let coordinator = coordinator(channel: channel)
    let outcome = await coordinator.end(
      save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .endedOnWatch)
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertNotNil(coordinator.endReport, "It saved the recording the person discarded")

    channel.endedRecording = (recordingB, true)
    let discarded = coordinator
    discarded.acknowledgeEndReport()
    await discarded.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingB, start: start))
    XCTAssertNil(discarded.unsentEnd)
    XCTAssertNil(discarded.endReport, "The Watch threw it away, as asked")
  }

  func testAReplyNamingAnotherRecordingSettlesNothing() async {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .nothingRecording
    channel.endedRecording = (recordingB, false)
    let coordinator = coordinator(channel: channel)
    let outcome = await coordinator.end(
      save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .notDelivered)
    XCTAssertNotNil(coordinator.unsentEnd)
  }

  func testAlreadySavingDoesNotAcknowledgeACommittedDiscard() async throws {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .alreadySaving
    let coordinator = coordinator(channel: channel)
    let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row))
    var resolved: [WatchRecordingKey] = []
    coordinator.onDiscardResolved = { resolved.append($0) }
    let outcome = await coordinator.end(
      save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .held)
    XCTAssertEqual(coordinator.unsentEnd?.recording, keyA)
    XCTAssertTrue(resolved.isEmpty)
    XCTAssertNil(coordinator.endReport)

    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(
        recordingID: recordingA, start: start, discarded: false, confirmedDisposition: true)))
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(resolved, [keyA])
    XCTAssertNotNil(coordinator.endReport, "Only the terminal note says it was saved")
  }

  func testLateCompanionOutcomeSettlesOriginalDiscardWithoutEndingReplacement() async throws {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .notThisRecording
    channel.endedRecording = (recordingA, true)
    channel.endedDispositionConfirmed = true
    let coordinator = coordinator(channel: channel)
    let original = SyncSession()
    original.fails = true
    coordinator.follow(original)
    hear(coordinator, recording: recordingA)
    let committed = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(committed))
    var resolved: [WatchRecordingKey] = []
    coordinator.onDiscardResolved = { resolved.append($0) }

    let replacement = SyncSession()
    channel.beforeReply = {
      await Task.yield()
      coordinator.follow(replacement)
      self.hear(coordinator, recording: self.recordingB)
      coordinator.didChange(to: .stopped, from: replacement)
    }
    let outcome = await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    channel.beforeReply = nil
    XCTAssertEqual(outcome, .endedOnWatch)
    XCTAssertEqual(resolved.map(\.id), [recordingA])
    XCTAssertEqual(coordinator.followedRecording?.id, recordingB)
    XCTAssertEqual(coordinator.phase, .ending, "The replacement's own stop stays intact")
    XCTAssertTrue(replacement.ends.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
  }

  func testLegacyDiscardNoticeAndCompanionReplyCannotClearTheSQLiteDebt() async throws {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = .nothingRecording
    channel.endedRecording = (recordingA, true)
    let coordinator = coordinator(channel: channel)
    var hidden: [WatchRecordingKey] = []
    var resolved: [WatchRecordingKey] = []
    coordinator.onRecordingDiscarded = { recording, _ in hidden.append(recording) }
    coordinator.onDiscardResolved = { resolved.append($0) }
    let oldNotice = try XCTUnwrap(
      WatchEndedNotice(recordingID: recordingA, start: start, discarded: true))
    coordinator.receivedEndNotice(oldNotice)
    let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row), "An old note is not cached as terminal")
    coordinator.receivedEndNotice(oldNotice)
    await coordinator.deliverOwedOverCompanion()
    XCTAssertEqual(hidden, [keyA], "Legacy data still protects the workout summary")
    XCTAssertTrue(resolved.isEmpty)
    XCTAssertEqual(coordinator.unsentEnd?.recording, keyA)

    channel.endedDispositionConfirmed = true
    await coordinator.deliverOwedOverCompanion()
    XCTAssertEqual(resolved.map(\.id), [recordingA])
    XCTAssertNil(coordinator.unsentEnd)
  }

  func testRevokingTheStoreWhileMirrorSendFailsDoesNotSendACompanionFallback() async {
    let channel = FakeChannel()
    channel.isReachable = true
    let coordinator = coordinator(channel: channel)
    let mirror = SyncSession()
    mirror.fails = true
    mirror.beforeFailure = {
      await Task.yield()
      coordinator.clearCommittedDiscardRegistrations()
    }
    coordinator.follow(mirror)
    hear(coordinator, recording: recordingA)
    let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row))
    await coordinator.deliverCommittedDiscard(keyA)
    mirror.beforeFailure = nil
    XCTAssertTrue(channel.messages.isEmpty)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
  }

  func testRevokingTheStoreWhileCompanionReplyIsPendingDoesNotQueueIt() async {
    let channel = FakeChannel()
    channel.isReachable = true
    channel.reply = nil
    let coordinator = coordinator(channel: channel)
    let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row))
    channel.beforeReply = {
      await Task.yield()
      coordinator.clearCommittedDiscardRegistrations()
    }
    await coordinator.deliverOwedOverCompanion()
    channel.beforeReply = nil
    XCTAssertEqual(channel.messages.map(\.recordingID), [recordingA])
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
  }

  func testCommittedDiscardsNeverPersistToDefaultsAndReplaceOnlyAnExactLegacyCopy() {
    let coordinator = coordinator(channel: FakeChannel())
    let other = WatchRecordingKey(id: recordingB, start: start)
    let legacyA = OwedWatchEnd(
      pending: PendingWatchEnd(recording: keyA, save: false, requestedAt: start), acknowledged: false)
    let legacyB = OwedWatchEnd(
      pending: PendingWatchEnd(recording: other, save: false, requestedAt: start), acknowledged: false)
    var persisted: [OwedWatchEnd] = []
    coordinator.onOwedStateChanged = { ends, _ in persisted = ends }
    coordinator.restoreOwedState([legacyA, legacyB], reportUnread: false)
    XCTAssertEqual(persisted, [legacyA, legacyB])

    let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row))
    XCTAssertEqual(persisted, [legacyB])
    coordinator.restoreOwedState([legacyA, legacyB], reportUnread: false)
    XCTAssertEqual(persisted, [legacyB])
    XCTAssertEqual(coordinator.unsentEnds.filter(\.fromWorkspaceStore).map(\.recording), [keyA])

    coordinator.clearCommittedDiscardRegistrations()
    XCTAssertEqual(coordinator.unsentEnds.map(\.recording), [other])
    XCTAssertEqual(persisted, [legacyB])
  }

  /// M2d: the note arrived before the app could read what was owed.
  func testAnOwedEndWhoseRecordingWasAlreadyReportedOverIsSettledOnRestore() throws {
    let owedDiscard = OwedWatchEnd(
      pending: PendingWatchEnd(recording: keyA, save: false, requestedAt: start), acknowledged: false)
    let owedFinish = OwedWatchEnd(
      pending: PendingWatchEnd(recording: keyA, save: true, requestedAt: start), acknowledged: false)

    let saved = coordinator(channel: FakeChannel())
    saved.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)))
    saved.restoreOwedState([owedDiscard], reportUnread: false)
    XCTAssertNil(saved.unsentEnd)
    XCTAssertNotNil(saved.endReport, "Saved though discarded: the person is told")

    let finish = coordinator(channel: FakeChannel())
    finish.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)))
    finish.restoreOwedState([owedFinish], reportUnread: false)
    XCTAssertNil(finish.unsentEnd)
    XCTAssertNil(finish.endReport)

    let discarded = coordinator(channel: FakeChannel())
    discarded.receivedDiscardNotice(
      try XCTUnwrap(WatchDiscardNotice(recordingID: recordingA, start: nil)))
    discarded.restoreOwedState([owedDiscard], reportUnread: false)
    XCTAssertNil(discarded.unsentEnd)
    XCTAssertNil(discarded.endReport)
  }

  /// M3: what makes a recording off limits to a new workout.
  func testARecordingWithAnEndOwedIsKnownAsSuch() async {
    let coordinator = coordinator(channel: FakeChannel())
    XCTAssertFalse(coordinator.isOwedAnEnd(recording: keyA, instance: nil))
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertTrue(coordinator.isOwedAnEnd(recording: keyA, instance: nil))
    XCTAssertFalse(
      coordinator.isOwedAnEnd(
        recording: WatchRecordingKey(id: recordingB, start: start), instance: nil))

    let unnamed = self.coordinator(channel: FakeChannel())
    await unnamed.end(save: true, recordingExpected: true, expectedRecording: nil)
    XCTAssertTrue(
      unnamed.isOwedAnEnd(recording: nil, instance: nil),
      "An end that never knew its recording may be for the one not yet named")
  }

  func testTheNoteForAnEndThisIPhoneAskedForSaysSoAndOtherNotesDoNot() async throws {
    let asked = coordinator(channel: FakeChannel())
    var events: [WatchEndEvent] = []
    asked.onWatchEnded = { events.append($0) }
    await asked.end(save: true, recordingExpected: true, expectedRecording: keyA)
    asked.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)))
    XCTAssertEqual(events.map(\.askedByThisIPhone), [true])

    let onTheWatch = coordinator(channel: FakeChannel())
    var others: [WatchEndEvent] = []
    onTheWatch.onWatchEnded = { others.append($0) }
    onTheWatch.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)))
    XCTAssertEqual(others.map(\.askedByThisIPhone), [false])
  }

  // MARK: - Round 3

  /// N2: a late note for a stale owed end must not look like an end this iPhone
  /// asked for, or the person's own End of the next workout is dropped.
  func testANoteForALaterRecordingIsNotAnEndThisIPhoneAskedFor() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    var events: [WatchEndEvent] = []
    coordinator.onWatchEnded = { events.append($0) }
    await coordinator.end(save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertNotNil(coordinator.unsentEnd)

    let later = start.addingTimeInterval(1_800)
    coordinator.receivedEndNotice(
      try XCTUnwrap(WatchEndedNotice(recordingID: recordingB, start: later, discarded: false)))
    XCTAssertNil(coordinator.unsentEnd, "The earlier recording is over, so its end is settled")
    XCTAssertEqual(events.map(\.askedByThisIPhone), [false])
  }

  /// N3: Finish or Discard of an old workout while a new Watch recording is
  /// being followed must never end the new one.
  func testEndingAnOldWorkoutNeverEndsTheNewRecordingBeingFollowed() async {
    let channel = FakeChannel()
    channel.isReachable = true
    let coordinator = coordinator(channel: channel)
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingB)

    let finish = await coordinator.end(
      save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(finish, .endedOnWatch)
    let discard = await coordinator.end(
      save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(discard, .endedOnWatch)
    XCTAssertTrue(session.ends.isEmpty, "Nothing is sent to the new recording")
    XCTAssertTrue(channel.messages.isEmpty)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(coordinator.phase, .recording, "The new recording keeps running")
    XCTAssertNotNil(coordinator.endReport, "A Discard that came too late is reported")
  }

  func testEndingAnOldWorkoutBeforeTheNewMirrorIdentifiesItselfSendsNothing() async {
    let coordinator = coordinator(channel: FakeChannel())
    let replacement = SyncSession()
    coordinator.follow(replacement)

    let outcome = await coordinator.end(save: false, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .held)
    XCTAssertTrue(replacement.ends.isEmpty)
    XCTAssertEqual(coordinator.unsentEnd?.pending.recording, keyA)

    hear(coordinator, recording: recordingB)
    XCTAssertTrue(replacement.ends.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(coordinator.phase, .recording)
  }

  func testEndingTheFollowedRecordingStillEndsIt() async {
    let coordinator = coordinator(channel: FakeChannel())
    let session = SyncSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)
    let outcome = await coordinator.end(
      save: true, recordingExpected: true, expectedRecording: keyA)
    XCTAssertEqual(outcome, .delivered(save: true))
    XCTAssertEqual(session.ends, [.end(save: true, recording: recordingA)])
  }

  func testAnUnnamedWorkoutDoesNotEndAReplacementMirrorDuringCommit() async throws {
    let coordinator = coordinator(channel: FakeChannel())
    let original = SyncSession()
    coordinator.follow(original)
    let originalInstance = try XCTUnwrap(coordinator.followedInstance)
    let replacement = SyncSession()
    coordinator.follow(replacement)

    let outcome = await coordinator.end(
      save: false, recordingExpected: true, expectedInstance: originalInstance)
    XCTAssertEqual(outcome, .nothingToEnd)
    XCTAssertTrue(original.ends.isEmpty)
    XCTAssertTrue(replacement.ends.isEmpty)
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertEqual(coordinator.phase, .recording)
  }

  func testAnUnnamedWorkoutNeverSendsAnAnonymousDiscardOverTheCompanionChannel() async throws {
    for mirrorFails in [false, true] {
      let channel = FakeChannel()
      channel.isReachable = true
      let coordinator = coordinator(channel: channel)
      let original = SyncSession()
      original.fails = mirrorFails
      coordinator.follow(original)
      let instance = try XCTUnwrap(coordinator.followedInstance)

      let outcome = await coordinator.end(save: false, recordingExpected: true, expectedInstance: instance)
      XCTAssertEqual(outcome, mirrorFails ? .notDelivered : .delivered(save: false))
      XCTAssertEqual(original.ends, mirrorFails ? [] : [.end(save: false)])
      await coordinator.deliverOwedOverCompanion()
      XCTAssertTrue(channel.messages.isEmpty)
      XCTAssertTrue(channel.queued.isEmpty)
      XCTAssertNil(coordinator.unsentEnd)
    }
  }

  func testAnUnnamedWorkoutCannotFinishBeforeACommittedDiscardIsIdentified() async throws {
    for sameRecording in [true, false] {
      let channel = FakeChannel()
      let coordinator = coordinator(channel: channel)
      let row = CommittedWatchDiscard(sessionID: "workout", recording: keyA, requestedAt: start)
      XCTAssertTrue(coordinator.registerCommittedDiscard(row))
      let session = SyncSession()
      coordinator.follow(session)
      let original = try XCTUnwrap(coordinator.followedInstance)
      XCTAssertTrue(coordinator.isOwedAnEnd(recording: nil, instance: original))

      let outcome = await coordinator.end(save: true, recordingExpected: true, expectedInstance: original)
      XCTAssertEqual(outcome, .held)
      XCTAssertTrue(session.ends.isEmpty)
      XCTAssertTrue(channel.queued.isEmpty)
      XCTAssertEqual(coordinator.unsentEnds.map(\.recording), [keyA])

      let actual = sameRecording ? recordingA : recordingB
      hear(coordinator, recording: actual)
      await coordinator.resend?.value
      XCTAssertEqual(session.ends, [.end(save: !sameRecording, recording: actual)])
    }
  }

  func testSaveVetoSurvivesOwnerChangeAndRelaunchWithoutReplayingTheDiscard() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = WatchSaveVetoStore(url: directory.appendingPathComponent("save-vetoes.json"))

    let firstChannel = FakeChannel()
    let member = WatchWorkoutCoordinator(channel: firstChannel, vetoStore: store)
    let row = CommittedWatchDiscard(sessionID: "member-workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(member.registerCommittedDiscard(row))
    XCTAssertEqual(try store.load(), [keyA])
    member.clearCommittedDiscardRegistrations()
    let guestMirror = SyncSession()
    member.follow(guestMirror)
    hear(member, recording: recordingA)
    let guestFinish = await member.endForSignOut()
    XCTAssertEqual(guestFinish, .held)
    XCTAssertTrue(guestMirror.ends.isEmpty)
    XCTAssertTrue(member.unsentEnds.isEmpty)

    let secondChannel = FakeChannel()
    secondChannel.isReachable = true
    let relaunched = WatchWorkoutCoordinator(channel: secondChannel, vetoStore: store)
    let old = SyncSession()
    relaunched.follow(old)
    hear(relaunched, recording: recordingA)
    let afterRelaunch = await relaunched.endForSignOut()
    XCTAssertEqual(afterRelaunch, .held)
    await relaunched.deliverOwedOverCompanion()
    XCTAssertTrue(old.ends.isEmpty)
    XCTAssertTrue(secondChannel.messages.isEmpty)
    XCTAssertTrue(secondChannel.queued.isEmpty)
    XCTAssertTrue(relaunched.unsentEnds.isEmpty)

    let unrelated = SyncSession()
    relaunched.follow(unrelated)
    hear(relaunched, recording: recordingB)
    let otherFinish = await relaunched.endForSignOut()
    XCTAssertEqual(otherFinish, .delivered(save: true))
    XCTAssertEqual(unrelated.ends, [.end(save: true, recording: recordingB)])

    relaunched.receivedEndNotice(try XCTUnwrap(WatchEndedNotice(
      recordingID: recordingA, start: start, discarded: true)))
    XCTAssertEqual(try store.load(), [keyA], "Older messages lack confirmation")
    relaunched.receivedEndNotice(try XCTUnwrap(WatchEndedNotice(
      recordingID: recordingB, start: start, discarded: false, confirmedDisposition: true)))
    XCTAssertEqual(try store.load(), [keyA], "A different terminal recording does not clear the veto")
    relaunched.receivedEndNotice(try XCTUnwrap(WatchEndedNotice(
      recordingID: recordingA, start: start, discarded: true, confirmedDisposition: true)))
    XCTAssertTrue(try store.load().isEmpty)
  }

  func testCrashAfterStagingVetoButBeforeCommitDoesNotAuthorizeAReplay() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = WatchSaveVetoStore(url: directory.appendingPathComponent("save-vetoes.json"))
    let before = WatchWorkoutCoordinator(channel: FakeChannel(), vetoStore: store)
    XCTAssertTrue(try before.stageSaveVeto(for: keyA))
    XCTAssertTrue(before.unsentEnds.isEmpty, "The workout transaction has not happened")

    let channel = FakeChannel()
    channel.isReachable = true
    let relaunched = WatchWorkoutCoordinator(channel: channel, vetoStore: store)
    let mirror = SyncSession()
    relaunched.follow(mirror)
    hear(relaunched, recording: recordingA)
    let signOut = await relaunched.endForSignOut()
    XCTAssertEqual(signOut, .held)
    await relaunched.deliverOwedOverCompanion()
    XCTAssertTrue(mirror.ends.isEmpty)
    XCTAssertTrue(channel.messages.isEmpty)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertTrue(relaunched.unsentEnds.isEmpty)
  }

  func testSignOutBeforeFirstIdentityDoesNotPersistAnAnonymousFinish() async {
    let channel = FakeChannel()
    let coordinator = coordinator(channel: channel)
    let row = CommittedWatchDiscard(sessionID: "member-workout", recording: keyA, requestedAt: start)
    XCTAssertTrue(coordinator.registerCommittedDiscard(row))
    let original = SyncSession()
    coordinator.follow(original)
    let signOut = await coordinator.endForSignOut()
    XCTAssertEqual(signOut, .held)
    XCTAssertTrue(original.ends.isEmpty)
    XCTAssertEqual(coordinator.unsentEnds.map(\.recording), [keyA])

    coordinator.clearCommittedDiscardRegistrations()
    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    await coordinator.deliverOwedOverCompanion()
    XCTAssertTrue(original.ends.isEmpty)
    XCTAssertTrue(channel.messages.isEmpty)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertTrue(coordinator.unsentEnds.isEmpty)
  }

  func testSignOutWillNotSaveIfAnOlderRecordingCannotBeRuledOut() async {
    let channel = FakeChannel()
    channel.canQueue = false
    let coordinator = coordinator(channel: channel)
    let uuidOnly = WatchRecordingKey(id: recordingA)
    _ = await coordinator.end(save: false, recordingExpected: true, expectedRecording: uuidOnly)
    let session = SyncSession()
    coordinator.follow(session)
    coordinator.apply(
      metrics: WatchMetrics(state: .running, startedAt: start, elapsed: 120),
      from: coordinator.followedInstance)
    let signOut = await coordinator.endForSignOut()
    XCTAssertEqual(signOut, .held)
    XCTAssertTrue(session.ends.isEmpty)
    XCTAssertTrue(channel.queued.isEmpty)
    XCTAssertEqual(coordinator.unsentEnds.map(\.recording), [uuidOnly])
  }
}
