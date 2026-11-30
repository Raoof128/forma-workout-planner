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

  /// The web logger's limit for one side (`sideFields` in `src/exerciseMetrics.js`); the two
  /// sides together stay within the 100-rep set bound.
  public static let sideRepetitionLimit = 50

  public init(_ set: LoggedSet, locale: Locale = .current) {
    self.locale = locale
    weight = MeasurementNumberInput.display(set.weight, locale: locale)
    reps = MeasurementNumberInput.display(Double(set.reps), locale: locale)
    seconds = MeasurementNumberInput.display(set.durationSeconds ?? 60, locale: locale)
    distance = MeasurementNumberInput.display(set.distanceMeters ?? 100, locale: locale)
    left = MeasurementNumberInput.display(Double(set.sides?.left ?? 10), locale: locale)
    right = MeasurementNumberInput.display(Double(set.sides?.right ?? 10), locale: locale)
  }

  /// The first field whose text won't save, in the order `value(from:)` reads them
  /// ("weight", "reps", "left", "right", "seconds" or "distance"), so the screen can mark it
  /// and put the keyboard there. Nil when the draft saves.
  public func invalidField(for original: LoggedSet, locale: Locale? = nil) -> String? {
    var draft = self
    if let locale { draft = draft.reading(locale) }
    return draft.firstProblem(original)?.field
  }

  public func value(from original: LoggedSet) throws -> LoggedSet {
    if let problem = firstProblem(original) { throw FormaError.invalid(problem.message) }
    var set = original
    // Every number below parsed and is in range: `firstProblem` found nothing.
    set.weight = parse(weight) ?? set.weight
    if original.sides != nil {
      // The visible side inputs own the canonical total. A hidden reps draft
      // must never block their save or rewrite an existing unequal split.
      let l = Int(parse(left) ?? 0)
      let r = Int(parse(right) ?? 0)
      set.sides = SetSides(left: l, right: r)
      set.reps = l + r
    } else {
      set.reps = Int(parse(reps) ?? Double(set.reps))
    }
    if original.durationSeconds != nil { set.durationSeconds = parse(seconds) }
    if original.distanceMeters != nil { set.distanceMeters = parse(distance) }
    return set
  }

  // MARK: One set of rules for saving and for naming the field

  private func reading(_ locale: Locale) -> MeasurementDraft {
    var copy = MeasurementDraft(LoggedSet(weight: 0, reps: 1), locale: locale)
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

  private static func unreadable(_ label: String) -> String {
    "Enter a valid \(label). Use your decimal separator, a point or a comma, without thousands separators."
  }

  private func firstProblem(_ original: LoggedSet) -> (field: String, message: String)? {
    guard let kilograms = parse(weight) else { return ("weight", Self.unreadable("weight")) }
    guard (0...1_000).contains(kilograms) else {
      return ("weight", "Weight must be from 0 to 1,000 kg.")
    }
    if let saved = original.sides {
      guard let l = parse(left) else { return ("left", Self.unreadable("left-side repetitions")) }
      guard let r = parse(right) else {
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
      guard side(l, saved: saved.left) else { return ("left", message) }
      guard side(r, saved: saved.right), l + r <= 100 else { return ("right", message) }
    } else {
      guard let repetitions = parse(reps) else {
        return ("reps", Self.unreadable("repetition count"))
      }
      guard repetitions.rounded() == repetitions, (1...100).contains(repetitions) else {
        return ("reps", "Reps must be a whole number from 1 to 100.")
      }
    }
    if original.durationSeconds != nil {
      guard let time = parse(seconds) else { return ("seconds", Self.unreadable("time in seconds")) }
      guard (0...86_400).contains(time) else {
        return ("seconds", "Time must be from 0 to 86,400 seconds.")
      }
    }
    if original.distanceMeters != nil {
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
