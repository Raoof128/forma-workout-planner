import FORMACore
import FORMASurfaces
import SwiftUI
import UIKit

@main
struct FORMAApp: App {
  @State private var model: AppModel
  @Environment(\.scenePhase) private var scenePhase

  init() {
    let model = AppModel()
    _model = State(initialValue: model)
    // Set before any scene exists: a Lock Screen button press can launch the app with no window.
    LiveActivityActions.handler = { [weak model] action in await model?.perform(action) }
  }

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(model)
        .formaMotionRoot(model.motion)
        .tint(FormaTheme.accent)
        .task { await model.load() }
        .onOpenURL { url in
          if let route = WidgetRoute(url: url) { model.widgetRoute = route }
        }
        .task(id: scenePhase) {
          guard scenePhase == .active else { return }
          // A boundary tick, not a per-second timer; guest training also rolls over at midnight.
          while !Task.isCancelled {
            let now = Date.now
            let next =
              TrainingDate.calendar.date(
                byAdding: .day, value: 1,
                to: TrainingDate.calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
            do { try await Task.sleep(for: .seconds(max(1, next.timeIntervalSince(now)))) } catch {
              return
            }
            model.refreshTrainingClock()
          }
        }
        // Returning to the app fetches the account's copy and sends anything
        // waiting. Launch does the same from `load()`.
        .onChange(of: scenePhase) { _, phase in
          // Before anything else, so the app-switcher snapshot iOS takes on the
          // way out shows the cover, not the screen.
          PrivacyShield.shared.update(for: phase)
          // The keyboard has its own window above the cover: put it away on
          // the way to the background so typed text isn't in the snapshot.
          // Not on `.inactive`, which also comes with Control Center.
          if PrivacyShield.dismissesKeyboard(phase) {
            UIApplication.shared.sendAction(
              #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
          }
          if phase == .active {
            Task { await model.sceneBecameActive() }
            // A launch or Watch reading the lock held up (also on unlock).
            Task { await model.protectedDataBecameAvailable() }
          }
          if phase == .background { model.widgets.requestReload() }
          // The workout screen arms the rest reminder while it is open; this
          // covers a rest left running after Save & close.
          Task {
            await RestReminder.shared.sync(
              restEnd: model.workspace?.active?.restEnd,
              muted: model.workspace?.profile.muted ?? false, appActive: phase == .active)
          }
        }
    }
  }
}

struct RootView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  @State private var navigation = TrainingNavigation()
  @State private var workoutCoverVisible = false
  @State private var widgetNavigationIDs: [TrainingTab: UUID] = [:]

  var body: some View {
    @Bindable var model = model
    @Bindable var navigation = navigation
    Group {
      // `hasWorkspace` rather than `workspace`: the latter changes on every
      // logged set and would rebuild this whole tree each time.
      if model.hasWorkspace {
        TrainingTabs(selection: $navigation.selection) { tab in
          tabStack(tab)
        }
        .toolbar(.hidden, for: .tabBar)
        // A different owner (guest or a member) starts every screen afresh, so
        // nothing pushed earlier can keep showing another account's training.
        .id(model.storeIdentity)
        .modifier(ActiveTrainingAccessory())
        .sheet(
          item: $model.pendingStart,
          onDismiss: {
            model.startSheetDismissed()
            handleWidgetRoute()
          }
        ) { request in
          StartWorkoutSheet(request: request).environment(model)
        }
        // Clearing the receipt while the cover is still sliding away would
        // re-render it as an empty screen, so clear it once dismissal ends.
        .fullScreenCover(
          isPresented: $model.workoutPresented,
          onDismiss: {
            workoutCoverVisible = false
            model.receipt = nil
            handleWidgetRoute()
          }
        ) {
          NavigationStack {
            if let receipt = model.receipt {
              WorkoutReceipt(session: receipt)
                .transition(motion.transition(.opacity.combined(with: .scale(scale: 0.98))))
            } else {
              WorkoutView()
                .transition(.opacity)
            }
          }
          // The receipt exists only after the finished workout is saved, so
          // this hand-off follows the durable result.
          .animation(motion.animation(FormaMotion.navigation), value: model.receipt != nil)
          // UIKit takes the presenting views out of the window under a
          // full-screen cover, so the workout plays its haptics from here; the
          // root's relay stands down while this is on screen (no double play).
          .background { FormaHapticRelay() }
          // The receipt's Watch card must not say the Watch is saving when it
          // never got the end request.
          .environment(\.watchEndUnconfirmed, model.watch.unsentEnd?.notice)
          .environment(model)
          .environment(\.formaMotion, motion)
          .onAppear { workoutCoverVisible = true }
          .onDisappear { workoutCoverVisible = false }
          .onOpenURL { model.receiveWidgetURL($0) }
          .interactiveDismissDisabled()
        }
      } else if let gate = model.accountGate {
        AccountGateView(gate: gate)
      } else if let failure = model.loadFailure {
        LaunchFailureView(message: failure)
      } else {
        VStack(spacing: 24) {
          FormaLoadingMark().frame(width: 64, height: 64)
          ProgressView("Opening your training space…")
          if model.waitingForProtectedData {
            // The store is protected until the iPhone is unlocked.
            Text("Unlock your iPhone to open your training.")
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
              .multilineTextAlignment(.center)
          }
        }
        .padding(FormaSpacing.xl)
        .transition(.opacity)
      }
    }
    // The opened workspace cross-fades in over the loading state rather than
    // cutting to it.
    .animation(motion.animation(FormaMotion.reveal), value: model.hasWorkspace)
    // Fill the whole window so the loading state continues the launch
    // screen's colour instead of flashing the default white around it.
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(FormaTheme.canvas.ignoresSafeArea())
    .background {
      // The workout cover plays its own; see the cover above.
      if !workoutCoverVisible { FormaHapticRelay() }
    }
    .environment(navigation)
    .onChange(of: model.storeIdentity) { _, _ in
      navigation.popAllToRoot()
      navigation.select(.today)
    }
    .onChange(of: model.widgetRoute) { handleWidgetRoute() }
    .onChange(of: model.hasWorkspace) { handleWidgetRoute() }
    .onChange(of: model.widgetEditingCount) { handleWidgetRoute() }
    .onChange(of: model.busy) { handleWidgetRoute() }
    .onAppear { handleWidgetRoute() }
    .preferredColorScheme(
      model.appearance == .system ? nil : model.appearance == .dark ? .dark : .light
    )
    .modifier(RootAlerts(navigation: navigation))
  }

  /// One tab: its own navigation stack, bound to the path the tab bar can clear.
  private func tabStack(_ tab: TrainingTab) -> some View {
    let path = Binding(
      get: { navigation.paths[tab] ?? [] }, set: { navigation.paths[tab] = $0 })
    return NavigationStack(path: path) {
      tabRoot(tab).trainingDestinations()
    }
    .id(widgetNavigationIDs[tab])
    .toolbar(.hidden, for: .tabBar)
  }

  @ViewBuilder
  private func tabRoot(_ tab: TrainingTab) -> some View {
    switch tab {
    case .today: TodayView()
    case .plan: PlanView()
    case .progress: ProgressViewScreen()
    case .you: YouView()
    }
  }

  private func openWidgetTab(_ tab: TrainingTab) {
    widgetNavigationIDs[tab] = UUID()
    // The stack is rebuilt, so a path left from before would push again.
    navigation.paths[tab] = []
    navigation.select(tab)
  }

  private func handleWidgetRoute() {
    guard model.hasWorkspace, let route = model.widgetRoute else { return }
    let destination = model.widgetDestination(for: route)
    guard model.widgetEditingCount == 0, !model.busy else { return }
    if destination != .active {
      if model.workoutPresented || workoutCoverVisible {
        if model.receipt != nil { model.workoutPresented = false }
        // A widget must never bypass the workout's validation/Save & close guard.
        // The workout shows a queued-link banner and onDismiss drains this route.
        return
      }
      guard model.pendingStart == nil else { return }
    }
    model.widgetRoute = nil
    switch destination {
    case .today:
      openWidgetTab(.today)
    case .plan: openWidgetTab(.plan)
    case .progress: openWidgetTab(.progress)
    case .settings:
      // The widget's "Enable widgets in You" prompt: land on the sharing toggle.
      navigation.youFocus = .widgetSharing
      openWidgetTab(.you)
    case .routine(let id):
      openWidgetTab(.today)
      navigation.paths[.today] = [.routine(id)]
    case .active:
      model.receipt = nil
      model.workoutPresented = true
    case .unavailable:
      // The notice sends the person to Plan, so that is where it opens.
      openWidgetTab(.plan)
      model.widgetNotice =
        "That saved item is no longer available for this training space. Choose a current routine in Plan."
    }
  }
}

/// The four tabs, in `TrainingTab` order. The system bar is hidden (FORMA
/// draws its own), so a tab's title and symbol only identify it. `Tab` from
/// iOS 18; `tabItem`, deprecated in the iOS 27.2 SDK, only where `Tab` does not exist.
private struct TrainingTabs<Content: View>: View {
  @Binding var selection: TrainingTab
  @ViewBuilder let content: (TrainingTab) -> Content

  var body: some View {
    if #available(iOS 18.0, *) {
      TabView(selection: $selection) {
        ForEach(TrainingTab.allCases, id: \.self) { tab in
          Tab(tab.title, systemImage: tab.symbol, value: tab) { content(tab) }
        }
      }
    } else {
      TabView(selection: $selection) {
        ForEach(TrainingTab.allCases, id: \.self) { tab in
          content(tab)
            .tabItem { Label(tab.title, systemImage: tab.symbol) }
            .tag(tab)
        }
      }
    }
  }
}

/// The floating tab bar and resume control. A `safeAreaInset` on the
/// `TabView` does not reach the tabs' scroll views (the hidden system tab bar
/// owns their insets), so each page ended under the bar. The bar floats as an
/// overlay instead and reports its height; every tab screen's scroll view
/// keeps that much clear at the bottom (`TrainingBarClearance`).
///
/// While the keyboard is up the bar steps aside, as the system tab bar stays
/// behind the keyboard: riding above it covered search results and the field
/// being typed in. It ignores the keyboard's safe area so it leaves from, and
/// returns to, its own place at the bottom instead of jumping above the keys.
private struct ActiveTrainingAccessory: ViewModifier {
  @Environment(AppModel.self) private var model
  @Environment(TrainingNavigation.self) private var navigation
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .bottom) {
        // The animation is scoped to the bar, so the tab screens behind it
        // follow the keyboard as they always have.
        ZStack {
          if !navigation.keyboardVisible {
            bar.transition(motion.transition(.opacity.combined(with: .move(edge: .bottom))))
          }
        }
        .animation(motion.animation(FormaMotion.reveal), value: navigation.keyboardVisible)
        .ignoresSafeArea(.keyboard, edges: .bottom)
      }
      .onReceive(
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)
      ) { _ in
        if !navigation.keyboardVisible { navigation.keyboardVisible = true }
      }
      .onReceive(
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)
      ) { _ in
        if navigation.keyboardVisible { navigation.keyboardVisible = false }
      }
  }

  private var bar: some View {
    let compact = TrainingBarLayout.isCompact(
      collapsed: navigation.collapsed, motion: motion, textSize: textSize, voiceOver: voiceOver,
      switchControl: switchControl)
    // One container, so the two glass surfaces 4pt apart sample the same
    // backdrop and never merge (the container spacing is below the gap).
    return GlassGroup(spacing: 2) {
      VStack(spacing: FormaSpacing.xxs) {
        if model.activeWorkoutName != nil {
          ResumeTrainingControl()
            .formaControlSurface(.capsule, interactive: true)
            .background {
              if compact { Capsule().fill(FormaTheme.canvas.opacity(0.95)) }
            }
        }
        TrainingTabBar(compact: compact)
      }
      // In landscape the bar keeps a phone-width capsule instead of spanning
      // the screen (no effect in portrait, where every iPhone is narrower).
      .frame(maxWidth: 480)
    }
    .padding(.horizontal, FormaSpacing.md).padding(.vertical, FormaSpacing.xxs)
    .frame(maxWidth: .infinity)
    .background {
      // In compact mode only the two capsules need backing. Keep the
      // visible controls on both sides of the folded bar interactive.
      TrainingBarBackdrop()
        .opacity(compact ? 0 : 1)
        .animation(motion.animation(FormaMotion.reveal), value: compact)
    }
    .background {
      GeometryReader { proxy in
        Color.clear.preference(key: TrainingBarHeightKey.self, value: proxy.size.height)
      }
    }
    .onPreferenceChange(TrainingBarHeightKey.self) { height in
      // Whole points only, so sub-point layout jitter never re-lays out every tab.
      navigation.measureBar(height: height)
    }
  }
}

private struct TrainingBarHeightKey: PreferenceKey {
  static let defaultValue: CGFloat = 0
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = max(value, nextValue())
  }
}

/// Adjacent Liquid Glass surfaces share a `GlassEffectContainer` on iOS 26.
private struct GlassGroup<Content: View>: View {
  let spacing: CGFloat
  @ViewBuilder let content: Content

  var body: some View {
    if #available(iOS 26.0, *) {
      GlassEffectContainer(spacing: spacing) { content }
    } else {
      content
    }
  }
}

private struct ResumeTrainingControl: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.formaMotion) private var motion

  var body: some View {
    // Read the mutable session only in the accessory. The surrounding tab
    // stacks don't need to be rebuilt on each set or rest update.
    if let session = model.workspace?.active {
      let progress = WorkoutNavigation(session)
      let completed = progress.done
      let total = progress.total
      let counts = "\(completed) of \(countPhrase(total, "set"))"
      Button {
        model.receipt = nil
        model.workoutPresented = true
      } label: {
        HStack(spacing: FormaSpacing.sm) {
          playButton(completed: completed, total: total)
          VStack(alignment: .leading, spacing: 2) {
            Text(session.name)
              .font(.subheadline.weight(.semibold))
              .lineLimit(textSize.isAccessibilitySize ? 2 : 1)
            Text("Resume · \(counts)")
              .font(.caption.weight(.medium)).monospacedDigit()
              .foregroundStyle(FormaTheme.secondary)
              .lineLimit(1).minimumScaleFactor(0.75)
          }
          Spacer(minLength: 0)
          if textSize <= .large && total > 0 {
            SetMap(counts: progress.counts, completed: progress.completed, onDark: false)
              .frame(width: 76, height: 12)
          }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .foregroundStyle(FormaTheme.primary)
        .padding(.leading, FormaSpacing.sm).padding(.trailing, FormaSpacing.lg)
        .padding(.vertical, FormaSpacing.xs)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Resume \(session.name)")
      .accessibilityValue("\(counts) completed")
      .accessibilityHint("Opens your saved active workout.")
      .accessibilityIdentifier("resume-workout-accessory")
      .accessibilityShowsLargeContentViewer {
        Label("Resume \(session.name), \(counts)", systemImage: "play.circle.fill")
      }
      .disabled(model.busy)
    }
  }

  private func playButton(completed: Int, total: Int) -> some View {
    let fraction = CGFloat(completed) / CGFloat(max(1, total))
    return ZStack {
      Circle().stroke(FormaTheme.boundary.opacity(0.5), lineWidth: 3)
      Circle().trim(from: 0, to: fraction)
        .stroke(FormaTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        .rotationEffect(.degrees(-90))
        .animation(motion.allowsSpatialMotion ? FormaMotion.reveal : nil, value: fraction)
      Image(systemName: "play.fill").font(.footnote.weight(.bold)).offset(x: 1)
        .foregroundStyle(FormaTheme.ink)
        .frame(width: 28, height: 28)
        .background(FormaTheme.lime, in: Circle())
    }
    .frame(width: 36, height: 36)
    .accessibilityHidden(true)
  }
}

/// The root's alerts, kept out of `RootView.body` so the compiler can type-check
/// that chain in reasonable time.
struct RootAlerts: ViewModifier {
  @Environment(AppModel.self) private var model
  let navigation: TrainingNavigation

  func body(content: Content) -> some View {
    content
      .alert(
        "Link unavailable",
        isPresented: Binding(
          get: { model.widgetNotice != nil }, set: { if !$0 { model.widgetNotice = nil } }
        )
      ) {
        Button("OK", role: .cancel) { model.widgetNotice = nil }
      } message: {
        Text(model.widgetNotice ?? "")
      }
      // A failure reported with its own title (a deletion, a setting, a
      // sign-out clean-up) is named as itself; any other is a change that
      // was not saved. "OK" because often nothing is left to edit.
      .alert(
        model.errorTitle ?? "Couldn’t save this change",
        isPresented: Binding(
          get: { model.errorMessage != nil && !model.workoutPresented },
          set: { if !$0 { model.dismissFailureAlert() } }
        )
      ) {
        Button("OK", role: .cancel) { model.dismissFailureAlert() }
      } message: {
        Text(model.errorMessage ?? "Your last saved workout has been preserved.")
      }
      // The account ended this sign-in on its own: say why, and what happened
      // to the training and any open workout. Sign in continues on You.
      .alert(
        model.account.interruption?.title ?? "",
        isPresented: Binding(
          get: { model.account.interruption != nil },
          set: { if !$0 { model.account.dismissInterruption() } }),
        presenting: model.account.interruption
      ) { interruption in
        Button(interruption.signInTitle) {
          navigation.select(.you)
          model.account.signInFromInterruption()
        }
        Button(interruption.dismissTitle, role: .cancel) {}
      } message: {
        Text($0.message)
      }
      // Finish or Discard couldn't reach the Watch, and the workout screen
      // that showed it has closed. Once read, the end is still sent if the
      // Watch reconnects.
      .alert(
        "Your Apple Watch may still be recording",
        isPresented: Binding(
          get: {
            Self.showsUnsentEnd(model.watch.unsentEnd, workoutPresented: model.workoutPresented)
          },
          set: { if !$0 { model.watch.acknowledgeUnsentEnd() } })
      ) {
        Button("Try again") { Task { await model.watch.retryUnsentEnd() } }
        Button("OK", role: .cancel) { model.watch.acknowledgeUnsentEnd() }
      } message: {
        Text(model.watch.unsentEnd?.notice ?? "")
      }
      // A Discard the Watch never got, for a recording that has since ended
      // there: it may have been saved, and the person can remove it in Health.
      .alert(
        "Check Apple Health",
        isPresented: Binding(
          get: { model.watch.endReport != nil && !model.workoutPresented },
          set: { if !$0 { model.watch.acknowledgeEndReport() } })
      ) {
        Button("OK", role: .cancel) { model.watch.acknowledgeEndReport() }
      } message: {
        Text(model.watch.endReport ?? "")
      }
  }

  /// The unsent-end alert waits for the workout screen (and its receipt) to
  /// close, where the same notice is already on screen.
  static func showsUnsentEnd(
    _ unsentEnd: WatchWorkoutCoordinator.UnsentEnd?, workoutPresented: Bool
  ) -> Bool {
    guard let unsentEnd else { return false }
    return !unsentEnd.acknowledged && !workoutPresented
  }
}

/// "Your training couldn’t be opened": what happened, Try again, and for a
/// store that failed, a way out that keeps the data. A copy can be exported
/// through the share sheet before anything is set aside.
private struct LaunchFailureView: View {
  @Environment(AppModel.self) private var model
  let message: String
  @State private var export: RecoveryExport?
  @State private var preparing = false
  @State private var startingFresh = false
  @State private var confirmingFresh = false
  @State private var exportNote: String?

  var body: some View {
    ContentUnavailableView {
      Label(
        "Your training couldn’t be opened", systemImage: "externaldrive.badge.exclamationmark")
    } description: {
      VStack(spacing: FormaSpacing.sm) {
        Text(message)
        if let exportNote { Text(exportNote).accessibilityIdentifier("recovery-export-note") }
      }
    } actions: {
      Button("Try again") { Task { await model.load() } }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(preparing || startingFresh)
      if let recovery = model.launchRecovery {
        Button {
          prepareExport()
        } label: {
          Label(
            preparing ? "Preparing a copy…" : "Export a copy", systemImage: "square.and.arrow.up")
        }
        .buttonStyle(.bordered)
        .disabled(preparing || startingFresh)
        .accessibilityIdentifier("recovery-export")
        Button(Self.freshTitle(recovery), role: .destructive) { confirmingFresh = true }
          .disabled(preparing || startingFresh)
          .accessibilityIdentifier("recovery-start-fresh")
          .confirmationDialog(
            Self.freshTitle(recovery), isPresented: $confirmingFresh, titleVisibility: .visible
          ) {
            Button("Export a copy first") { prepareExport() }
            Button(Self.freshTitle(recovery), role: .destructive) {
              startingFresh = true
              Task {
                await model.startFresh()
                startingFresh = false
              }
            }
            Button("Cancel", role: .cancel) {}
          } message: {
            Text(Self.freshMessage(recovery))
          }
      }
    }
    .sheet(
      item: $export,
      onDismiss: {
        // The copies were for this share only; the originals stay put.
        cleanUp()
      }
    ) { export in
      ActivityShareSheet(items: export.files) { self.export = nil }
        .presentationDetents([.medium, .large])
    }
    .onDisappear { cleanUp() }
  }

  @State private var shared: RecoveryExport?

  private func prepareExport() {
    guard !preparing else { return }
    preparing = true
    exportNote = nil
    Task {
      switch await model.prepareRecoveryExport() {
      case .ready(let ready):
        // A copy prepared earlier whose sheet hasn't closed yet goes first.
        shared?.discard()
        shared = ready
        export = ready
      case .nothingKept:
        exportNote = "There is no readable copy on this iPhone to export."
      case .failed:
        exportNote = "FORMA couldn’t prepare a copy. Nothing was changed. Try again."
      }
      preparing = false
    }
  }

  private func cleanUp() {
    shared?.discard()
    shared = nil
  }

  static func freshTitle(_ recovery: StoreRecovery) -> String {
    recovery.isMemberCopy ? "Download my account’s copy again" : "Start with empty training"
  }

  static func freshMessage(_ recovery: StoreRecovery) -> String {
    let kept =
      "The copy that couldn’t be read stays on this iPhone, set aside and unchanged, but FORMA won’t show it, and Delete local data or removing the saved copy deletes it. Export it first to keep it somewhere you can open."
    return recovery.isMemberCopy
      ? "FORMA downloads your training again from your account. Changes not yet sent from this iPhone may be lost. \(kept)"
      : "FORMA starts again with the starter routines. \(kept)"
  }
}

/// The system share sheet for files.
private struct ActivityShareSheet: UIViewControllerRepresentable {
  let items: [URL]
  let finished: @MainActor () -> Void

  func makeUIViewController(context: Context) -> UIActivityViewController {
    let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
    controller.completionWithItemsHandler = { _, _, _, _ in finished() }
    return controller
  }

  func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// Covers the whole app while it isn't active, so the snapshot iOS keeps for
/// the app switcher shows no training, setup keys, recovery codes, coach tokens
/// or revealed passwords. A window of its own, above everything: sheets and
/// full-screen covers sit above the root view, so an overlay there would miss
/// them. Shown at once (no animation), so the snapshot never catches it halfway.
@MainActor
final class PrivacyShield {
  static let shared = PrivacyShield()
  private var windows: [UIWindow] = []

  static func covers(_ phase: ScenePhase) -> Bool { phase != .active }
  static func dismissesKeyboard(_ phase: ScenePhase) -> Bool { phase == .background }

  var isShowing: Bool { !windows.isEmpty }

  func update(for phase: ScenePhase) {
    if Self.covers(phase) { show() } else { hide() }
  }

  private func show() {
    guard windows.isEmpty else { return }
    for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
      let window = UIWindow(windowScene: scene)
      window.windowLevel = .alert + 1
      window.rootViewController = UIHostingController(rootView: PrivacyCover())
      window.isHidden = false
      windows.append(window)
    }
  }

  private func hide() {
    for window in windows { window.isHidden = true }
    windows = []
  }
}

private struct PrivacyCover: View {
  var body: some View {
    FormaTheme.canvas.ignoresSafeArea()
      .accessibilityHidden(true)
  }
}
