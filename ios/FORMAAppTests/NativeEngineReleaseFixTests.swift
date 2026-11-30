import FORMACore
import FORMASurfaces
import Foundation
import UserNotifications
import XCTest

@testable import FORMA

/// Release fixes in the workout engine's app layer (2026-11-30): LA-3, LA-4 / L-6, A18-01.

@MainActor
private final class SystemEndingActivityHost: WorkoutActivityHost {
  var isForeground = true
  var areActivitiesEnabled = true
  var activities: [RunningWorkoutActivity] = []
  private(set) var requests = 0
  private var continuations: [String: AsyncStream<RunningWorkoutActivity.Phase>.Continuation] = [:]

  func running() -> [RunningWorkoutActivity] { activities }

  func request(
    sessionID: String, ownerEpoch: String, state: WorkoutActivityState, staleDate: Date
  ) throws -> RunningWorkoutActivity {
    requests += 1
    let activity = RunningWorkoutActivity(
      id: "activity-\(requests)", sessionID: sessionID, ownerEpoch: ownerEpoch, state: state,
      phase: .active)
    activities.append(activity)
    return activity
  }

  func update(id: String, state: WorkoutActivityState, staleDate: Date) async {}

  func end(id: String) async { activities.removeAll { $0.id == id } }

  func phases(of id: String) -> AsyncStream<RunningWorkoutActivity.Phase> {
    AsyncStream { continuations[id] = $0 }
  }

  private var enablement: AsyncStream<Bool>.Continuation?

  func enablementChanges() -> AsyncStream<Bool> {
    AsyncStream { enablement = $0 }
  }

  /// The person flips Live Activities for FORMA in Settings while the app is in the background.
  func setEnabledInSettings(_ enabled: Bool) {
    areActivitiesEnabled = enabled
    enablement?.yield(enabled)
  }

  func move(_ id: String, to phase: RunningWorkoutActivity.Phase) {
    guard let index = activities.firstIndex(where: { $0.id == id }) else { return }
    activities[index].phase = phase
    continuations[id]?.yield(phase)
  }
}

@MainActor
final class LiveActivitySystemEndTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_793_200_000)

  private func target(done: Int = 0) -> WorkoutLiveActivityController.Target {
    .init(
      sessionID: "s1", ownerEpoch: "owner-a",
      state: WorkoutActivityState(
        .init(
          sessionID: "s1", title: "Upper body", exercise: "Bench press", exerciseIndex: 0,
          exerciseCount: 2, exerciseDoneSets: done, exerciseSetCount: 3, doneSets: done,
          totalSets: 6, startedAt: now.addingTimeInterval(-300), restEnd: nil,
          restPausedSeconds: nil, restSeconds: 90),
        now: now))
  }

  private func settleWatchers() async {
    for _ in 0..<5 { await Task.yield() }
  }

  func testAnActivityTheSystemEndedComesBackAtTheNextUpdate() async {
    let host = SystemEndingActivityHost()
    let controller = WorkoutLiveActivityController(host: host, now: { self.now })
    controller.sync(target())
    await controller.settle()
    // The eight-hour limit, or Live Activities turned off for FORMA.
    host.move("activity-1", to: .ended)
    await settleWatchers()
    controller.sync(target(done: 1))
    await controller.settle()
    XCTAssertEqual(host.requests, 2)
    XCTAssertEqual(host.activities.map(\.phase), [.active])
  }

  func testTurningActivitiesOffAndOnAgainForgetsAnEarlierSwipe() async {
    let host = SystemEndingActivityHost()
    let controller = WorkoutLiveActivityController(host: host, now: { self.now })
    controller.sync(target())
    await controller.settle()
    host.move("activity-1", to: .dismissed)
    await settleWatchers()
    controller.sync(target(done: 1), force: true)
    await controller.settle()
    XCTAssertEqual(host.requests, 1, "A swipe is still respected for this workout")
    host.areActivitiesEnabled = false
    controller.sync(target(done: 1), force: true)
    await controller.settle()
    host.areActivitiesEnabled = true
    controller.sync(target(done: 1), force: true)
    await controller.settle()
    XCTAssertEqual(host.requests, 2)
  }
}

@MainActor
final class LiveActivityReEnableTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_793_200_000)

  private func target() -> WorkoutLiveActivityController.Target {
    .init(
      sessionID: "s1", ownerEpoch: "owner-a",
      state: WorkoutActivityState(
        .init(
          sessionID: "s1", title: "Upper body", exercise: "Bench press", exerciseIndex: 0,
          exerciseCount: 2, exerciseDoneSets: 0, exerciseSetCount: 3, doneSets: 0,
          totalSets: 6, startedAt: now.addingTimeInterval(-300), restEnd: nil,
          restPausedSeconds: nil, restSeconds: 90),
        now: now))
  }

  /// Review R-04: no reconcile pass runs while FORMA is in the background, so only the system's
  /// enablement updates can tell the controller that activities were turned off and on again.
  func testTurningActivitiesOffAndOnInTheBackgroundBringsTheCardBack() async {
    let host = SystemEndingActivityHost()
    let controller = WorkoutLiveActivityController(host: host, now: { self.now })
    controller.sync(target())
    await controller.settle()
    // However iOS reports the switch-off, assume the worst: as a dismissal.
    host.move("activity-1", to: .dismissed)
    for _ in 0..<5 { await Task.yield() }
    host.setEnabledInSettings(false)
    host.setEnabledInSettings(true)
    for _ in 0..<10 { await Task.yield() }
    await controller.settle()
    XCTAssertEqual(host.requests, 2)
  }

  func testAnEnablementReadingBeforeTheFirstSyncNeverEndsARunningCard() async {
    let host = SystemEndingActivityHost()
    let controller = WorkoutLiveActivityController(host: host, now: { self.now })
    _ = try? host.request(
      sessionID: "s1", ownerEpoch: "owner-a", state: target().state, staleDate: now)
    host.setEnabledInSettings(true)
    for _ in 0..<10 { await Task.yield() }
    await controller.settle()
    XCTAssertEqual(host.activities.count, 1)
  }
}

final class ReceiptWatchNoticeTests: XCTestCase {
  func testTheUnsentEndNoticeShowsOnTheReceiptWithoutAWatchSummary() {
    let notice = "Your Apple Watch may still be recording."
    XCTAssertEqual(WorkoutReceipt.standaloneWatchNotice(hasSummary: false, notice: notice), notice)
    // With a summary the Watch card carries the notice, so it is not shown twice.
    XCTAssertNil(WorkoutReceipt.standaloneWatchNotice(hasSummary: true, notice: notice))
    XCTAssertNil(WorkoutReceipt.standaloneWatchNotice(hasSummary: false, notice: nil))
  }
}

@MainActor
final class RestReminderOrderingTests: XCTestCase {
  /// A centre whose `add` is held until released, so a newer call can overtake it.
  private final class SlowCenter: RestNotificationCenter, @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var stored: Set<String> = []
    private var started = 0

    var pending: Set<String> { lock.withLock { stored } }
    var addsStarted: Int { lock.withLock { started } }

    func status() async -> UNAuthorizationStatus { .authorized }
    func askPermission() async -> Bool { true }

    func schedule(_ request: UNNotificationRequest) async {
      await withCheckedContinuation { continuation in
        lock.withLock {
          started += 1
          waiting.append(continuation)
        }
      }
      _ = lock.withLock { stored.insert(request.identifier) }
    }

    func cancel(identifier: String) { _ = lock.withLock { stored.remove(identifier) } }

    func releaseAll() {
      let held = lock.withLock {
        defer { waiting.removeAll() }
        return waiting
      }
      held.forEach { $0.resume() }
    }
  }

  private let now = 1_792_700_000_000.0

  private func waitForAdd(_ center: SlowCenter) async {
    for _ in 0..<200 where center.addsStarted == 0 { await Task.yield() }
  }

  func testReturningToTheAppWhileAReminderIsBeingAddedLeavesNothingPending() async {
    let center = SlowCenter()
    let reminder = RestReminder(center: center)
    let leaving = Task {
      await reminder.sync(restEnd: now + 90_000, muted: false, appActive: false, now: now)
    }
    await waitForAdd(center)
    XCTAssertEqual(center.addsStarted, 1)
    let returning = Task {
      await reminder.sync(restEnd: now + 90_000, muted: false, appActive: true, now: now)
    }
    await Task.yield()
    center.releaseAll()
    await leaving.value
    await returning.value
    XCTAssertTrue(center.pending.isEmpty, "A stale \"Rest finished\" stayed pending")
  }

  func testSkippingFromTheLockScreenWhileAReminderIsBeingAddedCancelsIt() async {
    let center = SlowCenter()
    let reminder = RestReminder(center: center)
    let leaving = Task {
      await reminder.sync(restEnd: now + 90_000, muted: false, appActive: false, now: now)
    }
    await waitForAdd(center)
    reminder.cancel()
    center.releaseAll()
    await leaving.value
    for _ in 0..<20 { await Task.yield() }
    XCTAssertTrue(center.pending.isEmpty)
  }
}

final class LiftingVolumeChangeWordingTests: XCTestCase {
  func testTheChangeCapsuleSaysTheDirectionInWords() {
    XCTAssertEqual(VolumeChart.changeSummary(from: 1_000, to: 1_120), "Up 12% on previous")
    XCTAssertEqual(VolumeChart.changeSummary(from: 1_000, to: 880), "Down 12% on previous")
    XCTAssertEqual(VolumeChart.changeSummary(from: 1_000, to: 1_001), "Same as before")
  }
}
