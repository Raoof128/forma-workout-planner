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
  static let watchEndFinishFailedNotice =
    "Your Apple Watch ended its recording, but this workout couldn’t be finished yet. Tap Finish workout to try again."
  static let watchEndedEmptyNotice =
    "Your Apple Watch ended its recording. No sets are done yet, so there is nothing to finish. Keep logging, or discard this workout."

  /// The Watch reported that a recording ended.
  func watchEnded(_ event: WatchEndEvent) {
    // iOS may have launched the app just for this note, and suspends it again
    // unless it is kept awake until the workspace has opened and the workout
    // is saved. The end is also kept in the marker (the recording only), so
    // a note lost to a suspension is still known on the next launch.
    // An end this iPhone asked for says nothing new about an open workout.
    guard !event.askedByThisIPhone else { return }
    keepBoundWatchEnd(event)
    if watchEndAllowance == nil { watchEndAllowance = BackgroundAllowance(name: "forma.watch.end") }
    pendingWatchEnds.append(event)
    Task { await processWatchEnds() }
  }

  /// A Watch end kept from an earlier run that never reached the workout:
  /// handled once the training opens, without the Watch's numbers (those are
  /// not kept). Read again after unlock, when the app's defaults can be read.
  func seedPersistedWatchEnd() {
    guard let session = watchRecording.boundSessionID,
      let ended = watchRecording.endedRecording(for: session), !ended.handled,
      !pendingWatchEnds.contains(where: { $0.recording.relation(to: ended.recording) == .same }),
      lastBoundWatchEnd?.recording.relation(to: ended.recording) != .same
    else { return }
    if watchEndAllowance == nil { watchEndAllowance = BackgroundAllowance(name: "forma.watch.end") }
    pendingWatchEnds.append(
      WatchEndEvent(
        recording: ended.recording, discarded: ended.discarded, summary: nil, instance: nil))
    Task { await processWatchEnds() }
  }

  /// Applies each waiting Watch end to the active workout it belongs to.
  func processWatchEnds() async {
    // Still opening, or locked before the first unlock: the workspace setter
    // brings this back once it is there.
    guard workspace != nil else { return }
    let events = pendingWatchEnds
    pendingWatchEnds = []
    defer {
      if pendingWatchEnds.isEmpty {
        watchEndAllowance?.end()
        watchEndAllowance = nil
      }
    }
    for event in events {
      guard let active = workspace?.active, isLoggedAlongside(event, active) else { continue }
      // The Watch can deliver the same receipt on both channels, including
      // after the iPhone has restarted and the user has logged more sets.
      if let ended = watchRecording.endedRecording(for: active.id), ended.handled,
        ended.recording.relation(to: event.recording) == .same
      {
        continue
      }
      // Protected defaults may have been unavailable when the note arrived.
      keepBoundWatchEnd(event)
      lastBoundWatchEnd = event
      if event.discarded {
        watchRecording.forget()
        watchEndNotice = Self.watchDiscardedNotice
        continue
      }
      guard WorkoutEngine.completedSets(active) > 0 else {
        // Kept bound to the recording, which the Watch already saved: a later
        // Discard here is told so, and nothing is asked of the Watch. Handled:
        // sets logged after this never finish the workout by themselves.
        watchEndNotice = Self.watchEndedEmptyNotice
        watchRecording.markEndedHandled()
        continue
      }
      watchEndedRequest = WatchEndedRequest(sessionID: active.id, event: event)
      // With the workout screen open, it saves what is typed first; closed,
      // there is nothing typed to lose.
      if !workoutPresented { await finishAfterWatchEnd() }
    }
  }

  private func keepBoundWatchEnd(_ event: WatchEndEvent) {
    let originalInstance = event.instance.map { $0 == markedInstance } ?? false
    watchRecording.noteEnded(
      event.recording, discarded: event.discarded, fromOriginalInstance: originalInstance)
  }

  /// Finishes the workout the Watch ended the recording of. The request stays
  /// until the workout is finished, so a save that failed is tried again.
  func finishAfterWatchEnd(
    expecting basis: WorkoutDraftBasis? = nil, requestID: UUID? = nil,
    editorReady: () -> Bool = { true }
  ) async {
    guard let request = watchEndedRequest, requestID == nil || request.id == requestID else {
      return
    }
    guard let active = workspace?.active, request.sessionID == active.id,
      isLoggedAlongside(request.event, active)
    else {
      watchEndedRequest = nil
      return
    }
    await finish(
      afterWatchEnd: request.event, expecting: basis, watchRequestID: request.id,
      editorReady: editorReady)
  }

  /// Whether `active` is the workout logged alongside the recording the event
  /// is about: bound to that recording, or, when it was bound before the
  /// Watch named it, to the mirrored session that said so.
  func isLoggedAlongside(_ event: WatchEndEvent, _ active: WorkoutSession) -> Bool {
    guard watchRecording.isRecording(active.id) else { return false }
    if let marked = watchRecording.recording(for: active.id) {
      return marked.relation(to: event.recording) == .same
    }
    if let instance = event.instance, let markedInstance { return instance == markedInstance }
    return false
  }

  /// A saved end of the recording `active` was logged alongside, already seen.
  func boundSavedWatchEnd(for active: WorkoutSession) -> WatchEndEvent? {
    if let event = lastBoundWatchEnd, !event.discarded, isLoggedAlongside(event, active) {
      return event
    }
    // After a relaunch the event is gone but the marker still knows: the
    // Watch ended and saved it, with numbers that were not kept.
    if let ended = watchRecording.endedRecording(for: active.id), !ended.discarded,
      watchRecording.recording(for: active.id)?.relation(to: ended.recording) == .same
    {
      return WatchEndEvent(recording: ended.recording, discarded: false, summary: nil, instance: nil)
    }
    return nil
  }
}

/// The Watch ended the recording of the open workout, and the workout screen
/// is to finish it. Identified, so the screen acts once per end.
struct WatchEndedRequest: Equatable, Identifiable {
  let id = UUID()
  /// The workout it is for, so it can never finish another.
  let sessionID: String
  let event: WatchEndEvent
}
