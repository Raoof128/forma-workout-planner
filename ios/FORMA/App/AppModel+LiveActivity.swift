import FORMACore
import FORMASurfaces
import Foundation
import UIKit

/// The workout Live Activity (see `WorkoutLiveActivityController`) and the buttons on it.
extension AppModel {
  /// What the Lock Screen should show for the saved workspace right now, or nil for nothing.
  private var liveActivityTarget: WorkoutLiveActivityController.Target? {
    guard liveActivityEnabled, let workspace, let session = workspace.active else { return nil }
    return .init(
      sessionID: session.id, ownerEpoch: widgets.epoch,
      state: WorkoutLiveActivityMapping.state(
        for: session, revision: workspace.revision, exerciseName: { exercise($0)?.name },
        exerciseMetric: { exercise($0)?.metric }, now: .now)
    )
  }

  /// A workspace that has not opened yet is not "no workout": on a cold launch the scene becomes
  /// active while `load()` is still running, and ending the activity then would only restart it.
  /// A workspace that closes, fails to open, or is waiting for an account download must end it.
  func syncLiveActivity(force: Bool = false, workspaceClosed: Bool = false) {
    if workspace == nil, accountGate == nil, loadFailure == nil, !workspaceClosed { return }
    liveActivity.sync(liveActivityTarget, force: force)
  }

  /// Widget revocation rotates the shared owner epoch. Keep an independent allowed Live
  /// Activity current so its buttons carry the new epoch rather than becoming stale.
  func setWidgetSharing(_ value: Bool) {
    widgets.setSharing(value, workspace: workspace)
    syncLiveActivity(force: true)
  }

  /// A press on the Lock Screen or Dynamic Island. The system runs the intent in this process,
  /// possibly in a launch that never showed a window, so the saved workspace may still be opening.
  /// A press for a workout that is no longer the active one does nothing.
  func perform(_ action: LiveActivityAction) async {
    let (id, epoch, revision) = action.context
    guard !epoch.isEmpty, revision >= 0 else { return }
    await finishOpening()
    guard liveActivityEnabled, epoch == widgets.epoch, workspace?.active?.id == id,
      workspace?.revision == revision
    else { return }

    let saved = await commit(forOwnerEpoch: epoch) { value in
      // Sets have no stable row ID, and a replacement rest can have the same paused time.
      // The rendered revision binds the action to exactly one saved workout state.
      guard liveActivityEnabled, value.revision == revision,
        let active = value.active, active.id == id
      else { return }

      let now = Self.now
      let resting = WorkoutEngine.isResting(active, now: now)
      switch action {
      case .completeSet:
        let (entryIndex, setIndex) = WorkoutLiveActivityMapping.position(in: active)
        guard !resting, let setIndex else { return }
        let entry = active.exercises[entryIndex]
        guard !entry.sets[setIndex].hasBlankRequiredMeasurements(
          metric: exercise(entry.exerciseId)?.metric)
        else { return }
        value = try WorkoutEngine.setCompletion(
          in: value, entryIndex: entryIndex, setIndex: setIndex, done: true,
          now: now, catalog: catalog)
      case .skipRest:
        guard resting else { return }
        value = try WorkoutEngine.skipRest(in: value)
      }
    }
    guard saved else { return }
    // The workout screen may not be open, so the rest-end notification is brought in line here.
    await RestReminder.shared.sync(
      restEnd: workspace?.active?.restEnd, muted: workspace?.profile.muted ?? false,
      appActive: UIApplication.shared.applicationState == .active)
  }

  /// Waits (briefly) for the workspace when a button press or a Watch request
  /// launched the app, including a launch already running. Once launch has
  /// run, a missing workspace is the account gate's (a member copy still
  /// downloading): waiting here must not run launch again.
  func finishOpening() async {
    if workspace == nil, !launched { await load() }
    var waited = 0
    while workspace == nil, loading, waited < 100 {
      try? await Task.sleep(for: .milliseconds(100))
      waited += 1
    }
  }
}
