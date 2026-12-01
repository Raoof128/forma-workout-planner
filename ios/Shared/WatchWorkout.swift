import Foundation
import HealthKit

/// Compiled into both the iPhone and Apple Watch apps. Sets, weights and notes
/// stay in the FORMA workspace on the iPhone. The Watch records heart rate and
/// energy samples into Apple Health; only a rounded summary of them (recorded
/// time, average and highest heart rate, active energy) is stored with the
/// finished workout in the workspace (`WorkoutWatchSummary`).
enum WatchWorkout {
  /// FORMA logs resistance training; Health shows it as Traditional Strength Training.
  static func configuration() -> HKWorkoutConfiguration {
    let configuration = HKWorkoutConfiguration()
    configuration.activityType = .traditionalStrengthTraining
    configuration.locationType = .indoor
    return configuration
  }

  static let shareTypes: Set<HKSampleType> = [
    HKObjectType.workoutType(),
    HKQuantityType(.activeEnergyBurned),
    HKQuantityType(.heartRate),
  ]

  /// Only what FORMA shows while recording: the live heart rate and energy.
  /// FORMA never queries saved workouts, so it doesn't ask to read them, and
  /// basal energy was requested once but never read. Writing workouts is
  /// `shareTypes`, which recovery and mirroring rely on.
  static let readTypes: Set<HKObjectType> = [
    HKQuantityType(.heartRate),
    HKQuantityType(.activeEnergyBurned),
  ]

  /// Application-context keys the iPhone sets before opening the Watch app.
  static let routineNameKey = "pendingRoutineName"
  static let requestedAtKey = "pendingRequestedAt"
}

/// Messages over the mirrored workout session (iOS 17 / watchOS 10).
enum WatchWorkoutMessage: Codable, Equatable, Sendable {
  /// Watch to iPhone while recording: on a change, at most every 2 seconds,
  /// and at least every 20 seconds as a heartbeat.
  case metrics(WatchMetrics)
  /// iPhone to Watch. `recording` names the recording an end is meant for
  /// (`WatchMetrics.recordingID`); a Watch recording a different one ignores
  /// it. Optional both ways: an older iPhone or Watch build neither sends nor
  /// reads it.
  case pause
  case resume
  case end(save: Bool, recording: UUID? = nil)

  func encoded() throws -> Data { try JSONEncoder().encode(self) }
  static func decode(_ data: Data) -> WatchWorkoutMessage? {
    try? JSONDecoder().decode(WatchWorkoutMessage.self, from: data)
  }
}

struct WatchMetrics: Codable, Equatable, Sendable {
  enum State: String, Codable, Sendable { case running, paused, ended }

  var state: State
  var startedAt: Date
  /// Active (unpaused) time, as HealthKit's builder reports it.
  var elapsed: TimeInterval
  var heartRate: Double?
  var averageHeartRate: Double?
  /// The highest heart rate so far. Optional, so a Watch on an older build
  /// that never sends it still decodes.
  var maxHeartRate: Double?
  /// Kilocalories of active energy.
  var activeEnergy: Double?
  /// Set on the final snapshot when the recording was thrown away, so the
  /// iPhone doesn't keep numbers the person chose to discard.
  var discarded: Bool?
  /// When the Watch sent this snapshot. Delivery can be batched minutes late
  /// after the iPhone app was suspended, so freshness is judged from this,
  /// not from arrival. Optional for snapshots from older Watch builds.
  var sentAt: Date?
  /// A random identifier the Watch makes when this recording starts, the same
  /// in every snapshot of it, so the iPhone can tell recordings apart without
  /// comparing its clock or its mirrored copy of the session with the Watch.
  /// Optional: older Watch builds don't send it, and a recording the Watch
  /// restored after a relaunch may not have kept it; `startedAt` decides then.
  var recordingID: UUID?
}

/// The Watch's view of whether the iPhone is following its workout. After a
/// dropped link HealthKit reconnects by itself and tells the Watch (the
/// primary side) nothing, so a message delivered to the iPhone, or one
/// received from it, counts as proof the link is back. Sends are attempted
/// whatever this says; it only drives the "iPhone not connected" row.
struct WatchMirrorLink: Equatable, Sendable {
  private(set) var isMirrored = false

  mutating func mirroringStarted() { isMirrored = true }
  mutating func delivered() { isMirrored = true }
  mutating func heardFromPhone() { isMirrored = true }
  mutating func disconnected() { isMirrored = false }
}

/// What the Watch does with a session HealthKit hands back after FORMA was
/// relaunched mid-workout.
enum WatchRecovery: Equatable, Sendable {
  /// Reattach and keep recording.
  case running, paused
  /// It stopped (FORMA quit while saving): finish the save, never show Running.
  case finishStopped
  /// It has already ended; there is nothing to reattach.
  case nothingToRecover

  /// When a recovered, stopped recording stopped. In order: the session's own
  /// end, the end its collection already had, then its start plus the active
  /// time recorded, and only failing all of those the relaunch time. Never
  /// before the start, never after `now`.
  ///
  /// Active time leaves out pauses, so start plus active time can fall before
  /// the recording's last sample or pause event. `latestActivity` (the latest
  /// of those the builder holds) is a floor for that estimate, so collection
  /// never ends before data it already has (review RN2-09).
  static func stopDate(
    sessionEnd: Date?, collectionEnd: Date?, collectionStart: Date?, elapsed: TimeInterval,
    latestActivity: Date? = nil, now: Date
  ) -> Date {
    let estimate = collectionStart.map { start in
      let active = start.addingTimeInterval(max(0, elapsed.isFinite ? elapsed : 0))
      return max(active, latestActivity ?? active)
    }
    let candidate = sessionEnd ?? collectionEnd ?? estimate ?? now
    var stop = min(candidate, now)
    if let collectionStart { stop = max(stop, collectionStart) }
    return stop
  }

  static func action(for state: HKWorkoutSessionState) -> WatchRecovery {
    switch state {
    case .paused: .paused
    case .stopped: .finishStopped
    case .ended: .nothingToRecover
    default: .running
    }
  }
}

/// The Watch's elapsed-time clock ("05:07", or "1:05:07" after the first
/// hour) in the wearer's own digits and separators, as the iPhone's
/// `WorkoutClock` does. In Shared so the iPhone tests can check it.
enum WatchClock {
  static func text(_ interval: TimeInterval, locale: Locale) -> String {
    // Capped at two days, far past any workout, so the conversion is safe.
    let seconds = interval.isFinite ? Int(min(max(0, interval), 86_400 * 2)) : 0
    let duration = Duration.seconds(seconds)
    if seconds >= 3_600 {
      return duration.formatted(.time(pattern: .hourMinuteSecond).locale(locale))
    }
    return duration.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 2)).locale(locale))
  }
}
