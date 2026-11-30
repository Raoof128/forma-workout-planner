import FORMACore
import Foundation
import WatchConnectivity
import XCTest

@testable import FORMA

/// Stands in for a mirrored `HKWorkoutSession`, which can't be made off a device.
/// Unchecked: the tests touch it only from the main actor, one send at a time.
private final class FakeMirroredSession: MirroredWorkoutSession, @unchecked Sendable {
  var fails = false
  private(set) var sent: [WatchWorkoutMessage] = []

  func sendToRemoteWorkoutSession(data: Data) async throws {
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
    coordinator.onRecordingEnded = { reported.append($0) }
    coordinator.apply(metrics: snapshot(), at: start)
    var final = snapshot()
    final.state = .ended
    final.elapsed = 130
    coordinator.apply(metrics: final, at: start)
    coordinator.apply(metrics: final, at: start.addingTimeInterval(1))
    XCTAssertEqual(reported.map(\.elapsedSeconds), [130], "Ended is reported once")

    let discarding = WatchWorkoutCoordinator()
    discarding.onRecordingEnded = { reported.append($0) }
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
    XCTAssertNil(coordinator.unsentEnd)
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

    let back = FakeMirroredSession()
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
    await coordinator.end(save: true, recordingExpected: true)
    XCTAssertEqual(coordinator.phase, .idle)
    XCTAssertEqual(coordinator.unsentEnd?.save, true)
    XCTAssertTrue(coordinator.notice?.contains("isn't connected") == true)

    // If the Watch mirrors again, the Finish reaches it then.
    let session = FakeMirroredSession()
    coordinator.follow(session)
    await coordinator.resend?.value
    XCTAssertEqual(session.sent, [.end(save: true)])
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
    XCTAssertTrue(StartWorkoutSheet.watchAlreadyRecording(coordinator.phase))
    XCTAssertFalse(StartWorkoutSheet.watchAlreadyRecording(.idle))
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
