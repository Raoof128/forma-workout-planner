import Foundation

/// How the iPhone describes its active workout to the Watch, and finds the
/// set a Watch tap names. Not compiled into the Watch app.
extension WatchSetProgress {
  /// The set on offer is the one the workout screen and the Live Activity
  /// open on (`WorkoutEngine.resumeIndex`): the first unticked set of the
  /// first exercise that has one.
  public init(
    session: WorkoutSession, exercise: (String) -> Exercise?, now: Date,
    blocked: Blocked? = nil, locale: Locale = .current, revision: Int? = nil
  ) {
    let index = WorkoutEngine.resumeIndex(session)
    let entry = session.exercises.indices.contains(index) ? session.exercises[index] : nil
    let details = entry.flatMap { exercise($0.exerciseId) }
    var pending: WatchPendingSet?
    var reason = blocked
    if let entry, let setIndex = entry.sets.firstIndex(where: { !$0.done }) {
      let set = entry.sets[setIndex]
      if reason == nil, set.hasBlankRequiredMeasurements(metric: details?.metric) {
        reason = .incompleteMeasurements
      }
      pending = WatchPendingSet(
        identity: WatchSetIdentity(session: session, entryIndex: index, setIndex: setIndex),
        number: setIndex + 1, count: entry.sets.count,
        target: Self.clipped(
          MeasurementText.summary(set, exercise: details, locale: locale), fallback: "Next set"),
        spokenTarget: Self.clipped(
          MeasurementText.spokenSummary(set, exercise: details, locale: locale),
          fallback: "Next set"))
    }
    self.init(
      sessionID: session.id, sentAt: now,
      exercise: Self.clipped(details?.name ?? "", fallback: "Exercise"), set: pending,
      rest: Self.rest(of: session, now: now, revision: revision.map(Int64.init)), blocked: reason)
  }

  /// The engine's rule (`WorkoutEngine.isResting`) and the Live Activity's
  /// span: a deadline decides when there is one, and the span grows to the
  /// time left when "+15 s" took it past the programmed rest.
  static func rest(of session: WorkoutSession, now: Date, revision: Int64?) -> WatchRest? {
    let length = WorkoutEngine.restLength(session)
    if let end = session.restEnd {
      let endsAt = Date(timeIntervalSince1970: end / 1_000)
      guard endsAt > now else { return nil }
      let left = Int(endsAt.timeIntervalSince(now).rounded(.up))
      return WatchRest(
        endsAt: endsAt, pausedSeconds: nil,
        totalSeconds: min(WatchSetLimits.restSeconds, max(1, length, left)), skipRevision: revision)
    }
    guard let paused = session.restPaused, paused > 0 else { return nil }
    let seconds = min(WatchSetLimits.restSeconds, max(1, Int(paused.rounded(.up))))
    return WatchRest(
      endsAt: nil, pausedSeconds: seconds,
      totalSeconds: min(WatchSetLimits.restSeconds, max(seconds, length)), skipRevision: revision)
  }

  /// Where `identity` is in `session`, only while it is still exactly the set
  /// this iPhone would offer the Watch now: same workout, same exercise and
  /// position, unticked and unchanged. Nil for a duplicate, stale or unknown
  /// tap, which is then ignored.
  public static func place(of identity: WatchSetIdentity, in session: WorkoutSession) -> (
    entryIndex: Int, setIndex: Int
  )? {
    guard session.id == identity.sessionID else { return nil }
    let index = WorkoutEngine.resumeIndex(session)
    guard session.exercises.indices.contains(index),
      session.exercises[index].id == identity.entryID,
      session.exercises[index].sets.firstIndex(where: { !$0.done }) == identity.setIndex,
      WatchSetIdentity(session: session, entryIndex: index, setIndex: identity.setIndex)
        == identity
    else { return nil }
    return (index, identity.setIndex)
  }

  /// At most 40 characters and 96 UTF-8 bytes, as the Live Activity's names.
  static func clipped(_ text: String, fallback: String) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return fallback }
    var result = ""
    var bytes = 0
    for character in trimmed.prefix(40) {
      bytes += String(character).utf8.count
      if bytes > 96 { break }
      result.append(character)
    }
    return result
  }
}

extension WatchSetIdentity {
  /// The identity of set `setIndex` of exercise `entryIndex` as it is now.
  /// The token changes when the set is ticked or edited, or the exercise
  /// gains or loses a set, so an identity sent before any of those no longer
  /// matches.
  public init(session: WorkoutSession, entryIndex: Int, setIndex: Int) {
    let entry = session.exercises[entryIndex]
    let set = entry.sets[setIndex]
    func number(_ field: SetField, text: @autoclosure () -> String) -> String {
      set.isBlank(field) ? "" : text()
    }
    let parts: [String] = [
      "v1", session.id, entry.id, entry.exerciseId, String(entryIndex), String(setIndex),
      String(entry.sets.count), String(set.done),
      number(.weight, text: String(set.weight)), number(.reps, text: String(set.reps)),
      set.sides.map { "\(number(.left, text: String($0.left)))/\(number(.right, text: String($0.right)))" }
        ?? "-",
      number(.durationSeconds, text: set.durationSeconds.map { String($0) } ?? "-"),
      number(.distanceMeters, text: set.distanceMeters.map { String($0) } ?? "-"),
    ]
    self.init(
      sessionID: session.id, entryID: entry.id, setIndex: setIndex, token: Self.token(parts))
  }
}
