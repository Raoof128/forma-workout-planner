import FORMACore
import FORMASurfaces
import Foundation

/// Reads the saved session into the plain values the Live Activity shows. The exercise on show is
/// the one the workout screen opens on (`WorkoutEngine.resumeIndex`), so the Lock Screen and the
/// app never disagree about where the person is.
enum WorkoutLiveActivityMapping {
  static func state(
    for session: WorkoutSession, revision: Int, exerciseName: (String) -> String?,
    exerciseMetric: (String) -> String? = { _ in nil }, now: Date
  ) -> WorkoutActivityState {
    let (index, setIndex) = position(in: session)
    let entry = session.exercises.indices.contains(index) ? session.exercises[index] : nil
    let needsMeasurements: Bool
    if let entry, let setIndex {
      needsMeasurements = entry.sets[setIndex].hasBlankRequiredMeasurements(
        metric: exerciseMetric(entry.exerciseId))
    } else {
      needsMeasurements = false
    }
    return WorkoutActivityState(
      .init(
        sessionID: session.id, title: session.name,
        exercise: entry.flatMap { exerciseName($0.exerciseId) }, exerciseIndex: index,
        exerciseCount: session.exercises.count, nextSetIndex: setIndex,
        exerciseSetCount: entry?.sets.count ?? 0, doneSets: WorkoutEngine.completedSets(session),
        totalSets: WorkoutEngine.totalSets(session),
        startedAt: Date(timeIntervalSince1970: session.startedAt / 1_000),
        restEnd: session.restEnd.map { Date(timeIntervalSince1970: $0 / 1_000) },
        restPausedSeconds: session.restPaused,
        // The programmed rest of the exercise that started it, not the session default.
        restSeconds: WorkoutEngine.restLength(session), needsMeasurements: needsMeasurements),
      now: now, actionRevision: revision)
  }

  /// The rendered ordinal and the Complete action use the same position in the saved revision.
  static func position(in session: WorkoutSession) -> (entryIndex: Int, setIndex: Int?) {
    let index = WorkoutEngine.resumeIndex(session)
    guard session.exercises.indices.contains(index) else { return (index, nil) }
    return (index, session.exercises[index].sets.firstIndex { !$0.done })
  }
}
