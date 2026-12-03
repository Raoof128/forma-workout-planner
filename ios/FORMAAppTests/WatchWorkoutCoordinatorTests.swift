import FORMACore
import Foundation
import WatchConnectivity
import XCTest

@testable import FORMA

/// Stands in for a mirrored `HKWorkoutSession`, which can't be made off a device.
/// Unchecked: the tests touch it only from the main actor, one send at a time.
private final class FakeMirroredSession: MirroredWorkoutSession, @unchecked Sendable {
  var fails = false
  /// Runs while the send is in flight, before it fails or lands.
  var whileSending: (@Sendable () async -> Void)?
  private(set) var sent: [WatchWorkoutMessage] = []

  func sendToRemoteWorkoutSession(data: Data) async throws {
    await whileSending?()
    if fails { throw CocoaError(.featureUnsupported) }
    if let message = WatchWorkoutMessage.decode(data) { sent.append(message) }
  }
}

/// The Watch link and the wording the iPhone shows when it breaks. A mirrored
/// `HKWorkoutSession` can't be built off a device, so these drive the same
/// entry points the HealthKit callbacks use once they have checked the session.
@MainActor
final class WatchWorkoutCoordinatorTests: XCTestCase {
  /// An hour ago: recordings start before the requests made during them.
  private let start = Date(timeIntervalSinceNow: -3_600)
  private let recordingA = UUID()
  private let recordingB = UUID()

  private func snapshot(heartRate: Double? = 142) -> WatchMetrics {
    WatchMetrics(state: .running, startedAt: start, elapsed: 120, heartRate: heartRate)
  }

  /// The followed session's snapshot, saying which recording it is, as the
  /// Watch sends right after mirroring and at least every 20 seconds.
  private func hear(
    _ coordinator: WatchWorkoutCoordinator, recording: UUID, startedAt: Date? = nil,
    state: WatchMetrics.State = .running, discarded: Bool? = nil
  ) {
    coordinator.apply(
      metrics: WatchMetrics(
        state: state, startedAt: startedAt ?? start, elapsed: 120, discarded: discarded,
        recordingID: recording),
      from: coordinator.followedInstance)
  }

  // MARK: - Availability

  func testAvailabilitySeparatesActivationFailureFromTheOtherStates() {
    func resolve(
      _ activation: WCSessionActivationState, paired: Bool = true, installed: Bool = true
    ) -> WatchWorkoutCoordinator.Availability {
      .resolve(activation: activation, isPaired: paired, isWatchAppInstalled: installed)
    }
    XCTAssertEqual(resolve(.notActivated), .notActivated)
    XCTAssertEqual(resolve(.inactive), .notActivated)
    XCTAssertEqual(resolve(.activated, paired: false), .notPaired)
    XCTAssertEqual(resolve(.activated, installed: false), .appNotInstalled)
    XCTAssertEqual(resolve(.activated), .ready)
  }

  func testActivationFailureAndUnreachableGiveDifferentAdvice() {
    let activation = WatchWorkoutCoordinator.Availability.notActivated.message
    let away = WatchWorkoutCoordinator.Availability.unreachable.message
    XCTAssertNotEqual(activation, away)
    XCTAssertTrue(away.contains("range"), "Unreachable names the Watch being away or locked")
    XCTAssertFalse(activation.contains("nearby"), "An activation failure is not about distance")
    XCTAssertTrue(WatchWorkoutCoordinator.Availability.notActivated.hasPairedWatch)
    XCTAssertTrue(WatchWorkoutCoordinator.Availability.unreachable.hasPairedWatch)
  }

  // MARK: - Link and stale readings

  func testReadingGoesStaleAfterTheWatchGoesQuiet() {
    var link = WatchLink()
    XCTAssertFalse(link.isStale(at: start), "Nothing received yet is not stale")
    link.metricsReceived(at: start)
    XCTAssertFalse(link.isStale(at: start.addingTimeInterval(WatchLink.staleAfter)))
    XCTAssertTrue(link.isStale(at: start.addingTimeInterval(WatchLink.staleAfter + 1)))
    link.metricsReceived(at: start.addingTimeInterval(70))
    XCTAssertFalse(link.isStale(at: start.addingTimeInterval(71)))
  }

  func testLostLinkIsStaleImmediatelyAndRecoversOnContact() {
    var link = WatchLink()
    link.metricsReceived(at: start)
    link.disconnected()
    XCTAssertEqual(link.state, .lost)
    XCTAssertTrue(link.isStale(at: start), "A lost link never shows a reading as live")
    link.restored(at: start.addingTimeInterval(30))
    XCTAssertEqual(link.state, .live)
    XCTAssertFalse(link.isStale(at: start.addingTimeInterval(31)))
  }

  func testCoordinatorWithholdsHeartRateOnceStaleButKeepsTheLastOne() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.apply(metrics: snapshot(), at: start)
    XCTAssertEqual(coordinator.liveHeartRate, 142)
    XCTAssertFalse(coordinator.isReadingStale)

    coordinator.refreshStaleness(now: start.addingTimeInterval(WatchLink.staleAfter + 5))
    XCTAssertTrue(coordinator.isReadingStale)
    XCTAssertNil(coordinator.liveHeartRate)
    XCTAssertEqual(coordinator.lastHeartRate, 142, "The old number stays available to label as old")

    coordinator.apply(metrics: snapshot(heartRate: 131), at: start.addingTimeInterval(90))
    XCTAssertFalse(coordinator.isReadingStale)
    XCTAssertEqual(coordinator.liveHeartRate, 131)
  }

  func testRecordingStripAccessibilityIncludesPausedStateAndStaleReading() {
    var paused = snapshot()
    paused.state = .paused
    paused.activeEnergy = 84
    let text = WatchRecordingStrip.spokenStatus(
      paused: paused.state == .paused, liveHeartRate: nil, lastHeartRate: 142,
      activeEnergy: paused.activeEnergy)
    XCTAssertTrue(text.contains("Paused"))
    XCTAssertTrue(text.contains("heart rate not current, last 142"))
    XCTAssertTrue(text.contains("84 active kilocalories"))
    let running = WatchRecordingStrip.spokenStatus(
      paused: false, liveHeartRate: 131, lastHeartRate: nil, activeEnergy: nil)
    XCTAssertTrue(running.contains("Recording on Apple Watch"))
    XCTAssertFalse(running.contains("Paused"))
  }

  func testDisconnectPublishesANoticeAndFreshDataClearsIt() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.apply(metrics: snapshot(), at: start)
    coordinator.applyDisconnect()
    XCTAssertEqual(coordinator.link.state, .lost)
    XCTAssertTrue(coordinator.isReadingStale)
    XCTAssertNil(coordinator.liveHeartRate)
    XCTAssertTrue(coordinator.notice?.contains("keeps recording") == true)

    coordinator.apply(metrics: snapshot(), at: start.addingTimeInterval(10))
    XCTAssertEqual(coordinator.link.state, .live)
    XCTAssertNil(coordinator.notice, "The disconnect notice goes when the Watch is back")
    XCTAssertFalse(coordinator.isReadingStale)
  }

  func testMirroringRestoredClearsTheDisconnectNotice() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.applyDisconnect()
    XCTAssertNotNil(coordinator.notice)
    coordinator.applyLinkRestored(at: start)
    XCTAssertNil(coordinator.notice)
    XCTAssertEqual(coordinator.link.state, .live)
  }

  func testResetForgetsTheLinkAndTheNotice() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.apply(metrics: snapshot(), at: start)
    coordinator.applyDisconnect()
    coordinator.reset()
    XCTAssertNil(coordinator.notice)
    XCTAssertNil(coordinator.metrics)
    XCTAssertEqual(coordinator.link, WatchLink())
    XCTAssertFalse(coordinator.isReadingStale)
  }

  // MARK: - Commands

  func testFailedEndSaysWhatToDoOnTheWatch() {
    let connected = WatchWorkoutCoordinator.failureNotice(for: .end, connected: true)
    let disconnected = WatchWorkoutCoordinator.failureNotice(for: .end, connected: false)
    for notice in [connected, disconnected] {
      XCTAssertTrue(notice.contains("End the workout on your Watch"))
      XCTAssertTrue(notice.contains("may still be recording"))
    }
    XCTAssertNotEqual(connected, disconnected, "Not connected and not answering read differently")
  }

  func testEachCommandNamesItself() {
    XCTAssertTrue(
      WatchWorkoutCoordinator.failureNotice(for: .pause, connected: true).contains("pause"))
    XCTAssertTrue(
      WatchWorkoutCoordinator.failureNotice(for: .resume, connected: true).contains("resume"))
    XCTAssertEqual(WatchWorkoutCoordinator.Command(.end(save: false)), .end)
    XCTAssertNil(WatchWorkoutCoordinator.Command(.metrics(snapshot())))
  }

  func testEndWhenNothingIsRecordingDoesNothing() async {
    let coordinator = WatchWorkoutCoordinator()
    // Not recording: nothing to end, and no false alarm.
    await coordinator.end(save: true)
    XCTAssertNil(coordinator.notice)
    XCTAssertEqual(coordinator.phase, .idle)
  }

  // MARK: - Collected data

  func testSummaryRoundsTheLatestReading() {
    let coordinator = WatchWorkoutCoordinator()
    XCTAssertNil(coordinator.summary, "No reading, no summary")
    var reading = snapshot(heartRate: 150)
    reading.averageHeartRate = 131.4
    reading.maxHeartRate = 162.6
    reading.activeEnergy = 88.5
    coordinator.apply(metrics: reading, at: start)
    XCTAssertEqual(
      coordinator.summary,
      WorkoutWatchSummary(
        elapsedSeconds: 120, averageHeartRate: 131, maxHeartRate: 163, activeEnergyKcal: 89))
  }

  func testFinalReadingIsReportedOnceAndADiscardIsNot() {
    let coordinator = WatchWorkoutCoordinator()
    var reported: [WorkoutWatchSummary] = []
    coordinator.onRecordingEnded = { summary, _, _ in reported.append(summary) }
    coordinator.apply(metrics: snapshot(), at: start)
    var final = snapshot()
    final.state = .ended
    final.elapsed = 130
    coordinator.apply(metrics: final, at: start)
    coordinator.apply(metrics: final, at: start.addingTimeInterval(1))
    XCTAssertEqual(reported.map(\.elapsedSeconds), [130], "Ended is reported once")

    let discarding = WatchWorkoutCoordinator()
    discarding.onRecordingEnded = { summary, _, _ in reported.append(summary) }
    final.discarded = true
    discarding.apply(metrics: final, at: start)
    XCTAssertEqual(reported.count, 1, "A discarded recording is never stored")
    XCTAssertNil(discarding.summary)
  }

  /// OPUS-23 O23-02: a final reading sent when the Watch's Health save failed,
  /// then a Discard on the Watch: the discard is reported even though the
  /// recording's end already was, so its numbers can be removed.
  func testADiscardAfterAnEarlierFinalReadingIsStillReported() {
    let coordinator = WatchWorkoutCoordinator()
    var ended: [WatchRecordingKey] = []
    var discarded: [WatchRecordingKey] = []
    coordinator.onRecordingEnded = { _, recording, _ in ended.append(recording) }
    coordinator.onRecordingDiscarded = { recording, _ in discarded.append(recording) }
    var final = WatchMetrics(state: .ended, startedAt: start, elapsed: 600, recordingID: recordingA)
    final.sentAt = start.addingTimeInterval(600)
    coordinator.apply(metrics: final)
    var thrownAway = final
    thrownAway.discarded = true
    thrownAway.sentAt = start.addingTimeInterval(700)
    coordinator.apply(metrics: thrownAway)
    coordinator.apply(metrics: thrownAway)
    let key = WatchRecordingKey(id: recordingA, start: start)
    XCTAssertEqual(ended, [key], "Reported once, as before")
    XCTAssertEqual(discarded, [key], "The discard is reported once")

    // A recording discarded at its end reports the discard and no reading.
    let direct = WatchWorkoutCoordinator()
    var directEnded = 0
    var directDiscarded = 0
    direct.onRecordingEnded = { _, _, _ in directEnded += 1 }
    direct.onRecordingDiscarded = { _, _ in directDiscarded += 1 }
    direct.apply(metrics: thrownAway)
    XCTAssertEqual(directEnded, 0)
    XCTAssertEqual(directDiscarded, 1)
  }

  func testOlderWatchSnapshotsWithoutNewFieldsStillDecode() throws {
    let json = Data(
      #"{"metrics":{"_0":{"state":"running","startedAt":0,"elapsed":5,"heartRate":90}}}"#.utf8)
    guard case .metrics(let metrics) = WatchWorkoutMessage.decode(json) else {
      return XCTFail("An older snapshot must decode")
    }
    XCTAssertNil(metrics.maxHeartRate)
    XCTAssertNil(metrics.discarded)
  }

  /// RN2-01: snapshots and end requests name the recording, and the shapes an
  /// older iPhone or Watch build sends still decode both ways.
  func testEndRequestsNameTheirRecordingAndOldShapesStillDecode() throws {
    let id = UUID()
    let named = try WatchWorkoutMessage.end(save: false, recording: id).encoded()
    XCTAssertEqual(WatchWorkoutMessage.decode(named), .end(save: false, recording: id))
    let old = Data(#"{"end":{"save":true}}"#.utf8)
    XCTAssertEqual(WatchWorkoutMessage.decode(old), .end(save: true, recording: nil))
    let json = Data(
      #"{"metrics":{"_0":{"state":"running","startedAt":0,"elapsed":5}}}"#.utf8)
    guard case .metrics(let metrics) = WatchWorkoutMessage.decode(json) else {
      return XCTFail("An older snapshot must decode")
    }
    XCTAssertNil(metrics.recordingID)
    XCTAssertEqual(metrics.recording, WatchRecordingKey(start: Date(timeIntervalSinceReferenceDate: 0)))
  }

  func testLateOlderSnapshotNeverReplacesANewerOne() {
    let coordinator = WatchWorkoutCoordinator()
    var newer = snapshot(heartRate: 150)
    newer.sentAt = start.addingTimeInterval(30)
    var older = snapshot(heartRate: 120)
    older.sentAt = start.addingTimeInterval(10)
    coordinator.apply(metrics: newer, at: start.addingTimeInterval(31))
    coordinator.apply(metrics: older, at: start.addingTimeInterval(32))
    XCTAssertEqual(coordinator.metrics?.heartRate, 150)
  }

  func testFreshnessCountsFromWhenTheWatchSent() {
    let coordinator = WatchWorkoutCoordinator()
    var batched = snapshot()
    batched.sentAt = start
    // Delivered two minutes late after the iPhone app was suspended.
    coordinator.apply(metrics: batched, at: start.addingTimeInterval(120))
    XCTAssertTrue(coordinator.isReadingStale, "A two-minute-old reading is not shown as live")
    XCTAssertNil(coordinator.liveHeartRate)
  }

  // MARK: - Ended while disconnected (OPUS-05 W-01, W-10)

  func testAWatchThatDisconnectedDoesNotLeaveThisIPhoneRecordingForever() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession()
    coordinator.follow(session)
    XCTAssertEqual(coordinator.phase, .recording)
    // Out of range; the Watch then ends there, and that session's end never arrives.
    coordinator.didDisconnect(from: session)
    XCTAssertEqual(coordinator.phase, .recording, "The Watch keeps recording while away")

    // A command now says the Watch isn't connected, not that it didn't answer.
    await coordinator.end(save: true)
    XCTAssertTrue(coordinator.notice?.contains("isn't connected") == true)
    XCTAssertTrue(session.sent.isEmpty, "Nothing is sent to an invalidated session")

    // The next start lets the lost recording go, and offers Open on Watch again.
    coordinator.reset()
    XCTAssertEqual(coordinator.phase, .idle)
    XCTAssertNotNil(
      coordinator.unsentEnd, "The Finish is still owed to that recording, not forgotten (RN-04)")
  }

  func testAReconnectAfterTheDisconnectIsFollowedAgain() {
    let coordinator = WatchWorkoutCoordinator()
    let first = FakeMirroredSession()
    coordinator.follow(first)
    coordinator.didDisconnect(from: first)
    coordinator.reset()
    // The Watch was still recording and HealthKit reconnects with a new session.
    coordinator.follow(FakeMirroredSession())
    XCTAssertEqual(coordinator.phase, .recording)
    XCTAssertEqual(coordinator.link.state, .live)
  }

  // MARK: - A Finish or Discard the Watch didn't get (OPUS-05 W-02)

  func testAFailedEndIsKeptForTheRootAndSentAgainOnReconnect() async {
    let coordinator = WatchWorkoutCoordinator()
    let away = FakeMirroredSession()
    away.fails = true
    coordinator.follow(away)
    hear(coordinator, recording: recordingA)
    let outcome = await coordinator.end(save: false)
    XCTAssertEqual(outcome, .notDelivered)
    XCTAssertEqual(coordinator.phase, .recording, "Still recording: the Watch didn't get it")
    let unsent = coordinator.unsentEnd
    XCTAssertEqual(unsent?.save, false)
    XCTAssertTrue(unsent?.notice.contains("End the workout on your Watch") == true)
    XCTAssertFalse(unsent?.acknowledged ?? true)
    XCTAssertTrue(
      RootAlerts.showsUnsentEnd(unsent, workoutPresented: false),
      "Shown at the app root once the workout screen has closed")
    XCTAssertFalse(RootAlerts.showsUnsentEnd(unsent, workoutPresented: true))

    coordinator.acknowledgeUnsentEnd()
    XCTAssertFalse(RootAlerts.showsUnsentEnd(coordinator.unsentEnd, workoutPresented: false))
    XCTAssertNotNil(coordinator.unsentEnd, "Read, but still owed to the Watch")

    // HealthKit reconnects with a new instance of the same recording. Nothing
    // goes until it says which recording it is.
    let back = FakeMirroredSession()
    coordinator.follow(back)
    XCTAssertNil(coordinator.resend)
    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    XCTAssertEqual(
      back.sent, [.end(save: false, recording: recordingA)],
      "The same Discard goes as soon as it can")
    XCTAssertEqual(coordinator.phase, .ending)
    XCTAssertNotNil(coordinator.unsentEnd, "A transport send is still awaiting the Watch's decision")
    hear(coordinator, recording: recordingA, state: .ended, discarded: true)
    XCTAssertNil(coordinator.unsentEnd)
  }

  func testTheWatchEndingClearsAnUnsentEnd() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession()
    session.fails = true
    coordinator.follow(session)
    await coordinator.end(save: true)
    XCTAssertNotNil(coordinator.unsentEnd)
    coordinator.didChange(to: .ended, from: session)
    XCTAssertNil(coordinator.unsentEnd, "The Watch ended it: nothing is owed")
    XCTAssertEqual(coordinator.phase, .ended)
  }

  func testTheReceiptNeverSaysTheWatchIsSavingWhenItWasNotTold() {
    let saving = WatchSummaryCard.healthNote(endUnconfirmed: nil)
    XCTAssertTrue(saving.contains("saves this recording"))
    let notice = WatchWorkoutCoordinator.failureNotice(for: .end, connected: false)
    let unsent = WatchSummaryCard.healthNote(endUnconfirmed: notice)
    XCTAssertEqual(unsent, notice)
    XCTAssertFalse(unsent.contains("saves this recording"))
  }

  // MARK: - Relaunched mid-session (OPUS-05 W-05)

  func testAnEndThisIPhoneCannotSendAfterARelaunchIsReported() async {
    let coordinator = WatchWorkoutCoordinator()
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    XCTAssertEqual(coordinator.phase, .idle)
    XCTAssertEqual(coordinator.unsentEnd?.save, true)
    XCTAssertTrue(coordinator.notice?.contains("isn't connected") == true)

    // If that recording mirrors again, the Finish reaches it then.
    let session = FakeMirroredSession()
    coordinator.follow(session)
    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    XCTAssertEqual(session.sent, [.end(save: true, recording: recordingA)])
  }

  /// RN-01: an old request never ends, or throws away, a different recording.
  /// RN2-01: a Discard that can no longer reach its recording is reported.
  func testAnOldDiscardNeverReachesANewRecording() async {
    let coordinator = WatchWorkoutCoordinator()
    let old = FakeMirroredSession()
    old.fails = true
    coordinator.follow(old)
    hear(coordinator, recording: recordingA)
    await coordinator.end(save: false)
    coordinator.didDisconnect(from: old)
    XCTAssertNotNil(coordinator.unsentEnd)

    // The old one ended on the Watch out of range; later a new one starts there.
    let new = FakeMirroredSession()
    coordinator.follow(new)
    hear(coordinator, recording: recordingB, startedAt: .now)
    await coordinator.resend?.value
    XCTAssertTrue(new.sent.isEmpty, "Nothing is sent to the new recording")
    XCTAssertNil(coordinator.unsentEnd, "The recording it named has ended")
    XCTAssertEqual(coordinator.phase, .recording)
    XCTAssertEqual(
      coordinator.endReport, WatchWorkoutCoordinator.unsentDiscardReport,
      "The Discard never got there, so the person is told it may have been saved")

    // An end asked for before the Watch said which recording it was is never
    // sent to a recording that hasn't said, nor to one that started after it.
    let unknown = WatchWorkoutCoordinator()
    await unknown.end(save: false, recordingExpected: true, expectedRecording: nil)
    let anyRecording = FakeMirroredSession()
    unknown.follow(anyRecording)
    await unknown.retryUnsentEnd()
    XCTAssertTrue(anyRecording.sent.isEmpty, "Never sent blind")
    hear(unknown, recording: recordingB, startedAt: .now.addingTimeInterval(60))
    await unknown.resend?.value
    XCTAssertTrue(anyRecording.sent.isEmpty, "Started after the Discard: not its recording")
  }

  /// RN2-01, RN2-07: what the Watch says decides which recording is back, not
  /// whether dates on two devices agree; an end that never knew its recording
  /// goes to the one that was running when it was asked.
  func testTheRecordingIsKnownByWhatTheWatchSays() async {
    let coordinator = WatchWorkoutCoordinator()
    await coordinator.end(save: false, recordingExpected: true, expectedRecording: nil)
    let back = FakeMirroredSession()
    coordinator.follow(back)
    hear(coordinator, recording: recordingA, startedAt: start)
    await coordinator.resend?.value
    XCTAssertEqual(back.sent, [.end(save: false, recording: recordingA)])

    let named = WatchWorkoutCoordinator()
    await named.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    let again = FakeMirroredSession()
    named.follow(again)
    // The same recording, whatever start a reconnect reports.
    hear(named, recording: recordingA, startedAt: start.addingTimeInterval(30))
    await named.resend?.value
    XCTAssertEqual(again.sent, [.end(save: false, recording: recordingA)])
  }

  /// RN2-11: only the owed recording's own end, or a later one's, settles it;
  /// the Watch saying it threw the recording away needs no report.
  func testOnlyTheOwedRecordingsEndSettlesAnUnsentEnd() async {
    let coordinator = WatchWorkoutCoordinator()
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    coordinator.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: start.addingTimeInterval(-7_200), elapsed: 60,
        recordingID: recordingB))
    XCTAssertNotNil(coordinator.unsentEnd, "An earlier recording's late end says nothing")

    coordinator.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: start, elapsed: 600, discarded: true, recordingID: recordingA))
    XCTAssertNil(coordinator.unsentEnd)
    XCTAssertNil(coordinator.endReport, "The Watch said it discarded it")

    let saved = WatchWorkoutCoordinator()
    await saved.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    saved.apply(
      metrics: WatchMetrics(state: .ended, startedAt: start, elapsed: 600, recordingID: recordingA))
    XCTAssertNotNil(saved.unsentEnd, "A final reading can come from a failed Health save")
    saved.receivedEndNotice(WatchEndedNotice(recordingID: recordingA, start: start, discarded: false)!)
    XCTAssertNil(saved.unsentEnd)
    XCTAssertNotNil(saved.endReport, "Ended on the Watch without the Discard: maybe saved")
  }

  /// RN3-01: with a Discard owed, a Finish to a session that hasn't said which
  /// recording it is waits for its first snapshot, and goes as a Discard when
  /// that is the discarded recording.
  func testAFinishBeforeTheFirstSnapshotNeverSavesADiscardedRecording() async {
    let coordinator = WatchWorkoutCoordinator()
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    let back = FakeMirroredSession()
    coordinator.follow(back)
    let outcome = await coordinator.end(save: true)
    XCTAssertEqual(outcome, .held)
    XCTAssertTrue(back.sent.isEmpty, "Nothing goes before the session says which recording it is")
    XCTAssertEqual(coordinator.notice, WatchWorkoutCoordinator.heldNotice)

    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    XCTAssertEqual(back.sent, [.end(save: false, recording: recordingA)], "Discarded, not saved")
    XCTAssertEqual(coordinator.unsentEnds.map(\.save), [false])
    hear(coordinator, recording: recordingA, state: .ended, discarded: true)
    XCTAssertTrue(coordinator.unsentEnds.isEmpty)
    XCTAssertNil(coordinator.endReport)

    // The session turns out to be a different recording: the Discard's
    // recording has ended (reported), and the Finish reaches this one.
    let other = WatchWorkoutCoordinator()
    await other.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    let session = FakeMirroredSession()
    other.follow(session)
    await other.end(save: true)
    hear(other, recording: recordingB, startedAt: start)
    await other.resend?.value
    XCTAssertEqual(session.sent, [.end(save: true, recording: recordingB)])
    XCTAssertNotNil(other.endReport)
    XCTAssertTrue(other.unsentEnds.isEmpty)
  }

  /// RN3-02: ends for different recordings are all kept, at most four; the
  /// oldest beyond that is settled, and a Discard among them is reported.
  func testSeveralUnsettledEndsAreKeptUpToALimit() async {
    let coordinator = WatchWorkoutCoordinator()
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingB, start: start.addingTimeInterval(60)))
    XCTAssertEqual(coordinator.unsentEnds.map(\.save), [false, true], "The Discard isn't overwritten")
    // The same recording again merges, and a Discard stays a Discard.
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    XCTAssertEqual(coordinator.unsentEnds.count, 2)
    XCTAssertEqual(coordinator.unsentEnd?.recording.id, recordingA)
    XCTAssertEqual(coordinator.unsentEnd?.save, false)
    XCTAssertNil(coordinator.endReport)

    for offset in 1...3 {
      await coordinator.end(
        save: true, recordingExpected: true,
        expectedRecording: WatchRecordingKey(id: UUID(), start: start.addingTimeInterval(Double(offset) * 600)))
    }
    XCTAssertEqual(coordinator.unsentEnds.count, WatchWorkoutCoordinator.maximumUnsentEnds)
    XCTAssertFalse(
      coordinator.unsentEnds.contains { $0.recording.id == recordingB }, "The oldest Finish is settled")
    // Over the limit again: a Finish goes, never the owed Discard (R4-02).
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: UUID(), start: start.addingTimeInterval(3_000)))
    XCTAssertEqual(coordinator.unsentEnds.count, WatchWorkoutCoordinator.maximumUnsentEnds)
    XCTAssertTrue(coordinator.unsentEnds.contains { $0.recording.id == recordingA && !$0.save })
    XCTAssertNil(coordinator.endReport)
  }

  /// R4-02: only when every owed end is a Discard does the oldest go, and it is reported.
  func testWhenOnlyDiscardsAreOwedTheOldestIsSettledAndReported() async {
    let coordinator = WatchWorkoutCoordinator()
    let first = UUID()
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: first, start: start))
    for offset in 1...WatchWorkoutCoordinator.maximumUnsentEnds {
      await coordinator.end(
        save: false, recordingExpected: true,
        expectedRecording: WatchRecordingKey(id: UUID(), start: start.addingTimeInterval(Double(offset) * 600)))
    }
    XCTAssertEqual(coordinator.unsentEnds.count, WatchWorkoutCoordinator.maximumUnsentEnds)
    XCTAssertFalse(coordinator.unsentEnds.contains { $0.recording.id == first })
    XCTAssertTrue(coordinator.unsentEnds.allSatisfy { !$0.save })
    XCTAssertEqual(coordinator.endReport, WatchWorkoutCoordinator.unsentDiscardReport)
  }

  /// R5-04: a new Finish behind four owed Discards is kept, one over the
  /// limit, with its notice; no Discard is settled for it.
  func testANewFinishBehindFourDiscardsIsKept() async {
    let coordinator = WatchWorkoutCoordinator()
    for offset in 0..<WatchWorkoutCoordinator.maximumUnsentEnds {
      await coordinator.end(
        save: false, recordingExpected: true,
        expectedRecording: WatchRecordingKey(id: UUID(), start: start.addingTimeInterval(Double(offset) * 600)))
    }
    let finish = UUID()
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: finish, start: start.addingTimeInterval(3_600)))
    XCTAssertEqual(coordinator.unsentEnds.count, WatchWorkoutCoordinator.maximumUnsentEnds + 1)
    XCTAssertEqual(coordinator.unsentEnd?.recording.id, finish)
    XCTAssertEqual(coordinator.unsentEnds.filter { !$0.save }.count, 4, "No Discard is given up")
    XCTAssertNil(coordinator.endReport)
    XCTAssertNotNil(coordinator.notice, "The person is still told the Watch may be recording")

    // The next end brings it back to the limit, settling that Finish first.
    await coordinator.end(
      save: true, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: UUID(), start: start.addingTimeInterval(4_200)))
    XCTAssertEqual(coordinator.unsentEnds.count, WatchWorkoutCoordinator.maximumUnsentEnds + 1)
    XCTAssertFalse(coordinator.unsentEnds.contains { $0.recording.id == finish })
  }

  /// R5-01: the Watch's queued discard notice settles that recording's owed
  /// ends without a report, and the discard is reported once, whichever of
  /// the notice and the snapshot arrives first.
  func testADiscardNoticeFromTheWatchIsReportedOnce() async {
    let coordinator = WatchWorkoutCoordinator()
    var discarded: [WatchRecordingKey] = []
    coordinator.onRecordingDiscarded = { recording, _ in discarded.append(recording) }
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    let notice = try? XCTUnwrap(WatchDiscardNotice(recordingID: recordingA, start: start))
    guard let notice else { return XCTFail("A notice with an identifier") }
    coordinator.receivedDiscardNotice(notice)
    XCTAssertEqual(discarded, [WatchRecordingKey(id: recordingA)])
    XCTAssertTrue(coordinator.unsentEnds.isEmpty, "Its owed Discard is settled")
    XCTAssertNil(coordinator.endReport, "The Watch did discard it: nothing to report")

    coordinator.receivedDiscardNotice(notice)
    coordinator.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: start, elapsed: 60, discarded: true, recordingID: recordingA))
    XCTAssertEqual(discarded.count, 1, "Once per recording")

    let other = WatchWorkoutCoordinator()
    var otherDiscarded = 0
    other.onRecordingDiscarded = { _, _ in otherDiscarded += 1 }
    other.apply(
      metrics: WatchMetrics(
        state: .ended, startedAt: start, elapsed: 60, discarded: true, recordingID: recordingB))
    if let late = WatchDiscardNotice(recordingID: recordingB, start: nil) {
      other.receivedDiscardNotice(late)
    }
    XCTAssertEqual(otherDiscarded, 1, "The notice after the snapshot reports nothing more")
  }

  /// RN2-06: while the start sheet waits, an earlier recording owed a Discard
  /// that mirrors again gets its Discard and is not taken for the new start.
  func testAnOldRecordingMirroringWhileWaitingIsNotTheNewStart() async {
    let coordinator = WatchWorkoutCoordinator()
    var started: [String] = []
    coordinator.onWatchStarted = { started.append($0) }
    await coordinator.end(
      save: false, recordingExpected: true,
      expectedRecording: WatchRecordingKey(id: recordingA, start: start))
    coordinator.waitForTesting(routineID: "legs", routineName: "Legs")

    let old = FakeMirroredSession()
    coordinator.follow(old)
    XCTAssertTrue(started.isEmpty, "Not yet known which recording this is")
    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    XCTAssertEqual(old.sent, [.end(save: false, recording: recordingA)])
    XCTAssertTrue(started.isEmpty, "The old recording is not the start the person asked for")
    XCTAssertEqual(coordinator.phase, .waiting(routineID: "legs", routineName: "Legs"))
    hear(coordinator, recording: recordingA, state: .ended, discarded: true)
    coordinator.didChange(to: .ended, from: old)
    XCTAssertNil(coordinator.endReport, "The Watch confirmed its Discard")

    let new = FakeMirroredSession()
    coordinator.follow(new)
    hear(coordinator, recording: recordingB, startedAt: .now)
    XCTAssertEqual(started, ["legs"])
    XCTAssertEqual(coordinator.phase, .recording)
  }

  /// RN-04: a new routine tap keeps an unsent Discard, and that recording
  /// still gets it when it reconnects.
  func testAnUnsentDiscardSurvivesANewStartAndStillReachesItsRecording() async {
    let coordinator = WatchWorkoutCoordinator()
    let away = FakeMirroredSession()
    away.fails = true
    coordinator.follow(away)
    hear(coordinator, recording: recordingA)
    await coordinator.end(save: false)
    coordinator.didDisconnect(from: away)
    coordinator.reset()
    XCTAssertEqual(coordinator.unsentEnd?.save, false)

    let back = FakeMirroredSession()
    coordinator.follow(back)
    hear(coordinator, recording: recordingA)
    await coordinator.resend?.value
    XCTAssertEqual(back.sent, [.end(save: false, recording: recordingA)])
  }

  /// RN-04: a later Finish never saves a recording whose last request was Discard.
  func testAFinishNeverSavesARecordingThatWasDiscarded() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession()
    session.fails = true
    coordinator.follow(session)
    await coordinator.end(save: false)
    session.fails = false
    let outcome = await coordinator.end(save: true)
    XCTAssertEqual(session.sent, [.end(save: false)])
    XCTAssertEqual(outcome, .delivered(save: false), "Sign-out says it won't be saved (RN2-03)")
  }

  /// RN-05: an end that fails after the Watch already reported its end leaves
  /// nothing owed and raises no alert.
  func testAnEndThatFailsAfterTheWatchEndedIsNotReported() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession()
    session.fails = true
    session.whileSending = { @MainActor in
      coordinator.didChange(to: .ended, from: session)
    }
    coordinator.follow(session)
    await coordinator.end(save: true)
    XCTAssertEqual(coordinator.phase, .ended)
    XCTAssertNil(coordinator.unsentEnd)
  }

  /// RN-07: a Watch only saving an earlier recording is not "already recording".
  func testAWatchThatIsOnlySavingIsNotAlreadyRecording() {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession()
    coordinator.follow(session)
    XCTAssertTrue(StartWorkoutSheet.watchAlreadyRecording(coordinator))
    coordinator.didChange(to: .stopped, from: session)
    XCTAssertEqual(coordinator.phase, .ending)
    XCTAssertFalse(StartWorkoutSheet.watchAlreadyRecording(coordinator))
    let lost = WatchWorkoutCoordinator()
    let gone = FakeMirroredSession()
    lost.follow(gone)
    lost.didDisconnect(from: gone)
    XCTAssertFalse(StartWorkoutSheet.watchAlreadyRecording(lost), "Not while it can't be heard")
  }

  /// RN-06: a recovered stopped recording ends when it stopped, not at relaunch.
  func testARecoveredStopUsesTheKnownEndNotTheRelaunch() {
    let now = start.addingTimeInterval(7_200)
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: start.addingTimeInterval(900), collectionEnd: nil, collectionStart: start,
        elapsed: 600, now: now),
      start.addingTimeInterval(900))
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: start.addingTimeInterval(800), collectionStart: start,
        elapsed: 600, now: now),
      start.addingTimeInterval(800))
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: nil, collectionStart: start, elapsed: 600, now: now),
      start.addingTimeInterval(600))
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: nil, collectionStart: nil, elapsed: 0, now: now), now)
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: nil, collectionStart: start, elapsed: .infinity, now: now),
      start)
    // RN2-09: paused time isn't active time, so a later sample or pause event
    // is the floor; the known ends still win, and `now` still caps it.
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: nil, collectionStart: start, elapsed: 600,
        latestActivity: start.addingTimeInterval(1_500), now: now),
      start.addingTimeInterval(1_500))
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: start.addingTimeInterval(900), collectionEnd: nil, collectionStart: start,
        elapsed: 600, latestActivity: start.addingTimeInterval(1_500), now: now),
      start.addingTimeInterval(900))
    XCTAssertEqual(
      WatchRecovery.stopDate(
        sessionEnd: nil, collectionEnd: nil, collectionStart: start, elapsed: 600,
        latestActivity: now.addingTimeInterval(60), now: now),
      now)
  }

  /// RN2-03: signing out says only what the Watch was asked, never a save
  /// that isn't known to have happened.
  func testSigningOutSaysOnlyWhatTheWatchWasAsked() {
    let asked = AppModel.signOutWatchMessage(.delivered(save: true))
    XCTAssertTrue(asked?.contains("asked your Apple Watch to end") == true, asked ?? "")
    XCTAssertFalse(asked?.contains("was saved") == true)
    let discarded = AppModel.signOutWatchMessage(.delivered(save: false))
    XCTAssertTrue(discarded?.contains("won’t be saved") == true, discarded ?? "")
    XCTAssertNil(
      AppModel.signOutWatchMessage(.notDelivered),
      "The \"may still be recording\" alert says it instead")
    XCTAssertNil(AppModel.signOutWatchMessage(.nothingToEnd))
    XCTAssertNil(AppModel.signOutWatchMessage(.endedOnWatch))
  }

  // MARK: - Watch-only recording, then Start on the iPhone (OPUS-05 W-07)

  func testANewStartKeepsALiveWatchOnlyRecording() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.follow(FakeMirroredSession())
    coordinator.apply(metrics: snapshot(), at: start)
    coordinator.reset()
    XCTAssertEqual(coordinator.phase, .recording)
    XCTAssertEqual(coordinator.metrics?.heartRate, 142, "Live readings are kept")
    coordinator.refreshStaleness(now: start.addingTimeInterval(WatchLink.staleAfter + 5))
    XCTAssertTrue(coordinator.isReadingStale, "A silent Watch still shows as stale")
    XCTAssertTrue(StartWorkoutSheet.watchAlreadyRecording(coordinator))
    XCTAssertFalse(StartWorkoutSheet.watchAlreadyRecording(WatchWorkoutCoordinator()))
  }

  // MARK: - WatchConnectivity activation (OPUS-05 W-04, OPUS-03 M-1)

  func testAFailedActivationIsAskedForAgain() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.activationFinished(activated: false)
    XCTAssertFalse(coordinator.activationRequested, "Check again must call activate() again")
  }

  func testWaitingForActivationIsBounded() async {
    let waiters = ActivationWaiters()
    let started = Date.now
    await waiters.wait(timeout: .milliseconds(100)) { false }
    XCTAssertLessThan(Date.now.timeIntervalSince(started), 5)
    XCTAssertEqual(waiters.count, 0)

    await waiters.wait(timeout: .seconds(60)) { true }
    XCTAssertEqual(waiters.count, 0, "Already activated: no wait at all")

    let pending = Task { await waiters.wait(timeout: .seconds(60)) { false } }
    while waiters.count == 0 { await Task.yield() }
    waiters.resumeAll()
    await pending.value
    XCTAssertEqual(waiters.count, 0)
  }

  // MARK: - Watch-side rules shared with the iPhone

  func testTheWatchTreatsADeliveredMessageAsTheLinkBeingBack() {
    var link = WatchMirrorLink()
    link.mirroringStarted()
    link.disconnected()
    XCTAssertFalse(link.isMirrored)
    // HealthKit reconnected by itself; the Watch only learns it from traffic.
    link.delivered()
    XCTAssertTrue(link.isMirrored)
    link.disconnected()
    link.heardFromPhone()
    XCTAssertTrue(link.isMirrored)
  }

  func testRecoveryFinishesAStoppedSessionInsteadOfShowingRunning() {
    XCTAssertEqual(WatchRecovery.action(for: .running), .running)
    XCTAssertEqual(WatchRecovery.action(for: .paused), .paused)
    XCTAssertEqual(WatchRecovery.action(for: .stopped), .finishStopped)
    XCTAssertEqual(WatchRecovery.action(for: .ended), .nothingToRecover)
  }

  func testTheWatchClockFollowsTheLocale() {
    let english = Locale(identifier: "en_US")
    XCTAssertEqual(WatchClock.text(307, locale: english), "05:07")
    XCTAssertEqual(WatchClock.text(3_907, locale: english), "1:05:07")
    let arabicDigits = WatchClock.text(307, locale: Locale(identifier: "en_US@numbers=arab"))
    XCTAssertFalse(arabicDigits.contains("5"), arabicDigits)
    XCTAssertTrue(arabicDigits.contains("\u{0665}"), "Arabic-Indic five: \(arabicDigits)")
    XCTAssertEqual(WatchClock.text(.infinity, locale: english), "00:00")
  }
}
