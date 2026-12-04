import Foundation

/// A value one set logs, by the web's key (`setFields` and `SIDE_KEYS` in
/// `src/exerciseMetrics.js`).
public enum SetField: String, Sendable, CaseIterable {
  case weight, reps, left, right, durationSeconds, distanceMeters, rpe

  /// Whether a typed value may flow on to later sets. RPE is always per set
  /// (`updateSet` in `src/components/Workout.jsx` never fills it).
  public var fills: Bool { self != .rpe }

  /// Time and distance may be omitted on an open set, but the exercise's
  /// measurement type can require them before it is completed.
  func isRequiredByMetric(_ metric: String?) -> Bool {
    switch self {
    case .durationSeconds: metric == "duration" || metric == "duration_distance"
    case .distanceMeters: metric == "load_distance" || metric == "duration_distance"
    default: false
    }
  }
}

extension LoggedSet {
  /// A missing or explicitly blank field has no measurement.
  public func value(of field: SetField) -> Double? {
    guard !isBlank(field) else { return nil }
    return switch field {
    case .weight: weight
    case .reps: Double(reps)
    case .left: sides.map { Double($0.left) }
    case .right: sides.map { Double($0.right) }
    case .durationSeconds: durationSeconds
    case .distanceMeters: distanceMeters
    case .rpe: rpe
    }
  }

  /// The web's `applySetValue`: a side keeps `reps` as the total of both sides.
  /// A side on a set without sides, or nil for a required value, changes nothing.
  public func setting(_ field: SetField, to value: Double?) -> LoggedSet {
    var set = self
    switch field {
    case .weight: if let value { set.weight = value }
    case .reps: if let value { set.reps = Int(value) }
    case .left, .right:
      guard let value, var sides = set.sides else { return self }
      if field == .left { sides.left = Int(value) } else { sides.right = Int(value) }
      set.sides = sides
      set.updateSideTotal()
    case .durationSeconds: set.durationSeconds = value
    case .distanceMeters: set.distanceMeters = value
    case .rpe: set.rpe = value
    }
    return set
  }
}

extension WorkoutEngine {
  /// The web's `updateSetValue(entry, index, key, value, { fill })`. One value
  /// changes on one set. With `fill`, later unfinished sets that still show this
  /// set's previous value follow it, so a lifter types a weight once; a set
  /// already changed on purpose keeps its own value. Done sets never change,
  /// earlier sets never change, and RPE never fills.
  ///
  /// The workout screen edits text drafts, so it runs the same rule through
  /// `SetFill.changes`; this canonical form is the parity reference the web's
  /// unit cases are mirrored against.
  public static func updateSetValue(
    _ entry: SessionEntry, index: Int, field: SetField, value: Double?, fill: Bool
  ) -> SessionEntry {
    guard entry.sets.indices.contains(index) else { return entry }
    let previous = entry.sets[index].value(of: field)
    let follow = fill && field.fills
    var result = entry
    result.sets = entry.sets.enumerated().map { position, set in
      if position == index { return set.done ? set : set.setting(field, to: value) }
      guard follow, position > index, !set.done else { return set }
      return set.value(of: field) == previous ? set.setting(field, to: value) : set
    }
    return result
  }

  /// The web's "Remove set" (`changeSets` in `src/components/Workout.jsx`): the
  /// last set, while the exercise has more than one and that set is not done.
  public static func removableLastSet(_ entry: SessionEntry) -> Int? {
    guard entry.sets.count > 1, let last = entry.sets.last, !last.done else { return nil }
    return entry.sets.count - 1
  }

  /// Whether a delete asked for as "set `setIndex` of `setCount`" still names
  /// the set the person saw. Sets have a position, not an identity, and planned
  /// sets are often identical, so a second delete queued behind the first
  /// cannot tell them apart by value; the exercise's set count can. False when
  /// the count has changed (a delete or an add landed first) or the set is
  /// gone: the caller then does nothing, quietly. A missing exercise is not
  /// stale here; `removeSet` reports it.
  public static func deletionStillApplies(
    in workspace: Workspace, entryID: String, setIndex: Int, setCount: Int
  ) -> Bool {
    guard let entry = workspace.active?.exercises.first(where: { $0.id == entryID }) else {
      return true
    }
    return entry.sets.count == setCount && entry.sets.indices.contains(setIndex)
  }

  /// Whether any one set of this exercise may be deleted: it keeps at least one.
  public static func canRemoveSet(_ entry: SessionEntry) -> Bool { entry.sets.count > 1 }

  /// Deletes one set of the active workout's exercise `entryID`. An exercise is
  /// never left without a set, and the rest that is running is left alone. The
  /// screen asks before a completed set goes; this rule does not, so a confirmed
  /// delete is never refused here for being done.
  ///
  /// `expecting` is the set as the person saw it when they asked. Sets have no
  /// identity of their own, only a position, so if the set now at `setIndex` is
  /// a different one (the sets changed under a confirmation, or a second tap
  /// queued behind the first delete), nothing is deleted.
  public static func removeSet(
    in workspace: Workspace, entryID: String, setIndex: Int, expecting: LoggedSet? = nil,
    catalog: [Exercise] = []
  ) throws -> Workspace {
    guard var active = workspace.active else { throw FormaError.noActiveWorkout }
    guard let entry = active.exercises.firstIndex(where: { $0.id == entryID }) else {
      throw FormaError.invalid("This exercise has changed. Reopen it before deleting a set.")
    }
    guard active.exercises[entry].sets.indices.contains(setIndex) else {
      throw FormaError.invalid("This set changed before it could be deleted, so it was kept.")
    }
    if let expecting, active.exercises[entry].sets[setIndex] != expecting {
      throw FormaError.invalid("This set changed before it could be deleted, so it was kept.")
    }
    guard canRemoveSet(active.exercises[entry]) else {
      throw FormaError.invalid("An exercise keeps at least one set.")
    }
    active.exercises[entry].sets.remove(at: setIndex)
    var result = workspace
    result.active = active
    try result.validateActive(catalog: catalog.isEmpty ? nil : catalog)
    return result
  }
}

extension WorkoutEngine {
  /// Resume, for a control that showed a paused rest. A tap can wait behind
  /// another save; if that save skipped or resumed the rest, nothing changes.
  /// (`resumeRest` itself starts a fresh default rest when none is paused,
  /// which is right for Play after Skip but not for a Resume queued behind a
  /// Skip.)
  public static func resumePausedRest(in workspace: Workspace, now: Double) throws -> Workspace {
    guard workspace.active?.restPaused != nil, workspace.active?.restEnd == nil else {
      return workspace
    }
    return try resumeRest(in: workspace, now: now)
  }
}

/// The native logger's text fields by name, as `SetRow.fieldNames` lists them.
extension MeasurementDraft {
  public static let fieldNames = ["weight", "reps", "left", "right", "seconds", "distance"]

  public func text(for field: String) -> String? {
    switch field {
    case "weight": weight
    case "reps": reps
    case "left": left
    case "right": right
    case "seconds": seconds
    case "distance": distance
    default: nil
    }
  }

  public mutating func setText(_ text: String, for field: String) {
    switch field {
    case "weight": weight = text
    case "reps": reps = text
    case "left": left = text
    case "right": right = text
    case "seconds": seconds = text
    case "distance": distance = text
    default: break
    }
  }
}

/// The fill rule (`WorkoutEngine.updateSetValue`) applied to the text the
/// workout screen shows while a value is being typed, so the later sets follow
/// on screen keystroke by keystroke, as they do on the web.
public enum SetFill {
  /// Two field texts show the same value: the same number ("10" and "10.0"),
  /// or the same text when either is not a number (both blank, say).
  public static func sameValue(_ a: String, _ b: String, locale: Locale = .current) -> Bool {
    if let x = MeasurementNumberInput.parse(a, locale: locale),
      let y = MeasurementNumberInput.parse(b, locale: locale)
    {
      return x == y
    }
    return a.trimmingCharacters(in: .whitespaces) == b.trimmingCharacters(in: .whitespaces)
  }

  /// The rows that change when row `index` becomes `edited`: always the edited
  /// row itself (a late keystroke on a set completed meanwhile must stay
  /// pending, so the caller keeps it), and with `fill`, every later row that is
  /// not done and still shows the value the edited row showed before, field by
  /// field. Text that is neither blank nor a number (a stray character) stays
  /// in its own row. No other done row is ever changed.
  public static func changes(
    rows: [MeasurementDraft], done: [Bool], editing index: Int, to edited: MeasurementDraft,
    fill: Bool, locale: Locale = .current
  ) -> [Int: MeasurementDraft] {
    guard rows.indices.contains(index), done.count == rows.count else { return [:] }
    var result: [Int: MeasurementDraft] = [index: edited]
    guard fill else { return result }
    let before = rows[index]
    for field in MeasurementDraft.fieldNames {
      guard let old = before.text(for: field), let new = edited.text(for: field), old != new
      else { continue }
      let blank = new.trimmingCharacters(in: .whitespaces).isEmpty
      guard blank || MeasurementNumberInput.parse(new, locale: locale) != nil else { continue }
      for position in rows.indices where position > index && !done[position] {
        var row = result[position] ?? rows[position]
        guard let shown = row.text(for: field), sameValue(shown, old, locale: locale) else {
          continue
        }
        row.setText(new, for: field)
        result[position] = row
      }
    }
    return result
  }
}

/// A countdown to a deadline in the website's Unix milliseconds, shared by the
/// rest dock and the hold timer.
public enum Countdown {
  /// Whole seconds left, rounded up, as the web's `Math.ceil((end - now) / 1000)`
  /// over whole milliseconds. The web's clock reads whole milliseconds; a
  /// native one carries a fraction, and a deadline that has been through a
  /// `Date` (or a timeline's own clock) can come back a hair early. Comparing
  /// whole milliseconds keeps that hair from showing as a last "0:01" that
  /// never reaches zero.
  public static func remainingSeconds(until end: Double, now: Double) -> Double {
    let milliseconds = (end - now).rounded(.down)
    return max(0, ceil(milliseconds / 1_000))
  }

  public static func remainingSeconds(until end: Date, at date: Date) -> Int {
    Int(
      remainingSeconds(
        until: end.timeIntervalSince1970 * 1_000, now: date.timeIntervalSince1970 * 1_000))
  }

  /// How long after the deadline the last timeline entry lands. One frame-sized
  /// margin and then some, so the final redraw is clearly past the deadline
  /// whatever clock the timeline compares with.
  public static let settle: TimeInterval = 0.1

  /// The next moment the whole-second display changes after `current`: each
  /// whole second before `end` (so "0:05" turns "0:04" exactly when four seconds
  /// remain, not up to a second late), `end` itself, then one entry `settle`
  /// past it so the display lands on zero; nil after that.
  public static func nextTick(after current: Date, end: Date) -> Date? {
    if current > end { return nil }
    let left = end.timeIntervalSince(current)
    if left <= 0 { return end.addingTimeInterval(settle) }
    let next = end.addingTimeInterval(-(ceil(left) - 1))
    return next > current ? next : min(end, current.addingTimeInterval(1))
  }
}
