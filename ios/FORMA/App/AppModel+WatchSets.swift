import FORMACore
import Foundation
import UIKit

/// Logging sets from the Apple Watch. The iPhone stays the source of truth:
/// it tells the Watch which set is next and how long the rest has left, and a
/// tap on the Watch's Complete names exactly that set, which this iPhone ticks
/// through the same engine path as the Live Activity's button. A tap that no
/// longer matches is ignored, and the Watch is sent the current state either way.
extension AppModel {
  /// The active workout, when it is the one the Watch's recording is logged
  /// alongside and this iPhone is following that recording live. Never a
  /// recording that only happens to be mirroring (one owed an end, or the
  /// Watch saving an earlier one).
  var workoutFollowedByWatch: WorkoutSession? {
    guard let active = workspace?.active, watch.isFollowingLiveRecording,
      let followed = watch.followedRecording, watchRecording.isRecording(active.id)
    else { return nil }
    if let marked = watchRecording.recording(for: active.id) {
      guard marked.relation(to: followed) == .same else { return nil }
    } else {
      // Bound before the session said which recording it is: only that session.
      guard let markedInstance, markedInstance == watch.followedInstance else { return nil }
    }
    return active
  }

  /// Whether this iPhone can save a set now. The training data is in
  /// `StoreProtection.level`, so after the iPhone's first unlock it saves while
  /// locked too. Only files an earlier build left Complete-protected (and not
  /// yet moved) stop that once the iPhone locks.
  var canSaveForWatch: Bool {
    protectedDataLocking ? storeOpensWhileLocked() : protectedDataAvailable()
  }

  /// What the Watch should show now, or nil for nothing.
  func currentWatchSetProgress(at date: Date = .now) -> WatchSetProgress? {
    workoutFollowedByWatch.map { session in
      WatchSetProgress(
        session: session, exercise: { self.exercise($0) }, now: date,
        blocked: canSaveForWatch ? nil : .iPhoneLocked, revision: workspace?.revision)
    }
  }

  /// What the Watch's sets page should say now.
  func currentWatchSetShare() -> WatchSetShare {
    if let progress = currentWatchSetProgress() { return .progress(progress) }
    // Launched while the training can't be read (the iPhone hasn't been
    // unlocked since it restarted): nothing is known about the workout, and
    // the Watch says to unlock the iPhone once.
    if workspace == nil, waitingForProtectedData, watch.isFollowingLiveRecording {
      return .unavailable(.iPhoneLocked)
    }
    return .none
  }

  /// Brings the Watch in line with the workout. Cheap when nothing changed:
  /// the coordinator sends only a new description.
  func syncWatchSetProgress(force: Bool = false) {
    watch.shareSetProgress(currentWatchSetShare(), force: force)
  }

  /// A request from the Watch's live session `instance`. Whatever happens,
  /// the Watch is then sent the current state, so a tap that was ignored
  /// (a duplicate, or a set that changed here first) is corrected there.
  func handleWatchSetRequest(_ request: WatchSetMessage, from instance: UUID) async {
    guard instance == watch.followedInstance else { return }
    // iOS wakes this app for a Watch tap and may suspend it again as soon as
    // the handler returns: hold it awake until the tick is saved and the
    // answer and the next set have been sent, or the Watch is left on the old set.
    let allowance = BackgroundAllowance(name: "forma.watch.request")
    defer { allowance.end() }
    // iOS may have launched FORMA in the background for this recording, with
    // no window to open the training: open it, or wait for the launch already
    // running, as a Lock Screen button does. Answering before it has opened
    // would tell the Watch its set changed when nothing did.
    if workspace == nil {
      await finishOpening()
      guard instance == watch.followedInstance else { return }
    }
    switch request {
    case .complete(let identity):
      let outcome = await completeSetFromWatch(identity)
      watch.answerSet(identity, outcome, to: instance)
    case .skipRestAtRevision(let sessionID, let revision):
      await skipRestFromWatch(sessionID, revision: revision)
    case .skipRest, .requestProgress, .progress, .cleared, .answer, .unavailable:
      break
    }
    syncWatchSetProgress(force: true)
  }

  /// Ticks the set the Watch named, only while it is still exactly the set
  /// this iPhone offers. A second tap, a set already ticked here, or a target
  /// edited since never ticks anything, and never writes a revision.
  private func completeSetFromWatch(_ identity: WatchSetIdentity) async -> WatchSetOutcome {
    guard let session = workoutFollowedByWatch,
      WatchSetProgress.place(of: identity, in: session) != nil
    else { return outcomeOfStale(identity) }
    guard canSaveForWatch else { return .locked }
    let catalog = catalog
    let saved = await commit(
      forActiveSession: identity.sessionID, reportingFailure: false,
      { value in
        // Checked again inside the transaction: another surface may have
        // ticked or changed the set while this waited its turn.
        guard let active = value.active,
          let place = WatchSetProgress.place(of: identity, in: active)
        else { throw WatchSetRequestStale() }
        value = try WorkoutEngine.setCompletion(
          in: value, entryIndex: place.entryIndex, setIndex: place.setIndex, done: true,
          now: Self.now, catalog: catalog)
      })
    guard saved else {
      // Changed while it waited, or the save failed: the workout says which.
      let current = workoutFollowedByWatch
      return current.flatMap { WatchSetProgress.place(of: identity, in: $0) } != nil
        ? .notSaved : outcomeOfStale(identity)
    }
    await syncRestReminder()
    // Felt on the iPhone too when its screen is in front, as the rest begins
    // (`FormaHaptic.started`: a rest began counting).
    if let active = workspace?.active, WorkoutEngine.isResting(active, now: Self.now) {
      haptic(.started)
    }
    return .logged
  }

  /// A tap that no longer names the offered set: already ticked (an earlier
  /// tap landed, or the iPhone ticked it), or changed some other way.
  private func outcomeOfStale(_ identity: WatchSetIdentity) -> WatchSetOutcome {
    guard let active = workspace?.active, active.id == identity.sessionID,
      let entry = active.exercises.first(where: { $0.id == identity.entryID }),
      entry.sets.indices.contains(identity.setIndex), entry.sets[identity.setIndex].done
    else { return .changed }
    return .alreadyLogged
  }

  /// Skip the rest the Watch saw. Even identical paused rests can belong to
  /// different workout revisions, so a queued tap cannot clear the next rest.
  private func skipRestFromWatch(_ sessionID: String, revision: Int64) async {
    guard canSaveForWatch, let session = workoutFollowedByWatch, session.id == sessionID,
      workspace.map({ Int64($0.revision) }) == revision, WorkoutEngine.isResting(session, now: Self.now)
    else { return }
    let saved = await commit(
      forActiveSession: sessionID, reportingFailure: false,
      { value in
        guard Int64(value.revision) == revision, let active = value.active,
          WorkoutEngine.isResting(active, now: Self.now)
        else {
          throw WatchSetRequestStale()
        }
        value = try WorkoutEngine.skipRest(in: value)
      })
    if saved { await syncRestReminder() }
  }

  /// The workout screen may be closed, so the rest-end reminder is brought in
  /// line here, as after a Live Activity button.
  private func syncRestReminder() async {
    await RestReminder.shared.sync(
      restEnd: workspace?.active?.restEnd, muted: workspace?.profile.muted ?? false,
      appActive: UIApplication.shared.applicationState == .active)
  }
}

/// A Watch request that no longer applies. It ends the transaction without a
/// write or an alert; the Watch is sent the current state instead.
private struct WatchSetRequestStale: Error {}
