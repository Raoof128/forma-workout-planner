import Foundation

/// What an Apple Watch recorded for a finished workout, in whole numbers. The
/// web schema (`watchSummarySchema` in src/storage.js) has the same fields and
/// bounds; only history sessions carry one.
public struct WorkoutWatchSummary: Codable, Equatable, Sendable {
  /// Active (unpaused) time the Watch recorded.
  public var elapsedSeconds: Int
  public var averageHeartRate: Int?
  public var maxHeartRate: Int?
  public var activeEnergyKcal: Int?

  public init(
    elapsedSeconds: Int, averageHeartRate: Int? = nil, maxHeartRate: Int? = nil,
    activeEnergyKcal: Int? = nil
  ) {
    self.elapsedSeconds = elapsedSeconds
    self.averageHeartRate = averageHeartRate
    self.maxHeartRate = maxHeartRate
    self.activeEnergyKcal = activeEnergyKcal
  }

  public static let heartRateRange = 25...250
  public static let elapsedRange = 0...86_400
  public static let energyRange = 0...10_000

  /// Rounds live readings into a summary the workspace accepts. A reading
  /// outside the stored bounds is dropped rather than clamped, so a sensor
  /// glitch is never saved as a real number; time is capped at one day.
  public init(
    elapsed: TimeInterval, averageHeartRate: Double?, maxHeartRate: Double?,
    activeEnergy: Double?
  ) {
    // Readings arrive from another device. The range is checked in `Double`
    // before converting: `Int(_: Double)` traps on a finite value past Int.max.
    func whole(_ value: Double?, in range: ClosedRange<Int>) -> Int? {
      guard let value, value.isFinite else { return nil }
      let rounded = value.rounded()
      guard rounded >= Double(range.lowerBound), rounded <= Double(range.upperBound) else {
        return nil
      }
      return Int(rounded)
    }
    let limit = Double(Self.elapsedRange.upperBound)
    let seconds = elapsed.isFinite ? Int(min(max(0, elapsed.rounded(.down)), limit)) : 0
    var average = whole(averageHeartRate, in: Self.heartRateRange)
    let maximum = whole(maxHeartRate, in: Self.heartRateRange)
    if let a = average, let m = maximum, m < a { average = m }
    self.init(
      elapsedSeconds: min(seconds, Self.elapsedRange.upperBound), averageHeartRate: average,
      maxHeartRate: maximum, activeEnergyKcal: whole(activeEnergy, in: Self.energyRange))
  }

  /// Whether this summary is inside the bounds the web schema enforces.
  public var isValid: Bool {
    guard Self.elapsedRange.contains(elapsedSeconds) else { return false }
    for rate in [averageHeartRate, maxHeartRate].compactMap({ $0 })
    where !Self.heartRateRange.contains(rate) { return false }
    if let average = averageHeartRate, let maximum = maxHeartRate, maximum < average {
      return false
    }
    if let energy = activeEnergyKcal, !Self.energyRange.contains(energy) { return false }
    return true
  }
}

/// Progress's Apple Watch card: what the Watch recorded across finished
/// workouts. The web's `watchTotals` (src/watchSummary.js) gives the same numbers.
public struct WatchTotals: Equatable, Sendable {
  public var workouts: Int
  /// Average heart rate weighted by each workout's recorded time.
  public var averageHeartRate: Int?
  public var highestHeartRate: Int?
  public var activeEnergyKcal: Int
  public var elapsedSeconds: Int

  public init(_ history: [WorkoutSession]) {
    var workouts = 0
    var weighted = 0.0
    var weightedSeconds = 0
    var highest: Int?
    var energy = 0
    var elapsed = 0
    for summary in history.lazy.compactMap(\.watch) {
      workouts += 1
      elapsed += summary.elapsedSeconds
      energy += summary.activeEnergyKcal ?? 0
      if let average = summary.averageHeartRate, summary.elapsedSeconds > 0 {
        weighted += Double(average * summary.elapsedSeconds)
        weightedSeconds += summary.elapsedSeconds
      }
      if let maximum = summary.maxHeartRate { highest = max(highest ?? maximum, maximum) }
    }
    self.workouts = workouts
    averageHeartRate =
      weightedSeconds > 0 ? Int((weighted / Double(weightedSeconds)).rounded()) : nil
    highestHeartRate = highest
    activeEnergyKcal = energy
    elapsedSeconds = elapsed
  }
}
