import FORMACore
import Foundation
import WatchConnectivity
import XCTest

@testable import FORMA

/// Stands in for a mirrored `HKWorkoutSession`, which can't be made off a device.
/// Unchecked: the tests touch it only from the main actor, one send at a time.
private final class FakeMirroredSession: MirroredWorkoutSession, @unchecked Sendable {
  var startDate: Date?
  var fails = false
  /// Runs while the send is in flight, before it fails or lands.
  var whileSending: (@Sendable () async -> Void)?
  private(set) var sent: [WatchWorkoutMessage] = []

  init(startDate: Date? = nil) { self.startDate = startDate }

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
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  private func snapshot(heartRate: Double? = 142) -> WatchMetrics {
    WatchMetrics(state: .running, startedAt: start, elapsed: 120, heartRate: heartRate)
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
    coordinator.onRecordingEnded = { summary, _ in reported.append(summary) }
    coordinator.apply(metrics: snapshot(), at: start)
    var final = snapshot()
    final.state = .ended
    final.elapsed = 130
    coordinator.apply(metrics: final, at: start)
    coordinator.apply(metrics: final, at: start.addingTimeInterval(1))
    XCTAssertEqual(reported.map(\.elapsedSeconds), [130], "Ended is reported once")

    let discarding = WatchWorkoutCoordinator()
    discarding.onRecordingEnded = { summary, _ in reported.append(summary) }
    final.discarded = true
    discarding.apply(metrics: final, at: start)
    XCTAssertEqual(reported.count, 1, "A discarded recording is never stored")
    XCTAssertNil(discarding.summary)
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
    let away = FakeMirroredSession(startDate: start)
    away.fails = true
    coordinator.follow(away)
    await coordinator.end(save: false)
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

    // HealthKit reconnects with a new instance of the same recording.
    let back = FakeMirroredSession(startDate: start.addingTimeInterval(0.3))
    coordinator.follow(back)
    await coordinator.resend?.value
    XCTAssertEqual(back.sent, [.end(save: false)], "The same Discard goes as soon as it can")
    XCTAssertEqual(coordinator.phase, .ending)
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
    await coordinator.end(save: true, recordingExpected: true, expectedStart: start)
    XCTAssertEqual(coordinator.phase, .idle)
    XCTAssertEqual(coordinator.unsentEnd?.save, true)
    XCTAssertTrue(coordinator.notice?.contains("isn't connected") == true)

    // If that recording mirrors again, the Finish reaches it then.
    let session = FakeMirroredSession(startDate: start)
    coordinator.follow(session)
    await coordinator.resend?.value
    XCTAssertEqual(session.sent, [.end(save: true)])
  }

  /// RN-01: an old request never ends, or throws away, a different recording.
  func testAnOldDiscardNeverReachesANewRecording() async {
    let coordinator = WatchWorkoutCoordinator()
    let old = FakeMirroredSession(startDate: start)
    old.fails = true
    coordinator.follow(old)
    await coordinator.end(save: false)
    coordinator.didDisconnect(from: old)
    XCTAssertNotNil(coordinator.unsentEnd)

    // The old one ended on the Watch out of range; later a new one starts there.
    let new = FakeMirroredSession(startDate: start.addingTimeInterval(1_800))
    coordinator.follow(new)
    await coordinator.resend?.value
    XCTAssertTrue(new.sent.isEmpty, "Nothing is sent to the new recording")
    XCTAssertNil(coordinator.unsentEnd, "The recording it named has ended")
    XCTAssertEqual(coordinator.phase, .recording)

    // A recording whose start isn't known isn't sent to either.
    let unknown = WatchWorkoutCoordinator()
    await unknown.end(save: false, recordingExpected: true, expectedStart: nil)
    let anyRecording = FakeMirroredSession(startDate: start)
    unknown.follow(anyRecording)
    await unknown.resend?.value
    await unknown.retryUnsentEnd()
    XCTAssertTrue(anyRecording.sent.isEmpty, "Never sent blind")
  }

  /// RN-04: a new routine tap keeps an unsent Discard, and that recording
  /// still gets it when it reconnects.
  func testAnUnsentDiscardSurvivesANewStartAndStillReachesItsRecording() async {
    let coordinator = WatchWorkoutCoordinator()
    let away = FakeMirroredSession(startDate: start)
    away.fails = true
    coordinator.follow(away)
    await coordinator.end(save: false)
    coordinator.didDisconnect(from: away)
    coordinator.reset()
    XCTAssertEqual(coordinator.unsentEnd?.save, false)

    let back = FakeMirroredSession(startDate: start)
    coordinator.follow(back)
    await coordinator.resend?.value
    XCTAssertEqual(back.sent, [.end(save: false)])
  }

  /// RN-04: a later Finish never saves a recording whose last request was Discard.
  func testAFinishNeverSavesARecordingThatWasDiscarded() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession(startDate: start)
    session.fails = true
    coordinator.follow(session)
    await coordinator.end(save: false)
    session.fails = false
    await coordinator.end(save: true)
    XCTAssertEqual(session.sent, [.end(save: false)])
  }

  /// RN-05: an end that fails after the Watch already reported its end leaves
  /// nothing owed and raises no alert.
  func testAnEndThatFailsAfterTheWatchEndedIsNotReported() async {
    let coordinator = WatchWorkoutCoordinator()
    let session = FakeMirroredSession(startDate: start)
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
    let session = FakeMirroredSession(startDate: start)
    coordinator.follow(session)
    XCTAssertTrue(StartWorkoutSheet.watchAlreadyRecording(coordinator))
    coordinator.didChange(to: .stopped, from: session)
    XCTAssertEqual(coordinator.phase, .ending)
    XCTAssertFalse(StartWorkoutSheet.watchAlreadyRecording(coordinator))
    let lost = WatchWorkoutCoordinator()
    let gone = FakeMirroredSession(startDate: start)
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
  }

  // MARK: - Watch-only recording, then Start on the iPhone (OPUS-05 W-07)

  func testANewStartKeepsALiveWatchOnlyRecording() {
    let coordinator = WatchWorkoutCoordinator()
    coordinator.follow(FakeMirroredSession(startDate: start))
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
