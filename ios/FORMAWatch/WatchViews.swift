import Accessibility
import SwiftUI
import WatchKit

/// The Watch app's colours, in one place. Lime and ink match `BrandPalette`
/// (FORMASurfaces), which the Watch target cannot link; change them together.
enum WatchTheme {
  static let lime = Color(red: 0xDF / 255, green: 0xF7 / 255, blue: 0x80 / 255)
  static let ink = Color(red: 0x20 / 255, green: 0x25 / 255, blue: 0x22 / 255)
  static let warning = Color.orange
  static let error = Color(red: 1, green: 0.56, blue: 0.52)
}

struct WatchRootView: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @Environment(\.scenePhase) private var scenePhase
  @WatchMotionAllowed private var animates

  /// Lit and in front: the Watch asks the iPhone where its workout stands only
  /// then, so a wrist-down or dimmed workout sends nothing extra.
  private var screenIsOn: Bool { scenePhase == .active && !luminanceReduced }

  var body: some View {
    Group {
      switch manager.phase {
      case .idle, .ready, .preparing, .starting, .recovering, .recoveredStopped, .failed:
        StartView().transition(.opacity)
      case .running, .paused, .ending:
        SessionView().transition(.opacity)
      case .summary(let metrics, let saved):
        SummaryView(metrics: metrics, saved: saved).transition(.opacity)
      }
    }
    .onChange(of: screenIsOn, initial: true) { _, isOn in manager.screenChanged(isOn: isOn) }
    .alert(
      "Couldn't discard recording",
      isPresented: Bindable(manager).discardIntentSaveFailed
    ) {
      Button("OK", role: .cancel) {}
    } message: {
      Text("Your recording is still on this Watch. Try discarding it again.")
    }
    .animation(animates ? Animation.easeOut(duration: 0.16) : nil, value: screen)
    // Feedback follows state HealthKit has confirmed (the workout is running,
    // the save finished or failed), never the tap that asked for it. A set
    // logged from here is cued when the iPhone confirms it (`SessionView`).
    .sensoryFeedback(trigger: manager.phase) { old, new in
      switch (old, new) {
      case (.starting, .running), (.paused, .running): return .start
      case (.running, .paused): return .stop
      case (.ending, .summary(_, saved: true)): return .success
      case (_, .failed): return .error
      default: return nil
      }
    }
    // The same confirmed changes, spoken: the haptics alone don't reach a
    // VoiceOver user, and the paused label is hidden from VoiceOver.
    .onChange(of: manager.phase) { old, new in
      guard let line = Self.announcement(from: old, to: new) else { return }
      AccessibilityNotification.Announcement(line).post()
    }
    // The iPhone stopped following mid-workout: a wrist-down cue, since
    // nothing else on the Watch changes.
    .sensoryFeedback(.warning, trigger: manager.mirrored) { old, new in
      old && !new && (manager.phase == .running || manager.phase == .paused)
    }
  }

  private static func announcement(
    from old: WorkoutManager.Phase, to new: WorkoutManager.Phase
  ) -> String? {
    switch (old, new) {
    case (.starting, .running): "Recording started"
    case (.running, .paused): "Recording paused"
    case (.paused, .running): "Recording resumed"
    case (_, .summary(_, saved: true)): "Saved to Health"
    case (_, .summary(_, saved: false)): "Recording discarded"
    case (_, .failed(let message)): message
    default: nil
    }
  }

  /// Which screen is showing, so live changes inside a screen do not animate.
  private enum Screen { case start, session, summary }

  private var screen: Screen {
    switch manager.phase {
    case .idle, .ready, .preparing, .starting, .recovering, .recoveredStopped, .failed: .start
    case .running, .paused, .ending: .session
    case .summary: .summary
    }
  }
}

// MARK: - Start

private struct StartView: View {
  @Environment(WorkoutManager.self) private var manager
  @State private var confirmingDiscard = false

  var body: some View {
    // The countdown runs while the prepared session warms its sensors, and
    // stays until the manager moves on, so no other screen flashes between.
    if manager.phase == .preparing {
      StartCountdown {
        Task { await manager.beginPrepared() }
      }
    } else {
      content
    }
  }

  private var content: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        Text(heading).font(.footnote.weight(.semibold)).foregroundStyle(WatchTheme.lime)
          .accessibilityAddTraits(.isHeader)
        // Errors come first so they are never below the fold.
        if case .failed(let message) = manager.phase {
          Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote).foregroundStyle(WatchTheme.error)
            .fixedSize(horizontal: false, vertical: true)
        }
        if manager.phase == .recovering {
          WatchLoadingMark(title: "Restoring your workout…")
        } else if manager.phase == .starting {
          WatchLoadingMark(title: "Starting…")
        } else if manager.recoveryFailed {
          recoveryActions
        } else if manager.hasRecordingToResolve {
          if manager.savingRecording {
            WatchLoadingMark(title: "Finishing…")
          } else {
            retainedRecordingActions
          }
        } else {
          Text(manager.routineName ?? "Strength workout")
            .font(.title3.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            .privacySensitive()
          startActions
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      // The system's horizontal margins, so text and buttons clear the
      // display's rounded corners (owner report on the Ultra 3, 1 December 2026).
      .scenePadding(.horizontal)
    }
    .confirmationDialog("Discard this recording?", isPresented: $confirmingDiscard) {
      Button("Discard recording", role: .destructive) { manager.discardRetainedRecording() }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "This workout won’t be saved. Health samples already recorded may remain. Your iPhone sets are unchanged."
      )
    }
  }

  private var heading: String {
    if manager.phase == .recovering { return "Restoring" }
    if manager.recoveryFailed { return "Couldn’t restore" }
    if manager.phase == .recoveredStopped { return "Recording restored" }
    if manager.hasRecordingToResolve { return "Recording stopped" }
    return manager.routineName == nil ? "FORMA" : "From iPhone"
  }

  @ViewBuilder private var recoveryActions: some View {
    Button {
      Task { await manager.recover() }
    } label: {
      Label("Try again", systemImage: "arrow.clockwise")
    }
    .buttonStyle(WatchButtonStyle(.primary))
    .dimmedInAlwaysOn()
    Button("Dismiss") { manager.dismissRecoveryFailure() }
      .buttonStyle(WatchButtonStyle(.quiet))
      .dimmedInAlwaysOn()
  }

  @ViewBuilder private var retainedRecordingActions: some View {
    Text(
      manager.failedDiscard
        ? "Your recording is kept until you discard it. Your iPhone sets are separate."
        : "Your recording is kept until you save or discard it. Your iPhone sets are separate."
    )
    .font(.footnote)
    if manager.failedDiscard {
      // The person chose Discard: offer that again, never a save (review R5-02).
      Button(role: .destructive) {
        confirmingDiscard = true
      } label: {
        Label("Discard recording", systemImage: "trash")
      }
      .buttonStyle(WatchButtonStyle(.quiet))
      .dimmedInAlwaysOn()
    } else {
      Button {
        manager.saveRetainedRecording()
      } label: {
        if manager.phase == .recoveredStopped {
          Label("Save to Health", systemImage: "checkmark")
        } else {
          Label("Try saving again", systemImage: "arrow.clockwise")
        }
      }
      .buttonStyle(WatchButtonStyle(.primary))
      .dimmedInAlwaysOn()
      Button(role: .destructive) {
        confirmingDiscard = true
      } label: {
        Label("Discard recording", systemImage: "trash")
      }
      .buttonStyle(WatchButtonStyle(.quiet))
      .dimmedInAlwaysOn()
    }
  }

  @ViewBuilder private var startActions: some View {
    // Always On keeps the control in place, shown as unavailable; a tap
    // still wakes the app and starts, as watchOS intends.
    if manager.healthAccessDenied {
      // Retrying after Health access was off goes straight back to HealthKit.
      Button {
        Task { await manager.requestStart() }
      } label: {
        Label("Try again", systemImage: "arrow.clockwise")
      }
      .buttonStyle(WatchButtonStyle(.primary))
      .dimmedInAlwaysOn()
    } else {
      StartDisc(label: "Start \(manager.routineName ?? "strength workout")") {
        Task { await manager.requestStart() }
      }
      .accessibilityHint("Starts a workout recording in Apple Health.")
      .dimmedInAlwaysOn()
    }
    Text(
      manager.routineName == nil
        ? "For set targets and rest timers, start a routine on iPhone."
        : "Tap Start to begin on both devices."
    )
    .font(.footnote)
    Text("Apple Health records heart rate and energy with your permission.")
      .font(.footnote).foregroundStyle(.secondary)
  }
}

// MARK: - Session

/// Like Apple's Workout app: the controls (Pause, End, Discard) on the left
/// page, the live numbers in the middle, and Now Playing on the right, so a
/// brush of the wrist during a set can't end the workout. When the iPhone
/// says where its FORMA workout stands, a sets page (the set to complete and
/// the rest) sits between the controls and the numbers and is the one the
/// Watch opens and wakes on. Always On keeps the same layout and only slows
/// the updates.
private struct SessionView: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @State private var page: Page?

  private enum Page { case controls, sets, metrics, nowPlaying }

  /// The page to wake on: the sets while the iPhone's workout has a set or a
  /// rest to show, else the numbers.
  private var home: Page {
    if manager.setsUnavailable != nil { return .sets }
    guard let progress = manager.setProgress else { return .metrics }
    return progress.set != nil || progress.rest != nil ? .sets : .metrics
  }

  private var showsSets: Bool { manager.setProgress != nil || manager.setsUnavailable != nil }

  var body: some View {
    Group {
      if manager.phase == .ending {
        SavingView()
      } else {
        TabView(selection: Binding(get: { page ?? home }, set: { page = $0 })) {
          ControlsPage().sessionBackground().tag(Page.controls)
          if showsSets {
            SetsPage().sessionBackground().tag(Page.sets)
          }
          MetricsPage().sessionBackground().tag(Page.metrics)
          NowPlayingView().tag(Page.nowPlaying)
        }
        .tabViewStyle(.page)
      }
    }
    // Wake on the sets or the numbers, not on whichever page was open when
    // the wrist dropped.
    .onChange(of: luminanceReduced) { _, reduced in
      if reduced { page = home }
    }
    // The sets page appears (the iPhone said where its workout stands) or goes:
    // open on it, unless the person has moved to the controls or Now Playing.
    .onChange(of: showsSets) { _, _ in
      if page == nil || page == .metrics || page == .sets { page = home }
    }
    // The iPhone confirmed a set ticked from here.
    .sensoryFeedback(.success, trigger: manager.confirmedSets)
  }
}

/// End shows its work: the save can take seconds, and the screen must not
/// look frozen while it runs.
private struct SavingView: View {
  @Environment(WorkoutManager.self) private var manager

  var body: some View {
    WatchLoadingMark(
      title: manager.savingToHealth ? "Saving to Health…" : "Discarding…",
      detail: "Keep this screen open.")
  }
}

private struct MetricsPage: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @Environment(\.dynamicTypeSize) private var typeSize

  // Each live value lives in its own small view so a heart-rate or energy update
  // re-renders one row, and the once-a-second clock re-renders one Text.
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 6) {
        if manager.phase == .paused { PausedLabel() }
        // At accessibility sizes the clock gets the full width, so the
        // setting that enlarges text never shrinks the main number.
        if typeSize.isAccessibilitySize {
          ElapsedTimeView()
          StopButton()
        } else {
          HStack(alignment: .center, spacing: 6) {
            ElapsedTimeView()
            Spacer(minLength: 0)
            StopButton()
          }
        }
        if luminanceReduced {
          // Dimmed wrist: the same rows, sampled with the minute tick rather
          // than redrawn on every HealthKit sample.
          TimelineView(.everyMinute) { context in
            SampledReadings(date: context.date)
          }
        } else {
          HeartRateRow()
          EnergyRow()
        }
        ConnectionRow()
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .scenePadding(.horizontal)
    }
  }
}

/// A stop control on both workout pages asks before changing the recording.
/// Saving can also finish the linked iPhone workout if sets have been logged.
/// On a dimmed wrist it stays in place, outlined rather than filled.
private struct StopButton: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @State private var choosing = false

  var body: some View {
    let paused = manager.phase == .paused
    let tint = paused ? WatchTheme.lime : WatchTheme.error
    Button {
      choosing = true
    } label: {
      Image(systemName: paused ? "play.fill" : "stop.fill")
        .font(.body.weight(.bold))
        .foregroundStyle(luminanceReduced ? tint : (paused ? WatchTheme.ink : WatchTheme.error))
        .frame(width: 44, height: 44)
        .background {
          Circle().fill(
            luminanceReduced ? Color.clear : (paused ? WatchTheme.lime : Color.red.opacity(0.2))
          )
        }
        .overlay {
          if luminanceReduced { Circle().stroke(tint.opacity(0.6), lineWidth: 1.5) }
        }
    }
    .buttonStyle(.plain)
    .dimmedInAlwaysOn()
    .accessibilityLabel(paused ? "Resume or end recording" : "Pause or end recording")
    .accessibilityHint("Asks before anything changes.")
    .confirmationDialog(
      paused ? "Recording paused" : "Stop recording?", isPresented: $choosing,
      titleVisibility: .visible
    ) {
      if paused {
        Button("Resume recording") { manager.resume() }
      } else {
        Button("Pause recording") { manager.pause() }
      }
      Button("End and save") { manager.end(save: true) }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        "End and save records this workout in Health. It can also finish a linked workout with logged sets on iPhone."
      )
    }
  }
}

/// Paused in words, not only in the timer's colour. VoiceOver hears it on the
/// timer and as an announcement, so this label is hidden from it.
private struct PausedLabel: View {
  var body: some View {
    MotionGate { animates in
      Label {
        Text("Paused")
      } icon: {
        Image(systemName: "pause.fill")
          .symbolEffect(.pulse, options: .repeating, isActive: animates)
      }
      .font(.caption.weight(.bold)).foregroundStyle(WatchTheme.warning)
    }
    .accessibilityHidden(true)
  }
}

private struct ConnectionRow: View {
  @Environment(WorkoutManager.self) private var manager

  var body: some View {
    if manager.reconnecting {
      Label("Connecting to iPhone…", systemImage: "iphone.radiowaves.left.and.right")
        .font(.footnote).foregroundStyle(.secondary)
    } else if !manager.mirrored {
      Label("iPhone not connected", systemImage: "iphone.slash")
        .font(.footnote).foregroundStyle(.secondary)
    }
  }
}

/// The clock: seconds while the wrist is raised, whole minutes when dimmed
/// (seconds that update once a minute read as frozen), in the same place.
private struct ElapsedTimeView: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.isLuminanceReduced) private var luminanceReduced
  @Environment(\.locale) private var locale

  var body: some View {
    if manager.phase == .paused {
      // Nothing changes while paused, so there is nothing to tick.
      timer(at: .now, paused: true)
    } else if luminanceReduced {
      TimelineView(.everyMinute) { context in
        timer(at: context.date, paused: false)
      }
    } else {
      TimelineView(.periodic(from: .now, by: 1)) { context in
        timer(at: context.date, paused: false)
      }
    }
  }

  private func timer(at date: Date, paused: Bool) -> some View {
    let elapsed = manager.elapsed(at: date)
    return Text(
      luminanceReduced
        ? WatchFormat.minutes(elapsed, locale: locale) : WatchFormat.clock(elapsed, locale: locale)
    )
    .font(.system(.title, design: .rounded, weight: .semibold).monospacedDigit())
    .foregroundStyle(paused ? Color.secondary : WatchTheme.lime)
    .privacySensitive()
    .lineLimit(1).minimumScaleFactor(0.6)
    .accessibilityLabel("Elapsed time")
    .accessibilityValue(WatchFormat.spoken(elapsed, paused: paused))
    .accessibilityAddTraits(.updatesFrequently)
  }
}

private struct HeartRateRow: View {
  @Environment(WorkoutManager.self) private var manager
  /// The sensor has had long enough: stop animating (a repeating effect keeps
  /// the display redrawing) and say so plainly.
  @State private var waitedTooLong = false

  var body: some View {
    MetricRow.heartRate(
      manager.heartRate, off: manager.heartRateOff, waitedTooLong: waitedTooLong
    )
    .task(id: manager.heartRate == nil) {
      waitedTooLong = false
      guard manager.heartRate == nil else { return }
      try? await Task.sleep(for: .seconds(MetricRow.measuringLimit))
      if !Task.isCancelled { waitedTooLong = true }
    }
  }
}

private struct EnergyRow: View {
  @Environment(WorkoutManager.self) private var manager

  var body: some View {
    MetricRow.energy(manager.activeEnergy, off: manager.activeEnergyOff)
  }
}

/// The heart-rate and energy rows on a dimmed wrist. `metrics` is not
/// observed, so these change with the minute tick that passes `date`, not per
/// sample.
private struct SampledReadings: View {
  @Environment(WorkoutManager.self) private var manager
  let date: Date

  var body: some View {
    let rate = WatchFormat.reading(manager.metrics?.heartRate)
    let energy = WatchFormat.reading(manager.metrics?.activeEnergy)
    MetricRow.heartRate(
      rate, off: manager.heartRateOff,
      waitedTooLong: manager.elapsed(at: date) >= MetricRow.measuringLimit)
    MetricRow.energy(energy, off: manager.activeEnergyOff)
  }
}

private struct MetricRow: View {
  /// Digits roll from one real reading to the next only when the user has not
  /// asked for less motion and the display is fully lit.
  @WatchMotionAllowed private var rollsDigits
  @Environment(\.dynamicTypeSize) private var typeSize
  let text: String
  let symbol: String
  let color: Color
  /// What the row is, for VoiceOver ("Heart rate").
  let label: String
  /// The reading, spoken ("72 beats per minute").
  let value: String
  /// The symbol beats while the reading is still being collected.
  var pulsing = false
  /// A live heart rate: the heart beats at this rate.
  var beatsPerMinute: Int?

  /// How long "Measuring…" may pulse before the row says there is no reading.
  static let measuringLimit: TimeInterval = 15

  static func heartRate(_ rate: Int?, off: Bool, waitedTooLong: Bool) -> MetricRow {
    if off {
      return MetricRow(
        text: "Off", symbol: "heart.fill", color: .red, label: "Heart rate",
        value: "Off in Health")
    }
    if let rate {
      return MetricRow(
        text: "\(rate) bpm", symbol: "heart.fill", color: .red, label: "Heart rate",
        value: "\(rate) beats per minute", beatsPerMinute: rate)
    }
    // The sensor's first reading can take a few seconds: say so, with the
    // heart beating, rather than a blank "--".
    return MetricRow(
      text: waitedTooLong ? "No reading" : "Measuring…", symbol: "heart.fill", color: .red,
      label: "Heart rate",
      value: waitedTooLong ? "No reading yet. Check your Watch fits snugly." : "Measuring",
      pulsing: !waitedTooLong)
  }

  static func energy(_ energy: Int?, off: Bool) -> MetricRow {
    if off {
      return MetricRow(
        text: "Off", symbol: "flame.fill", color: .orange, label: "Active energy",
        value: "Off in Health")
    }
    if let energy {
      return MetricRow(
        text: "\(energy) kcal", symbol: "flame.fill", color: .orange, label: "Active energy",
        value: "\(energy) kilocalories")
    }
    return MetricRow(
      text: "-- kcal", symbol: "flame.fill", color: .orange, label: "Active energy",
      value: "Not available yet")
  }

  var body: some View {
    Label {
      Text(text).font(.title3.monospacedDigit())
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2).minimumScaleFactor(0.85)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(rollsDigits ? ContentTransition.numericText() : .identity)
        .animation(rollsDigits ? Animation.easeOut(duration: 0.2) : nil, value: text)
    } icon: {
      // The heartbeat and the rolling digits are this page's only motion;
      // energy changes too often to earn its own effect.
      if let beatsPerMinute {
        HeartbeatSymbol(beatsPerMinute: beatsPerMinute)
      } else {
        Image(systemName: symbol).foregroundStyle(color)
          .symbolEffect(.pulse, options: .repeating, isActive: pulsing && rollsDigits)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(value)
    .accessibilityAddTraits(.updatesFrequently)
    .privacySensitive()
  }
}

private struct ControlsPage: View {
  @Environment(WorkoutManager.self) private var manager
  @State private var confirmingDiscard = false

  var body: some View {
    let paused = manager.phase == .paused
    ScrollView {
      // Pause sits apart from End, which has no confirmation, so a rushed tap
      // meant for Pause can't end the recording.
      VStack(spacing: 12) {
        Button {
          paused ? manager.resume() : manager.pause()
        } label: {
          Label(
            paused ? "Resume recording" : "Pause recording",
            systemImage: paused ? "play.fill" : "pause.fill")
        }
        .buttonStyle(WatchButtonStyle(.primary))

        // End saves and shows the summary. No confirmation: Discard is the
        // separate, confirmed way to throw the workout away.
        Button {
          manager.end(save: true)
        } label: {
          Label("End and save", systemImage: "xmark")
        }
        .buttonStyle(WatchButtonStyle(.end))
        .padding(.top, 8)

        Button(role: .destructive) {
          confirmingDiscard = true
        } label: {
          Label("Discard recording", systemImage: "trash")
        }
        .buttonStyle(WatchButtonStyle(.quiet))

        if !manager.mirrored { ReconnectButton() }
      }
      .scenePadding(.horizontal)
    }
    .confirmationDialog("Discard this recording?", isPresented: $confirmingDiscard) {
      Button("Discard recording", role: .destructive) { manager.end(save: false) }
      Button("Keep going", role: .cancel) {}
    } message: {
      Text(
        "This workout won’t be saved. Health samples already recorded may remain. Your iPhone sets stay."
      )
    }
  }
}

private struct ReconnectButton: View {
  @Environment(WorkoutManager.self) private var manager

  var body: some View {
    Button {
      Task { await manager.reconnect() }
    } label: {
      Label(
        manager.reconnecting ? "Connecting…" : "Reconnect to iPhone",
        systemImage: "iphone.radiowaves.left.and.right")
    }
    .buttonStyle(WatchButtonStyle(.quiet))
    .disabled(manager.reconnecting)
    .dimmedInAlwaysOn()
  }
}

// MARK: - Sets

/// The set to do next on the iPhone's FORMA workout, and its rest. The iPhone
/// decides everything here; Complete names exactly the set on show, and the
/// rest counts down on this Watch's clock from the iPhone's deadline.
private struct SetsPage: View {
  @Environment(WorkoutManager.self) private var manager

  var body: some View {
    ScrollViewReader { reader in
      setScroll
        .onChange(of: manager.setProgress?.set?.identity) { old, new in
          // After reaching Complete on a small screen, bring the new rest or
          // exercise back into view. A measurement edit alone keeps the scroll.
          if old?.sessionID != new?.sessionID || old?.entryID != new?.entryID
            || old?.setIndex != new?.setIndex
          {
            reader.scrollTo("set-page-start", anchor: .top)
          }
        }
    }
    .onChange(of: manager.restsEnded) { _, _ in
      AccessibilityNotification.Announcement("Rest over").post()
    }
    .onChange(of: manager.confirmedSets) { _, _ in
      AccessibilityNotification.Announcement("Set logged").post()
    }
    .onChange(of: manager.setNotice) { _, notice in
      if let notice { AccessibilityNotification.Announcement(notice).post() }
    }
  }

  private var setScroll: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 6) {
        if manager.phase == .paused {
          Label("Recording paused", systemImage: "pause.fill")
            .font(.caption.weight(.bold)).foregroundStyle(WatchTheme.warning)
        }
        if let progress = manager.setProgress {
          if let rest = progress.rest {
            RestPanel(
              rest: rest, sessionID: progress.sessionID,
              canSkip: manager.mirrored && progress.blocked != .iPhoneLocked)
          }
          if let set = progress.set {
            // A valid index and a valid ordinal can still disagree. Never
            // offer to log a different position from the one on the wrist.
            if set.isValid, set.identity.setIndex == set.number - 1 {
              SetHeader(exercise: progress.exercise, set: set, upNext: progress.rest != nil)
              SetStatusRow(progress: progress)
              CompleteSetButton(set: set)
            } else {
              setsHeading
              Text("Check the current set on your iPhone.").font(.footnote)
            }
          } else {
            HStack {
              Label("All sets done", systemImage: "checkmark.circle.fill")
                .font(.headline).foregroundStyle(WatchTheme.lime)
                .fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              StopButton()
            }
            SetStatusRow(progress: progress)
            Text("Check your workout on iPhone or end and save here.")
              .font(.footnote).foregroundStyle(.secondary)
          }
        } else if manager.setsUnavailable != nil {
          setsHeading
          Label(WorkoutManager.unlockOnceMessage, systemImage: "lock.fill")
            .font(.footnote).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        if !manager.mirrored { ReconnectButton() }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .scenePadding(.horizontal)
      .id("set-page-start")
    }
  }

  private var setsHeading: some View {
    HStack {
      Text("Sets").font(.headline).accessibilityAddTraits(.isHeader)
      Spacer(minLength: 0)
      StopButton()
    }
  }
}

private struct SetHeader: View {
  let exercise: String
  let set: WatchPendingSet
  let upNext: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 6) {
        VStack(alignment: .leading, spacing: 4) {
          Text(
            upNext
              ? "Next · Set \(set.number) of \(set.count)" : "Set \(set.number) of \(set.count)"
          )
          .font(.footnote.weight(.semibold).monospacedDigit())
          .foregroundStyle(WatchTheme.lime)
          .fixedSize(horizontal: false, vertical: true)
          WatchSetMap(set: set)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
        .privacySensitive()
        StopButton()
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(exercise).font(.headline)
        Text(set.target).font(.title3.weight(.bold).monospacedDigit())
      }
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("\(upNext ? "Next, " : "")\(exercise), set \(set.number) of \(set.count)")
      .accessibilityValue(set.spokenTarget)
      .accessibilityAddTraits(.isHeader)
      .accessibilitySortPriority(1)
      .privacySensitive()
    }
    .accessibilityElement(children: .contain)
  }
}

/// The iPhone offers the first unticked set in this movement. Earlier sets
/// are confirmed, later positions could be ticked out of order. Show those
/// as neutral dots. The taller mark identifies the current set without colour.
private struct WatchSetMap: View {
  let set: WatchPendingSet

  var body: some View {
    let width = min(7, set.count)
    let first = max(1, min(set.number - width / 2, set.count - width + 1))
    let last = first + width - 1
    HStack(spacing: 3) {
      if first > 1 { continuation }
      ForEach(first...last, id: \.self) { position in
        if position < set.number {
          RoundedRectangle(cornerRadius: 2).fill(WatchTheme.lime)
            .frame(width: 6, height: 10)
        } else if position == set.number {
          RoundedRectangle(cornerRadius: 2).strokeBorder(WatchTheme.lime, lineWidth: 2)
            .frame(width: 7, height: 15)
        } else {
          Circle().fill(.secondary).frame(width: 6, height: 6)
        }
      }
      if last < set.count { continuation }
    }
    .accessibilityHidden(true)
  }

  private var continuation: some View {
    Image(systemName: "ellipsis").font(.system(size: 8, weight: .bold))
      .foregroundStyle(.secondary)
  }
}

/// A new target can arrive before the answer for the last tap. Keep the
/// pending state independent of which set the iPhone now offers.
private struct CompleteSetButton: View {
  @Environment(WorkoutManager.self) private var manager
  @State private var lastTap: ContinuousClock.Instant?
  let set: WatchPendingSet

  var body: some View {
    let waiting = manager.completingSet != nil
    Button {
      // A very fast acknowledgement can put another set under a double tap.
      let now = ContinuousClock.now
      if let lastTap, now - lastTap < .milliseconds(450) { return }
      self.lastTap = now
      manager.completeSet(set.identity)
    } label: {
      if waiting {
        Label("Logging…", systemImage: "ellipsis.circle")
      } else {
        Label("Complete set", systemImage: "checkmark")
      }
    }
    .buttonStyle(WatchButtonStyle(.primary))
    .disabled(!manager.canCompleteSet(set.identity))
    .dimmedInAlwaysOn()
    .accessibilityLabel(waiting ? "Logging set" : "Complete set \(set.number)")
    .accessibilityHint("Logs this set on your iPhone.")
  }
}

/// The rest: a countdown on this Watch's clock from the iPhone's deadline,
/// or the time left on a paused rest. The digits are system-drawn timer
/// text, so nothing re-renders each second; the view changes once more, just
/// past the deadline, to "Rest over", so the count never sits at 0:01.
private struct RestPanel: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.locale) private var locale
  @Environment(\.dynamicTypeSize) private var typeSize
  @WatchMotionAllowed private var barMoves
  let rest: WatchRest
  let sessionID: String
  let canSkip: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      if let end = rest.endsAt {
        TimelineView(.explicit(Self.entries(until: end))) { context in
          if context.date < end {
            running(until: end)
          } else {
            over
          }
        }
        .id(end)
      } else if let paused = rest.pausedSeconds {
        Text("Rest paused").font(.footnote.weight(.semibold)).foregroundStyle(WatchTheme.warning)
          .accessibilityHidden(true)
        timerLayout {
          Text(WatchFormat.clock(TimeInterval(paused), locale: locale))
            .font(.system(.title, design: .rounded, weight: .semibold).monospacedDigit())
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel("Rest paused")
            .accessibilityValue(WatchFormat.spoken(TimeInterval(paused), paused: false))
          skipButton
        }
      }
    }
  }

  /// Now, and once just past the deadline: the only redraws the countdown needs.
  private static func entries(until end: Date) -> [Date] {
    let now = Date.now
    return end > now ? [now, end.addingTimeInterval(0.05)] : [now]
  }

  private var timerLayout: AnyLayout {
    typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
      : AnyLayout(HStackLayout(spacing: 6))
  }

  @ViewBuilder private var skipButton: some View {
    // Older phones offer no revision. They can display a rest, but a tap
    // must always name the exact revision of the running or paused rest.
    if canSkip, let revision = rest.skipRevision {
      Button {
        guard manager.completingSet == nil else { return }
        if let end = rest.endsAt, end <= .now { return }
        manager.skipRest(sessionID: sessionID, revision: revision)
      } label: {
        Image(systemName: "forward.end.fill").font(.body.weight(.bold))
          .frame(width: 44, height: 44)
          .background(Circle().fill(Color.white.opacity(0.16)))
      }
      .buttonStyle(.plain)
      .disabled(manager.completingSet != nil)
      .dimmedInAlwaysOn()
      .accessibilityLabel("Skip rest")
      .accessibilityHint("Ends the rest on your iPhone.")
    }
  }

  @ViewBuilder private func running(until end: Date) -> some View {
    let start = end.addingTimeInterval(-TimeInterval(rest.totalSeconds))
    Text("Rest").font(.footnote.weight(.semibold)).foregroundStyle(WatchTheme.lime)
      .accessibilityHidden(true)
    let countdown = Text(timerInterval: start...end, countsDown: true, showsHours: false)
    timerLayout {
      countdown
        .font(.system(.largeTitle, design: .rounded, weight: .semibold).monospacedDigit())
        .foregroundStyle(WatchTheme.lime)
        .lineLimit(1).minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Rest remaining")
        .accessibilityValue(countdown)
        .accessibilityAddTraits(.updatesFrequently)
      skipButton
    }
    // A system-drawn bar that empties toward the deadline; left out with
    // Reduce Motion and on a dimmed wrist, where the digits are enough.
    if barMoves {
      ProgressView(timerInterval: start...end, countsDown: true) {
        EmptyView()
      } currentValueLabel: {
        EmptyView()
      }
      .tint(WatchTheme.lime)
      .accessibilityHidden(true)
    }
  }

  private var over: some View {
    Label("Rest over", systemImage: "bell.fill")
      .font(.headline).foregroundStyle(WatchTheme.lime)
  }
}

/// Why Complete is unavailable or didn't go through, in words.
private struct SetStatusRow: View {
  @Environment(WorkoutManager.self) private var manager
  let progress: WatchSetProgress

  var body: some View {
    if !manager.mirrored {
      Label("iPhone not connected. Sets can’t be logged from here.", systemImage: "iphone.slash")
        .font(.footnote).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    } else if progress.blocked == .iPhoneLocked {
      Label(WorkoutManager.lockedMessage, systemImage: "lock.fill")
        .font(.footnote).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    } else if progress.blocked == .incompleteMeasurements {
      Label("Enter measurements on your iPhone.", systemImage: "iphone")
        .font(.footnote).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    } else if manager.setsMayBeStale {
      Label(
        "May be behind your iPhone. Check it there.", systemImage: "arrow.triangle.2.circlepath"
      )
      .font(.footnote).foregroundStyle(WatchTheme.warning)
      .fixedSize(horizontal: false, vertical: true)
    } else if let notice = manager.setNotice {
      Label(notice, systemImage: "exclamationmark.triangle.fill")
        .font(.footnote).foregroundStyle(WatchTheme.warning)
        .fixedSize(horizontal: false, vertical: true)
    }
  }
}

// MARK: - Summary

private struct SummaryView: View {
  @Environment(WorkoutManager.self) private var manager
  @Environment(\.locale) private var locale
  @Environment(\.dynamicTypeSize) private var typeSize
  let metrics: WatchMetrics
  let saved: Bool

  private var titleLayout: AnyLayout {
    typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
      : AnyLayout(HStackLayout(spacing: 8))
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          titleLayout {
            SummarySeal(saved: saved)
            Text(saved ? "Saved to Health" : "Recording discarded").font(.headline)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityAddTraits(.isHeader)
          }
          if saved {
            Text(WatchFormat.clock(metrics.elapsed, locale: locale))
              .font(.title2.weight(.bold).monospacedDigit())
              .lineLimit(1).minimumScaleFactor(0.7)
              .accessibilityLabel("Workout time")
              .accessibilityValue(WatchFormat.spoken(metrics.elapsed, paused: false))
              .privacySensitive()
              .reveal(0)
            if let average = WatchFormat.reading(metrics.averageHeartRate) {
              SummaryRow(
                text: "\(average) bpm average", symbol: "heart.fill", color: .red,
                label: "Average heart rate", value: "\(average) beats per minute"
              )
              .reveal(1)
            }
            if let maximum = WatchFormat.reading(metrics.maxHeartRate) {
              SummaryRow(
                text: "\(maximum) bpm max", symbol: "arrow.up.heart.fill", color: .red,
                label: "Highest heart rate", value: "\(maximum) beats per minute"
              )
              .reveal(2)
            }
            if let energy = WatchFormat.reading(metrics.activeEnergy) {
              SummaryRow(
                text: "\(energy) kcal", symbol: "flame.fill", color: .orange,
                label: "Active energy", value: "\(energy) kilocalories"
              )
              .reveal(3)
            }
          }
          Text(receiptDetail).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .scenePadding(.horizontal)
      }
      // Done sits in the bottom toolbar, so it never scrolls out of reach and
      // watchOS draws it as a system control (Liquid Glass on watchOS 26).
      // It stays during Always On: there is nothing left to protect.
      .toolbar {
        ToolbarItem(placement: .bottomBar) {
          Button("Done") { manager.dismissSummary() }
            .tint(WatchTheme.lime)
        }
      }
    }
  }

  private var receiptDetail: String {
    guard saved else {
      return "This recording wasn’t saved to Health. Health samples already recorded may remain."
    }
    if manager.endedFromPhone {
      return "Ended from your iPhone. Open FORMA on your iPhone to check your workout."
    }
    return "FORMA can finish a linked workout with logged sets. Check your workout on iPhone."
  }
}

/// A finished reading, read by VoiceOver as a name and a value rather than
/// as abbreviations.
private struct SummaryRow: View {
  let text: String
  let symbol: String
  let color: Color
  let label: String
  let value: String

  var body: some View {
    Label {
      Text(text).monospacedDigit().fixedSize(horizontal: false, vertical: true)
    } icon: {
      Image(systemName: symbol).foregroundStyle(color)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(label)
    .accessibilityValue(value)
    .privacySensitive()
  }
}

// MARK: - Shared

/// Shown while the Watch is waiting on HealthKit: starting the session and its
/// sensors, restoring a workout, or saving. The heart beats so the screen never
/// looks frozen; with Reduce Motion or on a dimmed wrist it stays still.
private struct WatchLoadingMark: View {
  let title: String
  var detail: String?

  var body: some View {
    VStack(spacing: 8) {
      LoadingHeart()
      Text(title).font(.headline).multilineTextAlignment(.center)
      if let detail {
        Text(detail).font(.footnote).foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
  }
}

/// Large, labelled targets (at least 48 pt tall) with the label colour set by
/// the style, so it doesn't depend on how the system tints a prominent button.
/// A destructive role uses light red against a dark background.
private struct WatchButtonStyle: ButtonStyle {
  enum Kind { case primary, end, quiet }

  @Environment(\.isEnabled) private var isEnabled
  @WatchMotionAllowed private var animates
  let kind: Kind

  init(_ kind: Kind) { self.kind = kind }

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .foregroundStyle(foreground(destructive: configuration.role == .destructive))
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .frame(maxWidth: .infinity, minHeight: 48)
      .background(background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
      .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
      .animation(animates ? .easeOut(duration: 0.12) : nil, value: configuration.isPressed)
  }

  private func foreground(destructive: Bool) -> Color {
    if destructive { return WatchTheme.error }
    return switch kind {
    case .primary: WatchTheme.ink
    case .end: WatchTheme.error
    case .quiet: .primary
    }
  }

  private var background: Color {
    switch kind {
    case .primary: WatchTheme.lime
    case .end: Color.red.opacity(0.2)
    case .quiet: Color.white.opacity(0.12)
    }
  }
}

/// Always On keeps a control where it was, shown as unavailable rather than
/// removed, so raising the wrist never reflows the screen.
private struct DimmedInAlwaysOn: ViewModifier {
  @Environment(\.isLuminanceReduced) private var luminanceReduced

  func body(content: Content) -> some View {
    content.opacity(luminanceReduced ? 0.6 : 1)
  }
}

/// A low-luminance ink background with black for the dimmed wrist.
private struct SessionBackground: ViewModifier {
  @Environment(\.isLuminanceReduced) private var luminanceReduced

  func body(content: Content) -> some View {
    content.containerBackground(
      luminanceReduced ? Color.black : WatchTheme.ink.opacity(0.5),
      for: .tabView)
  }
}

extension View {
  fileprivate func dimmedInAlwaysOn() -> some View { modifier(DimmedInAlwaysOn()) }
  fileprivate func sessionBackground() -> some View { modifier(SessionBackground()) }
}

/// Clock and duration text without `String(format:)`, which would run every second.
enum WatchFormat {
  /// A missing or unrepresentable measurement should stay absent.
  static func reading(_ value: Double?) -> Int? {
    guard let value, value.isFinite, value >= 0 else { return nil }
    return Int(exactly: value.rounded())
  }

  /// `mm:ss`, or `h:mm:ss` after the first hour, in the wearer's digits and
  /// separators (see `WatchClock`).
  static func clock(_ interval: TimeInterval, locale: Locale) -> String {
    WatchClock.text(interval, locale: locale)
  }

  /// Use the same two-day ceiling as WatchClock, including on 32-bit watches.
  private static func seconds(_ interval: TimeInterval) -> Int {
    interval.isFinite ? Int(min(max(0, interval), 86_400 * 2)) : 0
  }

  /// Round down to whole minutes before formatting the Always On clock.
  static func minutes(_ interval: TimeInterval, locale: Locale) -> String {
    Duration.seconds(seconds(interval) / 60 * 60).formatted(
      .units(allowed: [.hours, .minutes], width: .abbreviated).locale(locale))
  }

  /// "12 minutes, 34 seconds", for VoiceOver, which would read `12:34` as a time of day.
  static func spoken(_ interval: TimeInterval, paused: Bool) -> String {
    let duration = Duration.seconds(seconds(interval)).formatted(
      .units(allowed: [.hours, .minutes, .seconds], width: .wide))
    return paused ? "Paused, \(duration)" : duration
  }
}
