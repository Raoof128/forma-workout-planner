import FORMACore
import Foundation

/// The Watch ended its recording; what that means for the FORMA workout the
/// iPhone logged alongside it.
///
/// The person ended the Watch recording (saved): the workout is over. With at
/// least one completed set it is finished here, the same Finish as a tap, with
/// the Watch's final numbers, and the Watch is not asked anything (it already
/// saved to Health). With none there is nothing to finish, so the workout is
/// left open with a note and the person decides: finishing needs a set, and
/// discarding is their call, never made for them.
///
/// The person discarded the Watch recording: only the Watch's numbers go
/// (`removeDiscardedWatchSummary`). The FORMA workout and its sets stay open
/// with a note, never finished on the Watch's say-so: the Watch itself says
/// "your iPhone sets stay".
///
/// The event can arrive while the training is still opening (a relaunch to
/// deliver the Watch's queued note), so it waits for the workspace.
extension AppModel {
  static let watchDiscardedNotice =
    "You discarded the recording on your Apple Watch. This workout is still open here with your sets. Finish or discard it when you’re done."
  static let watchEndedEmptyNotice =
    "Your Apple Watch ended its recording. No sets are done yet, so there is nothing to finish. Keep logging, or discard this workout."

  /// The Watch reported that a recording ended.
  func watchEnded(_ event: WatchEndEvent) {
    pendingWatchEnds.append(event)
    Task { await processWatchEnds() }
  }

  /// Applies each waiting Watch end to the active workout it belongs to.
  func processWatchEnds() async {
    // Still opening, or locked before the first unlock: the workspace setter
    // brings this back once it is there.
    guard workspace != nil else { return }
    let events = pendingWatchEnds
    pendingWatchEnds = []
    for event in events {
      guard let active = workspace?.active, isLoggedAlongside(event, active) else { continue }
      lastBoundWatchEnd = event
      if event.discarded {
        watchRecording.forget()
        watchEndNotice = Self.watchDiscardedNotice
        continue
      }
      guard WorkoutEngine.completedSets(active) > 0 else {
        watchRecording.forget()
        watchEndNotice = Self.watchEndedEmptyNotice
        continue
      }
      watchEndedRequest = WatchEndedRequest(event: event)
      // With the workout screen open, it saves what is typed first; closed,
      // there is nothing typed to lose.
      if !workoutPresented { await finishAfterWatchEnd() }
    }
  }

  /// Finishes the workout the Watch ended the recording of.
  func finishAfterWatchEnd() async {
    guard let request = watchEndedRequest else { return }
    watchEndedRequest = nil
    await finish(afterWatchEnd: request.event)
  }

  /// Whether `active` is the workout logged alongside the recording the event
  /// is about: bound to that recording, or, when it was bound before the
  /// Watch named it, to the mirrored session that said so.
  private func isLoggedAlongside(_ event: WatchEndEvent, _ active: WorkoutSession) -> Bool {
    guard watchRecording.isRecording(active.id) else { return false }
    if let marked = watchRecording.recording(for: active.id) {
      return marked.relation(to: event.recording) == .same
    }
    if let instance = event.instance, let markedInstance { return instance == markedInstance }
    return false
  }

  /// A saved end of the recording `active` was logged alongside, already seen.
  func boundSavedWatchEnd(for active: WorkoutSession) -> WatchEndEvent? {
    guard let event = lastBoundWatchEnd, !event.discarded, isLoggedAlongside(event, active)
    else { return nil }
    return event
  }
}

/// The Watch ended the recording of the open workout, and the workout screen
/// is to finish it. Identified, so the screen acts once per end.
struct WatchEndedRequest: Equatable, Identifiable {
  let id = UUID()
  let event: WatchEndEvent
}
