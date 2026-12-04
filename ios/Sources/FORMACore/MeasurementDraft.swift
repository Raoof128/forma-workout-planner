import Foundation

/// Uncommitted text lives separately from canonical numeric set values. Parsing
/// never implies durability; the UI must still await its workspace transaction.
public struct MeasurementDraft: Equatable, Sendable {
  public var weight: String
  public var reps: String
  public var seconds: String
  public var distance: String
  public var left: String
  public var right: String
  private let locale: Locale
  private let metric: String?

  /// The web logger's limit for one side (`sideFields` in `src/exerciseMetrics.js`); the two
  /// sides together stay within the 100-rep set bound.
  public static let sideRepetitionLimit = 50

  public init(_ set: LoggedSet, locale: Locale = .current, metric: String? = nil) {
    self.locale = locale
    self.metric = metric
    func text(_ field: SetField, defaultValue: Double) -> String {
      if let value = set.value(of: field) {
        return MeasurementNumberInput.display(value, locale: locale)
      }
      guard !set.isBlank(field), !field.isRequiredByMetric(metric) else { return "" }
      return MeasurementNumberInput.display(defaultValue, locale: locale)
    }
    weight = text(.weight, defaultValue: 0)
    reps = text(.reps, defaultValue: 1)
    seconds = text(.durationSeconds, defaultValue: 60)
    distance = text(.distanceMeters, defaultValue: 100)
    left = text(.left, defaultValue: 10)
    right = text(.right, defaultValue: 10)
  }

  /// The first field whose text won't save, in the order `value(from:)` reads them
  /// ("weight", "reps", "left", "right", "seconds" or "distance"), so the screen can mark it
  /// and put the keyboard there. Nil when the draft saves.
  public func invalidField(
    for original: LoggedSet, locale: Locale? = nil, retainingSavedBlanks: Bool = false
  ) -> String? {
    var draft = self
    if let locale { draft = draft.reading(locale) }
    return draft.firstProblem(original, retainingSavedBlanks: retainingSavedBlanks)?.field
  }

  /// A workspace edit may retain a measurement that was already blank or absent.
  /// Erasing a previously saved number still requires a valid replacement.
  public func value(from original: LoggedSet, retainingSavedBlanks: Bool = false) throws -> LoggedSet {
    if let problem = firstProblem(original, retainingSavedBlanks: retainingSavedBlanks) {
      throw FormaError.invalid(problem.message)
    }
    var set = original
    // Every provided number below parsed and is in range; an allowed blank stays as saved.
    if let kilograms = parse(weight) { set.weight = kilograms }
    if var sides = original.sides {
      // The visible side inputs own the canonical total. A hidden reps draft
      // must never block their save or rewrite an existing unequal split.
      if let l = parse(left) { sides.left = Int(l) }
      if let r = parse(right) { sides.right = Int(r) }
      if sides != original.sides {
        set.sides = sides
        set.updateSideTotal()
      }
    } else if let repetitions = parse(reps) {
      set.reps = Int(repetitions)
    }
    if includes(.durationSeconds, in: original), let time = parse(seconds) {
      set.durationSeconds = time
    }
    if includes(.distanceMeters, in: original), let metres = parse(distance) {
      set.distanceMeters = metres
    }
    return set
  }

  // MARK: One set of rules for saving and for naming the field

  private func reading(_ locale: Locale) -> MeasurementDraft {
    var copy = MeasurementDraft(LoggedSet(weight: 0, reps: 1), locale: locale, metric: metric)
    copy.weight = weight
    copy.reps = reps
    copy.seconds = seconds
    copy.distance = distance
    copy.left = left
    copy.right = right
    return copy
  }

  private func parse(_ input: String) -> Double? {
    MeasurementNumberInput.parse(input, locale: locale)
  }

  private func includes(_ field: SetField, in original: LoggedSet) -> Bool {
    field.isRequiredByMetric(metric) || original.isBlank(field) || original.value(of: field) != nil
  }

  private static func unreadable(_ label: String) -> String {
    "Enter a valid \(label). Use your decimal separator, a point or a comma, without thousands separators."
  }

  private func firstProblem(
    _ original: LoggedSet, retainingSavedBlanks: Bool
  ) -> (field: String, message: String)? {
    func keepsBlank(_ text: String, field: SetField) -> Bool {
      retainingSavedBlanks && (original.isBlank(field) || field.isRequiredByMetric(metric))
        && original.value(of: field) == nil
        && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    if !keepsBlank(weight, field: .weight) {
      guard let kilograms = parse(weight) else { return ("weight", Self.unreadable("weight")) }
      guard (0...1_000).contains(kilograms) else {
        return ("weight", "Weight must be from 0 to 1,000 kg.")
      }
    }
    if let saved = original.sides {
      let l = parse(left)
      let r = parse(right)
      if l == nil && !keepsBlank(left, field: .left) {
        return ("left", Self.unreadable("left-side repetitions"))
      }
      if r == nil && !keepsBlank(right, field: .right) {
        return ("right", Self.unreadable("right-side repetitions"))
      }
      // A side above the web's limit is kept only as it was saved (the shared schema accepts
      // it), so an older set still saves a weight change without retyping its reps.
      func side(_ value: Double, saved: Int) -> Bool {
        value.rounded() == value && value >= 1
          && (value <= Double(Self.sideRepetitionLimit) || value == Double(saved))
      }
      let message =
        "Each side needs whole repetitions from 1 to \(Self.sideRepetitionLimit), with no more than 100 in total."
      if let l, !side(l, saved: saved.left) { return ("left", message) }
      if let r, !side(r, saved: saved.right) || (l ?? 0) + r > 100 {
        return ("right", message)
      }
    } else if !keepsBlank(reps, field: .reps) {
      guard let repetitions = parse(reps) else {
        return ("reps", Self.unreadable("repetition count"))
      }
      guard repetitions.rounded() == repetitions, (1...100).contains(repetitions) else {
        return ("reps", "Reps must be a whole number from 1 to 100.")
      }
    }
    if includes(.durationSeconds, in: original), !keepsBlank(seconds, field: .durationSeconds) {
      guard let time = parse(seconds) else { return ("seconds", Self.unreadable("time in seconds")) }
      guard (0...86_400).contains(time) else {
        return ("seconds", "Time must be from 0 to 86,400 seconds.")
      }
    }
    if includes(.distanceMeters, in: original), !keepsBlank(distance, field: .distanceMeters) {
      guard let metres = parse(distance) else {
        return ("distance", Self.unreadable("distance in metres"))
      }
      guard (0...1_000_000).contains(metres) else {
        return ("distance", "Distance must be from 0 to 1,000,000 metres.")
      }
    }
    return nil
  }
}
