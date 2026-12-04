import Foundation

/// A measurement summary keeps the saved units visible in history and last-time hints.
public enum MeasurementText {
  public static func summary(
    _ set: LoggedSet, exercise: Exercise?, locale: Locale = .current
  ) -> String {
    if set.hasBlankRequiredMeasurements(metric: exercise?.metric) {
      return "Measurements needed"
    }
    let weight = set.weight.formatted(
      .number.precision(.fractionLength(0...2)).locale(locale))
    switch exercise?.metric ?? "load_reps" {
    case "duration":
      let seconds = (set.durationSeconds ?? 0).formatted(.number.locale(locale))
      return "\(seconds) sec" + (set.weight > 0 ? " · \(weight) kg" : "")
    case "duration_distance":
      let seconds = (set.durationSeconds ?? 0).formatted(.number.locale(locale))
      let metres = (set.distanceMeters ?? 0).formatted(.number.locale(locale))
      return "\(seconds) sec · \(metres) m" + (set.weight > 0 ? " · \(weight) kg" : "")
    case "load_distance":
      let metres = (set.distanceMeters ?? 0).formatted(.number.locale(locale))
      return "\(weight) kg · \(metres) m"
    default:
      let reps = set.sides.map { "\($0.left) L / \($0.right) R" } ?? "\(set.reps) reps"
      let showWeight = exercise?.loadType != "none" || set.weight > 0
      return (showWeight ? "\(weight) kg × " : "") + reps
        + (exercise?.id == "plank" ? " (10 sec / rep)" : "")
    }
  }

  /// The same set for VoiceOver, in words: "30 seconds, 400 metres", never "sec" or "m"
  /// (which can be read as minutes). English like the rest of the app's copy.
  public static func spokenSummary(
    _ set: LoggedSet, exercise: Exercise?, locale: Locale = .current
  ) -> String {
    if set.hasBlankRequiredMeasurements(metric: exercise?.metric) {
      return "Measurements needed"
    }
    func number(_ value: Double) -> String {
      value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))
    }
    func amount(_ value: Double, _ one: String, _ many: String) -> String {
      "\(number(value)) \(value == 1 ? one : many)"
    }
    let kilograms = amount(set.weight, "kilogram", "kilograms")
    let seconds = amount(set.durationSeconds ?? 0, "second", "seconds")
    let metres = amount(set.distanceMeters ?? 0, "metre", "metres")
    var parts: [String]
    switch exercise?.metric ?? "load_reps" {
    case "duration":
      parts = [seconds] + (set.weight > 0 ? [kilograms] : [])
    case "duration_distance":
      parts = [seconds, metres] + (set.weight > 0 ? [kilograms] : [])
    case "load_distance":
      parts = [kilograms, metres]
    default:
      let showWeight = exercise?.loadType != "none" || set.weight > 0
      let reps =
        set.sides.map { ["\($0.left) left", "\($0.right) right"] }
        ?? [amount(Double(set.reps), "rep", "reps")]
      parts = (showWeight ? [kilograms] : []) + reps
      if exercise?.id == "plank" { parts.append("10 seconds per rep") }
    }
    return parts.joined(separator: ", ")
  }
}
