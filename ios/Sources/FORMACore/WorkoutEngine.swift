import Foundation

public enum WorkoutEngine {
  public static func validate(_ workspace: Workspace, catalog: [Exercise]) throws {
    try workspace.validate(catalog: catalog)
  }

  /// All times at the domain boundary use the website's Unix milliseconds.
  public static func start(
    routine: Routine, now: Double, restSeconds: Int = 90, catalog: [Exercise] = []
  ) throws -> WorkoutSession {
    try checkTimestamp(now)
    try check((10...600).contains(restSeconds), "Rest must be between 10 and 600 seconds.")
    try Workspace(routines: [routine]).validateStructure(catalog: catalog.isEmpty ? nil : catalog)
    let metrics = catalog.isEmpty ? [:] : ExerciseMetricIndex.cached(for: catalog).metrics
    let entries = try routine.exercises.map { prescription in
      let loadReps =
        metrics[prescription.exerciseId].map { $0 == "load_reps" }
        ?? (prescription.durationSeconds == nil && prescription.distanceMeters == nil)
      let logsSides = prescription.perSide && loadReps
      // Matches the web's perSideTargetError: a rep range above 50 per side
      // cannot fit the logger's two side fields, even when the minimum does.
      if logsSides {
        try check(
          max(prescription.reps, prescription.repsMax ?? 0) <= 50,
          "Per-side starting targets must total no more than 100 reps.")
      }
      let sides = logsSides ? SetSides(left: prescription.reps, right: prescription.reps) : nil
      let set = LoggedSet(
        weight: prescription.weight, reps: sides.map { $0.left + $0.right } ?? prescription.reps,
        sides: sides, durationSeconds: prescription.durationSeconds,
        distanceMeters: prescription.distanceMeters)
      return SessionEntry(
        exerciseId: prescription.exerciseId, entryId: prescription.entryId,
        repsMax: prescription.repsMax, rpe: prescription.rpe, restSeconds: prescription.restSeconds,
        perSide: prescription.perSide, note: prescription.note, groupId: prescription.groupId,
        targetReps: prescription.reps, sets: Array(repeating: set, count: prescription.sets))
    }
    return WorkoutSession(
      name: routine.name, routineId: routine.id, startedAt: now, restSeconds: restSeconds,
      exercises: entries)
  }

  /// Whether completing a set starts the programmed rest. Ticking a set for
  /// the first time always does. A set that was reopened to correct a value
  /// starts one only when none is running, so fixing a typo never resets the
  /// countdown the person is part-way through.
  public enum RestTrigger: Sendable, Equatable {
    case always, onlyIfIdle
  }

  public static func toggleSet(
    in workspace: Workspace, entryIndex: Int, setIndex: Int, now: Double, catalog: [Exercise] = [],
    rest: RestTrigger = .always
  ) throws -> Workspace {
    guard let active = workspace.active else { throw FormaError.noActiveWorkout }
    guard active.exercises.indices.contains(entryIndex),
      active.exercises[entryIndex].sets.indices.contains(setIndex)
    else { throw FormaError.invalidIndex }
    return try setCompletion(
      in: workspace, entryIndex: entryIndex, setIndex: setIndex,
      done: !active.exercises[entryIndex].sets[setIndex].done, now: now, catalog: catalog,
      rest: rest)
  }

  /// Puts a set in the state the person asked for, not the opposite of whatever it is now. A
  /// set already in that state (completed a moment earlier from the Lock Screen, say) is left
  /// alone, so a second surface can never undo the first. The web protects the same race
  /// differently: it refuses a check whose set changed since it was drawn ("This set changed in
  /// another tab", `check` in `Workout.jsx`). Natively the Lock Screen is the usual other
  /// surface, so the set simply stays in the state the person wanted.
  public static func setCompletion(
    in workspace: Workspace, entryIndex: Int, setIndex: Int, done: Bool, now: Double,
    catalog: [Exercise] = [], rest: RestTrigger = .always
  ) throws -> Workspace {
    try checkTimestamp(now)
    guard var active = workspace.active else { throw FormaError.noActiveWorkout }
    guard active.exercises.indices.contains(entryIndex),
      active.exercises[entryIndex].sets.indices.contains(setIndex)
    else { throw FormaError.invalidIndex }
    guard active.exercises[entryIndex].sets[setIndex].done != done else { return workspace }
    active.exercises[entryIndex].sets[setIndex].done = done
    let entry = active.exercises[entryIndex]
    if done
      && (entry.groupId == nil
        || active.exercises.dropFirst(entryIndex + 1).first?.groupId != entry.groupId)
      && (rest == .always || !isResting(active, now: now))
    {
      // The web's `restAfter`: the exercise's own rest, else the session's. The session's rest
      // stays the session default; it is never overwritten by one exercise's custom rest.
      let duration = entry.restSeconds ?? active.restSeconds
      active.restEnd = now + Double(duration) * 1_000
      active.restPaused = nil
    }
    var result = workspace
    result.active = active
    try result.validateActive(catalog: catalog.isEmpty ? nil : catalog)
    return result
  }

  /// `watch` is what the Apple Watch recorded for this workout, if it did.
  public static func finish(
    _ workspace: Workspace, now: Double, catalog: [Exercise] = [],
    watch: WorkoutWatchSummary? = nil
  ) throws -> Workspace {
    try checkTimestamp(now)
    guard var active = workspace.active else { throw FormaError.noActiveWorkout }
    guard active.exercises.contains(where: { $0.sets.contains(where: \.done) }) else {
      throw FormaError.noCompletedSets
    }
    active.date = CompletionDateFormatter.shared.string(
      from: Date(timeIntervalSince1970: now / 1_000))
    active.duration = floor(max(0, now - active.startedAt) / 1_000)
    active.restEnd = nil
    active.restPaused = nil
    active.watch = watch
    var result = workspace
    result.active = nil
    result.history.append(active)
    try result.validateFinished(active, catalog: catalog.isEmpty ? nil : catalog)
    return result
  }

  /// Replaces the Watch summary of a finished workout, for the Watch's final
  /// reading arriving after Finish. A workout no longer in history (deleted, or
  /// replaced by a sync) is left alone, and nothing is ever added to `active`.
  public static func attachWatchSummary(
    _ summary: WorkoutWatchSummary, toFinished sessionID: String, in workspace: Workspace
  ) throws -> Workspace {
    guard summary.isValid else {
      throw FormaError.invalid("The Apple Watch summary for this workout is invalid.")
    }
    guard let index = workspace.history.firstIndex(where: { $0.id == sessionID }) else {
      return workspace
    }
    var result = workspace
    result.history[index].watch = summary
    return result
  }

  /// Removes the Apple Watch summary from a finished workout: its recording
  /// was discarded on the Watch, so none of its numbers may stay (OPUS-23
  /// O23-02). A workout that is gone, or has no summary, is left as it is.
  public static func removeWatchSummary(fromFinished sessionID: String, in workspace: Workspace)
    -> Workspace
  {
    guard let index = workspace.history.firstIndex(where: { $0.id == sessionID }),
      workspace.history[index].watch != nil
    else { return workspace }
    var result = workspace
    result.history[index].watch = nil
    return result
  }

  public static func completedSets(_ session: WorkoutSession) -> Int {
    session.exercises.reduce(0) { $0 + $1.sets.filter(\.done).count }
  }

  public static func totalSets(_ session: WorkoutSession) -> Int {
    session.exercises.reduce(0) { $0 + $1.sets.count }
  }

  /// Sets still unticked. Finishing keeps them in the saved session but they
  /// count towards no total.
  public static func unfinishedSets(_ session: WorkoutSession) -> Int {
    totalSets(session) - completedSets(session)
  }

  /// "2 of 4 sets" for one exercise.
  public static func setProgress(_ entry: SessionEntry) -> (done: Int, total: Int) {
    (entry.sets.filter(\.done).count, entry.sets.count)
  }

  /// The exercise to open on when the workout screen appears: the first one
  /// with an unfinished set, or the last one when every set is done (the
  /// person is about to finish).
  public static func resumeIndex(_ session: WorkoutSession) -> Int {
    session.exercises.firstIndex { $0.sets.contains { !$0.done } }
      ?? max(0, session.exercises.count - 1)
  }

  /// A rest is running when its deadline is ahead or it is paused with time
  /// left. An expired or skipped rest is not.
  public static func isResting(_ session: WorkoutSession, now: Double) -> Bool {
    if let end = session.restEnd { return end > now }
    return (session.restPaused ?? 0) > 0
  }

  public static func volume(_ session: WorkoutSession, catalog: [Exercise]) -> Double {
    // Sessions without a finished set (and an empty catalogue) never need the index.
    guard !catalog.isEmpty else { return 0 }
    let measurements = ExerciseMetricIndex.cached(for: catalog).metrics
    return session.exercises.reduce(0) { total, entry in
      guard measurements[entry.exerciseId] == "load_reps" else { return total }
      return total + entry.sets.filter(\.done).reduce(0) { $0 + $1.weight * Double($1.reps) }
    }
  }

  public static func estimatedOneRM(weight: Double, reps: Int) -> Double? {
    guard weight.isFinite, (0...1_000).contains(weight), (1...12).contains(reps) else { return nil }
    return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
  }

  public static func estimatedOneRM(_ set: LoggedSet, exercise: Exercise) -> Double? {
    guard set.done, exercise.metric == "load_reps" else { return nil }
    return estimatedOneRM(
      weight: set.weight, reps: set.sides.map { max($0.left, $0.right) } ?? set.reps)
  }

  /// The programmed length of the rest that is running or paused, for a progress ring's full
  /// span: the rest of the exercise whose completed set started it (a superset's last member),
  /// else the session's default rest (which Play after Skip uses). Nothing in the saved session
  /// records which set started the rest, so it is read from the latest completed work, the
  /// same exercise the workout screen and the Live Activity show. A rest extended past this
  /// stays full until it is back within it.
  public static func restLength(_ session: WorkoutSession) -> Int {
    let entries = session.exercises
    guard !entries.isEmpty else { return session.restSeconds }
    var index = min(resumeIndex(session), entries.count - 1)
    // An exercise not yet started hands back to the nearest earlier one with a ticked set.
    while index > 0 && !entries[index].sets.contains(where: \.done) { index -= 1 }
    // Nothing ticked yet: only Play after Skip starts a rest, with the session's default.
    guard entries[index].sets.contains(where: \.done) else { return session.restSeconds }
    if let group = entries[index].groupId {
      while index + 1 < entries.count && entries[index + 1].groupId == group { index += 1 }
    }
    return entries[index].restSeconds ?? session.restSeconds
  }

  /// Whole seconds of rest left, compared in whole milliseconds as the web does
  /// (`Countdown.remainingSeconds`), so a deadline reached on a native clock
  /// reads zero rather than a sub-millisecond "1".
  public static func remainingRest(_ session: WorkoutSession, now: Double) -> Double {
    if let end = session.restEnd { return Countdown.remainingSeconds(until: end, now: now) }
    return session.restPaused ?? 0
  }

  public static func pauseRest(in workspace: Workspace, now: Double) throws -> Workspace {
    try updateRest(workspace, now: now) { active in
      guard active.restEnd != nil else { return }
      active.restPaused = min(600, remainingRest(active, now: now))
      active.restEnd = nil
    }
  }

  public static func resumeRest(in workspace: Workspace, now: Double) throws -> Workspace {
    try updateRest(workspace, now: now) { active in
      guard active.restEnd == nil else { return }
      let remaining = active.restPaused.flatMap { $0 > 0 ? $0 : nil } ?? Double(active.restSeconds)
      active.restEnd = now + remaining * 1_000
      active.restPaused = nil
    }
  }

  public static func adjustRest(in workspace: Workspace, by delta: Double, now: Double) throws
    -> Workspace
  {
    guard delta.isFinite else { throw FormaError.invalid("Rest adjustment must be a number.") }
    return try updateRest(workspace, now: now) { active in
      let seconds = min(600, max(0, remainingRest(active, now: now) + delta))
      if active.restEnd != nil {
        active.restEnd = seconds > 0 ? now + seconds * 1_000 : nil
        active.restPaused = nil
      } else {
        active.restPaused = seconds > 0 ? seconds : nil
      }
    }
  }

  public static func skipRest(in workspace: Workspace) throws -> Workspace {
    guard var active = workspace.active else { throw FormaError.noActiveWorkout }
    active.restEnd = nil
    active.restPaused = nil
    var result = workspace
    result.active = active
    try result.validateActive(catalog: nil)
    return result
  }

  private static func updateRest(
    _ workspace: Workspace, now: Double, mutation: (inout WorkoutSession) -> Void
  ) throws -> Workspace {
    try checkTimestamp(now)
    guard var active = workspace.active else { throw FormaError.noActiveWorkout }
    mutation(&active)
    var result = workspace
    result.active = active
    try result.validateActive(catalog: nil)
    return result
  }
}

extension Workspace {
  public static let maximumBytes = 20 * 1_024 * 1_024

  public func validate(catalog: [Exercise]) throws {
    try validateStructure(catalog: catalog)
  }

  // Nil is used only for pure structural operations without a catalog. Every
  // persistence boundary passes the complete current catalog, including aliases.
  func validateStructure(catalog: [Exercise]?) throws {
    try validateStructure(index: catalog.map(ExerciseMetricIndex.cached(for:)))
  }

  /// `index` nil means "no catalogue"; an empty index rejects every identifier,
  /// exactly as an empty catalogue array does.
  func validateStructure(index: ExerciseMetricIndex?) throws {
    guard version == 2 else { throw FormaError.unsupportedVersion(version) }
    try check(
      revision >= 0 && revision <= 9_007_199_254_740_991, "The workspace revision is invalid.")
    try check(
      routines.count <= 200 && history.count <= 10_000,
      "This workspace exceeds the supported record limit.")
    try check(
      Set(routines.map(\.id)).count == routines.count
        && Set(history.map(\.id)).count == history.count,
      "Training records must have unique identifiers.")
    try checkName(profile.name, maximum: 50)
    try check((1...7).contains(profile.goal), "Choose a weekly goal from 1 to 7 workouts.")
    try check((10...600).contains(profile.restSeconds), "Rest must be between 10 and 600 seconds.")
    try check(
      schedule.count <= 7 && Set(schedule).count == schedule.count
        && schedule.allSatisfy { (0...6).contains($0) }, "Choose each training weekday only once.")
    let byID = index?.metrics
    for routine in routines {
      try checkID(routine.id)
      try checkName(routine.name, maximum: 60)
      try check(
        routine.description.utf16.count <= 500 && (1...1_000).contains(routine.minutes)
          && (0...2).contains(routine.image) && (1...50).contains(routine.level.utf16.count),
        "This routine has invalid details.")
      if let archived = routine.archivedAt { try checkTimestamp(archived) }
      try checkEntries(routine.exercises.map { ($0.id, $0.groupId) })
      for entry in routine.exercises {
        try checkID(entry.exerciseId)
        if let id = entry.entryId { try checkID(id) }
        if let byID {
          try check(
            byID[entry.exerciseId] != nil,
            "This exercise identifier is not supported by this app version.")
        }
        try check(
          (1...12).contains(entry.sets) && (1...100).contains(entry.reps),
          "Routine targets require 1–12 sets and 1–100 reps.")
        if let maximum = entry.repsMax {
          try check(
            (entry.reps...100).contains(maximum),
            "The maximum rep target must be at least the minimum.")
        }
        try checkProgramming(
          rpe: entry.rpe, rest: entry.restSeconds, note: entry.note, group: entry.groupId)
        // Optional prescription measurements must be positive even when the
        // movement's main metric does not require that particular field.
        if let duration = entry.durationSeconds {
          try check(duration > 0, "A routine duration target must be greater than zero.")
        }
        if let distance = entry.distanceMeters {
          try check(distance > 0, "A routine distance target must be greater than zero.")
        }
        try checkSet(
          LoggedSet(
            weight: entry.weight, reps: entry.reps, durationSeconds: entry.durationSeconds,
            distanceMeters: entry.distanceMeters, done: true),
          metric: byID?[entry.exerciseId])
      }
    }
    var totalSets = 0
    // History is visited in place; `history + [active]` would copy up to 10,000 sessions.
    func visit(_ session: WorkoutSession) throws {
      totalSets += session.exercises.reduce(0) { $0 + $1.sets.count }
      try check(totalSets <= 150_000, "This workspace exceeds the supported total-set limit.")
      try checkSession(session, metrics: byID)
    }
    for session in history { try visit(session) }
    if let active { try visit(active) }
    for session in history { try checkFinishedFields(session) }
    if let active { try checkActiveFields(active) }
  }

  /// What one engine operation on the active workout can change, checked on each tap: the
  /// active session itself. Everything else is unchanged by it, and `WorkspaceStore.save` still
  /// runs the full `validateStructure` before any write, so nothing invalid is ever stored.
  func validateActive(catalog: [Exercise]?) throws {
    guard let active else { return }
    try checkSession(active, metrics: catalog.map { ExerciseMetricIndex.cached(for: $0).metrics })
    try checkActiveFields(active)
  }

  /// Finishing moves the active session into history: that session, now with its completion
  /// fields, and its place among the others. The store's full validation follows on save.
  func validateFinished(_ session: WorkoutSession, catalog: [Exercise]?) throws {
    try check(history.count <= 10_000, "This workspace exceeds the supported record limit.")
    try check(
      history.lazy.filter { $0.id == session.id }.count == 1,
      "Training records must have unique identifiers.")
    try checkSession(session, metrics: catalog.map { ExerciseMetricIndex.cached(for: $0).metrics })
    try checkFinishedFields(session)
  }

  private func checkActiveFields(_ active: WorkoutSession) throws {
    try check(
      active.date == nil && active.duration == nil && active.watch == nil,
      "An active workout cannot carry completed-history date, duration or Watch fields.")
    try check(
      !history.contains { $0.id == active.id },
      "The active workout is already present in history.")
  }
}

private func checkSession(_ session: WorkoutSession, metrics byID: [String: String]?) throws {
  try checkID(session.id)
  try checkName(session.name, maximum: 60)
  if let id = session.routineId { try checkID(id) }
  try checkTimestamp(session.startedAt)
  try check(
    session.notes.utf16.count <= 10_000 && (10...600).contains(session.restSeconds),
    "This session has invalid notes or rest settings.")
  if let deadline = session.restEnd { try checkTimestamp(deadline) }
  if let paused = session.restPaused {
    try check(
      paused.isFinite && (0...600).contains(paused),
      "Paused rest must be between 0 and 600 seconds.")
  }
  try checkEntries(session.exercises.map { ($0.id, $0.groupId) })
  for entry in session.exercises {
    try checkID(entry.exerciseId)
    if let id = entry.entryId { try checkID(id) }
    if let byID {
      try check(
        byID[entry.exerciseId] != nil,
        "This exercise identifier is not supported by this app version.")
    }
    try check((1...100).contains(entry.sets.count), "An exercise must contain 1–100 sets.")
    if let target = entry.targetReps {
      try check((1...100).contains(target), "The rep target must be between 1 and 100.")
    }
    if let maximum = entry.repsMax {
      try check(
        (1...100).contains(maximum), "The maximum rep target must be between 1 and 100.")
    }
    try checkProgramming(
      rpe: entry.rpe, rest: entry.restSeconds, note: entry.note, group: entry.groupId)
    for set in entry.sets { try checkSet(set, metric: byID?[entry.exerciseId]) }
  }
}

private func checkFinishedFields(_ session: WorkoutSession) throws {
  try check(
    session.exercises.contains { $0.sets.contains(where: \.done) },
    "A finished workout needs at least one completed set.")
  guard let date = session.date, let duration = session.duration else {
    throw FormaError.invalid("A finished workout needs its completion date and duration.")
  }
  try check(validCompletionDate(date), "The workout completion date is invalid.")
  try check(
    duration.isFinite && (0...9_007_199_254_740_991).contains(duration),
    "The workout duration is invalid.")
  if let watch = session.watch {
    try check(watch.isValid, "The Apple Watch summary for this workout is invalid.")
  }
}

/// Matches the shared web schema's UTC datetime contract. Foundation's ISO
/// parser accepts offsets and normalizes invalid dates such as 24:00 or 29
/// February in a non-leap year, so successful parsing alone is insufficient.
private func validCompletionDate(_ value: String) -> Bool {
  var value = value
  return value.withUTF8 { validCompletionDate(bytes: $0) }
}

private func validCompletionDate(bytes: UnsafeBufferPointer<UInt8>) -> Bool {
  guard bytes.count >= 20, bytes[4] == 45, bytes[7] == 45, bytes[10] == 84,
    bytes[13] == 58, bytes[16] == 58, bytes.last == 90
  else { return false }
  let positions = [0, 1, 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18]
  guard positions.allSatisfy({ (48...57).contains(bytes[$0]) }) else { return false }
  if bytes.count > 20 {
    guard bytes.count >= 22, bytes[19] == 46,
      bytes[20..<(bytes.count - 1)].allSatisfy({ (48...57).contains($0) })
    else { return false }
  }
  func number(_ range: Range<Int>) -> Int {
    range.reduce(0) { $0 * 10 + Int(bytes[$1] - 48) }
  }
  let year = number(0..<4)
  let month = number(5..<7)
  let day = number(8..<10)
  guard (1...12).contains(month), number(11..<13) <= 23,
    number(14..<16) <= 59, number(17..<19) <= 59
  else { return false }
  let leap = year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
  let monthDays = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
  return (1...monthDays[month - 1]).contains(day)
}

private func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
  guard condition() else { throw FormaError.invalid(message) }
}

private func checkName(_ value: String, maximum: Int) throws {
  let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
  try check(
    (1...maximum).contains(trimmed.utf16.count), "Use a name between 1 and \(maximum) characters.")
}

private func checkID(_ value: String) throws {
  try check((1...200).contains(value.utf16.count), "A training record has an invalid identifier.")
}

private func checkTimestamp(_ value: Double) throws {
  try check(
    value.isFinite && (0...8_640_000_000_000_000).contains(value),
    "A training timestamp is invalid.")
}

private func checkProgramming(rpe: Double?, rest: Int?, note: String?, group: String?) throws {
  if let rpe {
    try check(
      rpe.isFinite && (1...10).contains(rpe) && (rpe * 2).rounded() == rpe * 2,
      "RPE must be between 1 and 10 in half steps.")
  }
  if let rest { try check((10...600).contains(rest), "Rest must be between 10 and 600 seconds.") }
  if let note {
    try check(note.utf16.count <= 140, "An exercise cue can contain up to 140 characters.")
  }
  if let group { try checkID(group) }
}

private func checkEntries(_ entries: [(String, String?)]) throws {
  try check((1...100).contains(entries.count), "A routine or workout needs 1–100 exercises.")
  var identities = Set<String>(minimumCapacity: entries.count)
  var unique = true
  for entry in entries where !identities.insert(entry.0).inserted {
    unique = false
    break
  }
  try check(unique, "Each exercise row must have a unique identity.")
  // Most rows carry no superset group, so the table is built only when one does.
  var groups: [String: (first: Int, last: Int, count: Int)] = [:]
  for (index, entry) in entries.enumerated() {
    if let group = entry.1 {
      if let seen = groups[group] {
        groups[group] = (seen.first, index, seen.count + 1)
      } else {
        groups[group] = (index, index, 1)
      }
    }
  }
  for group in groups.values {
    try check(
      group.count >= 2 && group.last - group.first + 1 == group.count,
      "Supersets need at least two consecutive exercises.")
  }
}

private func checkSet(_ set: LoggedSet, metric: String?) throws {
  if set.done {
    try check(
      !set.hasBlankRequiredMeasurements(metric: metric),
      "Enter the missing measurements before completing this set.")
  }
  try check(
    (set.isBlank(.weight) || (set.weight.isFinite && (0...1_000).contains(set.weight)))
      && (set.isBlank(.reps) || (1...100).contains(set.reps)),
    "Enter valid kilograms and reps before saving.")
  if let sides = set.sides {
    try check(
      (sides.leftIsBlank || (1...100).contains(sides.left))
        && (sides.rightIsBlank || (1...100).contains(sides.right)),
      "Each side must contain 1–100 repetitions.")
    try check(
      sides.leftIsBlank || sides.rightIsBlank || set.isBlank(.reps)
        || set.reps == sides.left + sides.right,
      "The rep total must match the left and right sides.")
  }
  if let duration = set.durationSeconds {
    try check(
      duration.isFinite && (0...86_400).contains(duration),
      "Duration must be between 0 and 86,400 seconds.")
  }
  if let distance = set.distanceMeters {
    try check(
      distance.isFinite && (0...1_000_000).contains(distance),
      "Distance must be between 0 and 1,000,000 metres.")
  }
  if let rpe = set.rpe { try checkProgramming(rpe: rpe, rest: nil, note: nil, group: nil) }
  guard set.done else { return }
  if metric == "duration" || metric == "duration_distance" {
    try check(
      (set.durationSeconds ?? 0) >= 1, "Enter at least one second before completing this set.")
  }
  if metric == "duration_distance" || metric == "load_distance" {
    try check(
      (set.distanceMeters ?? 0) >= 1, "Enter at least one metre before completing this set.")
  }
}

/// Exercise identifier to metric, first catalogue row winning on a duplicate
/// identifier. This is the only catalogue data validation, volume and starting a
/// workout need, so it avoids copying 1,711 full `Exercise` values per call.
struct ExerciseMetricIndex: Sendable {
  let metrics: [String: String]

  init(_ catalog: [Exercise]) {
    var metrics = [String: String](minimumCapacity: catalog.count)
    for index in catalog.indices {
      let id = catalog[index].id
      if metrics[id] == nil { metrics[id] = catalog[index].metric }
    }
    self.metrics = metrics
  }

  /// Engine calls take the catalogue as an array on every tap. An array is a
  /// copy-on-write value: while this cache holds a reference, the same storage
  /// address and count can only be the same, unmodified content, so reusing the
  /// index is exact rather than a heuristic.
  static func cached(for catalog: [Exercise]) -> ExerciseMetricIndex {
    guard !catalog.isEmpty else { return ExerciseMetricIndex(catalog) }
    return cache.index(for: catalog)
  }

  private static let cache = Cache()

  private final class Cache: @unchecked Sendable {
    private let lock = NSLock()
    private var catalog: [Exercise] = []
    private var cached = ExerciseMetricIndex([])

    func index(for candidate: [Exercise]) -> ExerciseMetricIndex {
      lock.lock()
      defer { lock.unlock() }
      if catalog.count == candidate.count,
        catalog.withUnsafeBufferPointer({ held in
          candidate.withUnsafeBufferPointer { $0.baseAddress == held.baseAddress }
        })
      {
        return cached
      }
      let built = ExerciseMetricIndex(candidate)
      catalog = candidate
      cached = built
      return built
    }
  }
}

/// `ISO8601DateFormatter` is expensive to create and not `Sendable` on every
/// supported OS, so one instance is shared behind a lock.
private final class CompletionDateFormatter: @unchecked Sendable {
  static let shared = CompletionDateFormatter()
  private let lock = NSLock()
  private let formatter: ISO8601DateFormatter

  private init() {
    formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
  }

  func string(from date: Date) -> String {
    lock.lock()
    defer { lock.unlock() }
    return formatter.string(from: date)
  }
}
