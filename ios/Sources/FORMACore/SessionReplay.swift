import Foundation

/// A read-only view of one saved workout. No workout or routine is copied into
/// persistent state, so a sync or deletion immediately changes what can be replayed.
public struct SessionReplay: Sendable {
  public struct Comparison: Sendable {
    public let date: Date
    public let name: String
    public let entry: SessionEntry
  }

  public let session: WorkoutSession
  /// Keyed by the selected session's row ID, not the exercise ID. One workout
  /// can contain the same exercise in two different places.
  public let previous: [String: Comparison]

  /// Supply the app's newest-first history and its canonical completion date.
  /// Scan earlier workouts once for all movements, stopping as soon as each
  /// has evidence. A tied timestamp does not establish an earlier workout.
  public init?(
    sessionID: String, history: [WorkoutSession], completionDate: (WorkoutSession) -> Date
  ) {
    guard let index = history.firstIndex(where: { $0.id == sessionID }) else { return nil }
    let selected = history[index]
    let date = completionDate(selected)
    var unresolved = Dictionary(grouping: selected.exercises, by: \.exerciseId)
    var previous: [String: Comparison] = [:]
    for candidate in history.dropFirst(index + 1) {
      if unresolved.isEmpty { break }
      guard candidate.id != sessionID else { continue }
      let relevant = candidate.exercises.filter { unresolved[$0.exerciseId] != nil }
      guard !relevant.isEmpty else { continue }
      let earlier = completionDate(candidate)
      guard earlier < date else { continue }
      let sameRoutine = selected.routineId != nil && candidate.routineId == selected.routineId
      for (exerciseID, entries) in Dictionary(grouping: relevant, by: \.exerciseId) {
        guard let current = unresolved[exerciseID] else { continue }
        for entry in entries {
          guard let completed = entry.sets.first(where: \.done) else { continue }
          let match: SessionEntry?
          if sameRoutine, let rowID = entry.entryId, current.contains(where: { $0.entryId != nil })
          {
            // Two cuts can each retain just one of a routine's duplicate rows.
            // Respect the original row identity even in that single-row case.
            match = current.first { $0.entryId == rowID }
          } else if current.count == 1 && entries.count == 1 {
            match = current.first
          } else {
            continue
          }
          // Older imports can carry side fields that disagree with the row
          // flag. Never juxtapose a bilateral total with reps for one side.
          let usesSides = completed.sides != nil
          guard let match, previous[match.id] == nil, match.perSide == entry.perSide,
            entry.sets.allSatisfy({ !$0.done || ($0.sides != nil) == usesSides }),
            match.sets.allSatisfy({ !$0.done || ($0.sides != nil) == usesSides })
          else { continue }
          previous[match.id] = Comparison(date: earlier, name: candidate.name, entry: entry)
        }
        // Keep all repeated rows until every one is matched, so a remaining
        // row can never appear unambiguous just because its sibling resolved.
        if current.allSatisfy({ previous[$0.id] != nil }) { unresolved[exerciseID] = nil }
      }
    }
    session = selected
    self.previous = previous
  }

  /// Only the programmed rep range is stored separately from editable set
  /// measurements. Timed and distance entries can also contain placeholder reps.
  public struct RepTarget: Equatable, Sendable {
    public let range: ClosedRange<Int>
    public let perSide: Bool
    public let inRange: Int
    public let completed: Int

    public init?(_ entry: SessionEntry, exercise: Exercise?) {
      guard let exercise, exercise.id == entry.exerciseId, exercise.metric == "load_reps",
        let lower = entry.targetReps, (1...100).contains(lower)
      else { return nil }
      let upper = entry.repsMax ?? lower
      guard (lower...100).contains(upper) else { return nil }
      let range = lower...upper
      var completed = 0
      var inRange = 0
      for set in entry.sets where set.done {
        guard !set.hasBlankRequiredMeasurements(metric: exercise.metric),
          (set.sides != nil) == entry.perSide
        else { return nil }
        completed += 1
        if let sides = set.sides {
          if range.contains(sides.left) && range.contains(sides.right) { inRange += 1 }
        } else if range.contains(set.reps) {
          inRange += 1
        }
      }
      self.range = range
      perSide = entry.perSide
      self.inRange = inRange
      self.completed = completed
    }
  }
}
