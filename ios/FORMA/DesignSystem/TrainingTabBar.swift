import Observation
import SwiftUI

enum TrainingTab: String, CaseIterable, Hashable {
  case today, plan, progress, you

  var title: String {
    switch self {
    case .today: "Today"
    case .plan: "Plan"
    case .progress: "Progress"
    case .you: "You"
    }
  }

  var symbol: String {
    switch self {
    case .today: "sun.max"
    case .plan: "square.stack"
    case .progress: "chart.xyaxis.line"
    case .you: "person.crop.circle"
    }
  }

  /// The filled form shown while the tab is selected. The chart has no
  /// filled form, so it keeps its outline.
  var selectedSymbol: String {
    switch self {
    case .today: "sun.max.fill"
    case .plan: "square.stack.fill"
    case .progress: "chart.xyaxis.line"
    case .you: "person.crop.circle.fill"
    }
  }
}

/// Directional distance prevents flicker from small movements and overscroll.
struct TabBarScrollState {
  private var previous: CGFloat?
  private var travel: CGFloat = 0
  private(set) var collapsed = false

  mutating func observe(offset: CGFloat, limit: CGFloat) {
    guard offset.isFinite, limit.isFinite else { return }
    let position = min(max(0, offset), max(0, limit))
    defer { previous = position }
    guard limit > 40, position > 8 else {
      collapsed = false
      travel = 0
      return
    }
    guard let previous else { return }
    let delta = position - previous
    if delta == 0 { return }
    if (delta > 0) != (travel > 0) { travel = 0 }
    travel += delta
    if travel >= 32 { collapsed = true }
    if travel <= -16 { collapsed = false }
  }
}

/// A screen pushed onto a tab's navigation stack. It holds ids, not models, so
/// a screen always shows the current saved data and a removed item is reported
/// in place instead of lingering in the path.
enum TrainingRoute: Hashable {
  case routine(String)
  case sessionCut(String)
  case session(String)
  case guide(String)
  case trainingDays
  case exerciseLibrary
  case privacy
  case mediaCredits
  // Account screens under You, so re-tapping You returns from them too.
  case syncDetails
  case accountProfile
  case accountSecurity
  case trainingData
  case accountPrivacy
  case changePassword
  case twoFactor
  case sessions
  case coachAccess
}

/// What tapping the already-selected tab did, like the system tab bar: a tab
/// deep in a stack returns to its root; at the root it scrolls to the top.
enum TabReselection: Equatable {
  case poppedToRoot
  case scrolledToTop
  /// At the root and already at the top: nothing moves, so nothing is played.
  case alreadyAtTop
}

/// A place on the You screen that another part of the app asks to be shown.
enum YouFocus: Hashable {
  /// The "Share training with widgets" toggle, which a widget's consent prompt points to.
  case widgetSharing
}

@MainActor @Observable
final class TrainingNavigation {
  var selection: TrainingTab = .today
  /// Set before opening You; the screen scrolls there, then clears it.
  var youFocus: YouFocus?
  private(set) var collapsed = false
  /// The height of the floating tab bar (and the resume control above it),
  /// which every tab's screens keep clear at the bottom so their last rows
  /// scroll above the bar instead of ending under it.
  var barInset: CGFloat = 0
  /// True while the software keyboard is on screen. The bar and its clearance
  /// step aside, as the system tab bar stays behind the keyboard instead of
  /// riding above it and taking the space a search or a field needs.
  var keyboardVisible = false
  /// What a tab screen keeps clear at the bottom for the bar right now.
  var bottomClearance: CGFloat { keyboardVisible ? 0 : barInset }
  /// What each tab has pushed, bound to that tab's `NavigationStack`. Clearing
  /// a path returns the tab to its root.
  var paths: [TrainingTab: [TrainingRoute]] = [:]
  /// Counts the root scroll-to-top requests per tab; each tab's root scrolls on a change.
  private(set) var scrollToTopEvents: [TrainingTab: Int] = [:]
  @ObservationIgnored private var scroll = TabBarScrollState()
  /// Whether each tab's root screen rests at its top. Not observed: it changes
  /// on every scroll and only a re-tap reads it. Unknown (iOS 17, or before
  /// the screen first scrolls) counts as "not at the top".
  @ObservationIgnored private var rootAtTop: [TrainingTab: Bool] = [:]
  /// Entrance reveals already played on the tab screens, kept across rebuilt stacks.
  @ObservationIgnored let revealLedger = FormaRevealLedger()

  func measureBar(height: CGFloat) {
    guard height.isFinite, height > 0 else { return }
    let rounded = height.rounded(.up)
    if barInset != rounded { barInset = rounded }
  }

  func observe(offset: CGFloat, limit: CGFloat) {
    scroll.observe(offset: offset, limit: limit)
    if collapsed != scroll.collapsed { collapsed = scroll.collapsed }
  }

  /// Records where a tab's root screen is scrolled to.
  func observeRoot(_ tab: TrainingTab, offset: CGFloat) {
    guard offset.isFinite else { return }
    rootAtTop[tab] = offset <= 1
  }

  func expand() {
    scroll = TabBarScrollState()
    collapsed = false
  }

  func select(_ tab: TrainingTab) {
    selection = tab
    expand()
  }

  /// Returns every tab to its root, as when a different training space opens.
  func popAllToRoot() {
    paths = [:]
  }

  /// Handles a tap on the selected tab. A tab with screens pushed returns to
  /// its root; at the root it scrolls to the top, unless it is already there.
  @discardableResult
  func reselect(_ tab: TrainingTab) -> TabReselection {
    expand()
    if paths[tab]?.isEmpty == false {
      paths[tab] = []
      return .poppedToRoot
    }
    if rootAtTop[tab] == true { return .alreadyAtTop }
    scrollToTopEvents[tab, default: 0] += 1
    return .scrolledToTop
  }
}

/// The anchor a tab's first content carries, so re-tapping the tab can scroll there.
enum TabScrollAnchor {
  static let top = "forma.tab.top"
}

/// Feeds the tab's vertical scroll position to the bar. It follows position
/// alone: the scroll phase never left `idle` on device (iOS 26), so a filter
/// on "the person is dragging" stopped the bar from ever collapsing.
/// `TabBarScrollState` already ignores small moves and overscroll, and a
/// programmatic jump to the top only ever expands the bar.
private struct TrainingTabScrollObserver: ViewModifier {
  @Environment(TrainingNavigation.self) private var navigation
  /// Set on a tab's root screen, which also reports whether it is at its top.
  var tab: TrainingTab?

  @ViewBuilder
  func body(content: Content) -> some View {
    if #available(iOS 18.0, *) {
      content
        .onScrollGeometryChange(for: Position.self) { geometry in
          // `containerSize` and `bounds` exclude the insets (on Today, 640 pt
          // of an 812 pt screen), so a limit built from them counted the
          // insets twice: the end of the page was never reached and the
          // rubber-band settle read as scrolling back up, re-opening the bar.
          // `visibleRect` spans the whole viewport, insets included.
          Position(
            offset: geometry.contentOffset.y + geometry.contentInsets.top,
            limit: geometry.contentSize.height + geometry.contentInsets.top
              + geometry.contentInsets.bottom - geometry.visibleRect.height)
        } action: { _, position in
          navigation.observe(offset: position.offset, limit: position.limit)
          if let tab { navigation.observeRoot(tab, offset: position.offset) }
        }
    } else {
      content
    }
  }

  private struct Position: Equatable {
    let offset: CGFloat
    let limit: CGFloat
  }
}

/// Keeps a screen's scroll view clear of the floating bar: the content still
/// scrolls under the glass, but its last row can always scroll fully above it.
/// It sits on each scroll view, not on the tab's stack: a stack-level inset
/// never reached Today, which hides its navigation bar. On iOS 26 the space is
/// a `safeAreaBar`, so the scroll view softens content under the bar with its
/// scroll-edge effect, as it does under the system tab bar. While the keyboard
/// is up the bar is hidden and the space is released.
private struct TrainingBarClearance: ViewModifier {
  @Environment(TrainingNavigation.self) private var navigation

  @ViewBuilder
  func body(content: Content) -> some View {
    let spacer = Color.clear.frame(height: navigation.bottomClearance).accessibilityHidden(true)
    if #available(iOS 26.0, *) {
      content.safeAreaBar(edge: .bottom, spacing: 0) { spacer }
    } else {
      content.safeAreaInset(edge: .bottom, spacing: 0) { spacer }
    }
  }
}

private struct TrainingTabRoot: ViewModifier {
  @Environment(TrainingNavigation.self) private var navigation
  @Environment(\.formaMotion) private var motion
  let tab: TrainingTab

  func body(content: Content) -> some View {
    ScrollViewReader { proxy in
      content
        .modifier(TrainingTabScrollObserver(tab: tab))
        .modifier(TrainingBarClearance())
        .environment(\.formaRevealLedger, navigation.revealLedger)
        .onChange(of: navigation.scrollToTopEvents[tab, default: 0]) {
          withFormaAnimation(motion, FormaMotion.navigation) {
            proxy.scrollTo(TabScrollAnchor.top, anchor: .top)
          }
        }
    }
  }
}

/// The screens a tab can push. Every tab's stack registers the same set, so a
/// link can name its destination with a `TrainingRoute` from any tab.
private struct TrainingDestinations: ViewModifier {
  @Environment(AppModel.self) private var model

  func body(content: Content) -> some View {
    content.navigationDestination(for: TrainingRoute.self) { route in
      destination(route).modifier(TrainingBarClearance())
    }
  }

  @ViewBuilder private func destination(_ route: TrainingRoute) -> some View {
    switch route {
    case .routine(let id): RoutineDetailView(routineID: id)
    case .sessionCut(let id):
      if let routine = model.routines.first(where: { $0.id == id }) {
        SessionCutView(routine: routine)
      } else {
        ContentUnavailableView(
          "Routine unavailable", systemImage: "square.stack",
          description: Text("Choose a current routine in Plan."))
      }
    case .session(let id): SessionDetailView(sessionID: id)
    case .guide(let id):
      if let exercise = model.exercise(id) {
        GuideView(exercise: exercise)
      } else {
        ContentUnavailableView(
          "This exercise is unavailable", systemImage: "book",
          description: Text("Return to the exercise library to choose another."))
      }
    case .trainingDays: TrainingDaysView()
    case .exerciseLibrary: ExerciseLibraryView()
    case .privacy: NativePrivacyView()
    case .mediaCredits: MediaCreditsView()
    case .syncDetails: SyncDetailsView()
    case .accountProfile: AccountProfileView()
    case .accountSecurity: AccountSecurityView()
    case .trainingData: TrainingDataView()
    case .accountPrivacy: AccountPrivacyView()
    case .changePassword: ChangePasswordView()
    case .twoFactor: TwoFactorView()
    case .sessions: SessionsView()
    case .coachAccess: CoachAccessView()
    }
  }
}

extension View {
  /// Registers the screens a tab can push; put it on a stack's root view.
  func trainingDestinations() -> some View {
    modifier(TrainingDestinations())
  }

  /// Only primary tab scroll views drive the bar; editors stay still.
  func formaTabScrollObserver() -> some View {
    modifier(TrainingTabScrollObserver())
  }

  /// A tab's root screen: drives the bar like `formaTabScrollObserver`, and
  /// answers a re-tap of its tab. Put `.id(TabScrollAnchor.top)` on the first
  /// row or block of its scroll view.
  func formaTabRoot(_ tab: TrainingTab) -> some View {
    modifier(TrainingTabRoot(tab: tab))
  }
}

/// The scroll gesture can put the bar away only when the user can follow
/// it. A scanning cursor must always find its next tab in the same place.
struct TrainingBarLayout {
  static func isCompact(
    collapsed: Bool, motion: FormaMotionLevel, textSize: DynamicTypeSize,
    voiceOver: Bool, switchControl: Bool
  ) -> Bool {
    collapsed && motion.allowsSpatialMotion && !textSize.isAccessibilitySize
      && !voiceOver && !switchControl
  }
}

/// Keep the background of the controls quiet even over a bright Start
/// button. The short feather sits above the bar, outside its hit targets.
struct TrainingBarBackdrop: View {
  @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let opaque = ControlSurfaceAppearance.isOpaque(
      reduceTransparency: reduceTransparency, contrast: contrast)
    VStack(spacing: 0) {
      if !opaque {
        LinearGradient(
          colors: [FormaTheme.canvas.opacity(0), FormaTheme.canvas.opacity(0.94)],
          startPoint: .top, endPoint: .bottom
        ).frame(height: FormaSpacing.md)
      }
      FormaTheme.canvas.opacity(opaque ? 1 : 0.94)
    }
    .padding(.top, opaque ? 0 : -FormaSpacing.sm)
    .ignoresSafeArea(.container, edges: [.bottom, .horizontal])
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

struct TrainingTabBar: View {
  @Environment(AppModel.self) private var model
  @Environment(TrainingNavigation.self) private var navigation
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass
  @Namespace private var highlight
  @State private var selectionEvents: [TrainingTab: Int] = [:]
  let compact: Bool

  private var sideBySide: Bool { verticalSizeClass == .compact }
  private var tabHeight: CGFloat {
    if sideBySide { return 46 }
    return textSize.isAccessibilitySize ? 64 : 56
  }

  var body: some View {
    HStack(spacing: 0) {
      // Fold toward the middle. A trailing capsule landed directly on
      // switches and disclosure buttons in the You tab during a scroll.
      if compact { Spacer(minLength: 0) }
      Group {
        if compact {
          expandControl.transition(motion.transition(.opacity))
        } else {
          HStack(spacing: 0) {
            ForEach(TrainingTab.allCases, id: \.self) { tab in tabButton(tab) }
          }
          // Scope the travelling plate to the controls. Switching tabs
          // shouldn't animate an entire list of workout values underneath.
          .animation(motion.animation(FormaMotion.tabSelection), value: navigation.selection)
          .transition(motion.transition(.opacity))
        }
      }
      .padding(FormaSpacing.xxs)
      .formaControlSurface(.capsule)
      .background {
        if compact { Capsule().fill(FormaTheme.canvas.opacity(0.95)) }
      }
      if compact { Spacer(minLength: 0) }
    }
    // Keep the viewport stable during a drag to avoid scroll feedback.
    .frame(minHeight: tabHeight + 12)
    .buttonStyle(TrainingTabPress())
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Training tabs")
    .accessibilityAddTraits(compact ? [] : .isTabBar)
    .accessibilityIdentifier("training-tab-bar")
    .animation(motion.animation(FormaMotion.navigation), value: compact)
    .onChange(of: motion) { _, _ in navigation.expand() }
  }

  private var expandControl: some View {
    Button {
      withFormaAnimation(motion, FormaMotion.navigation) { navigation.expand() }
    } label: {
      HStack(spacing: FormaSpacing.xs) {
        TrainingTabGlyph(tab: navigation.selection, selected: true, trigger: 0, animated: false)
          .frame(width: 21, height: 21)
          .foregroundStyle(FormaTheme.ink)
          .frame(width: 38, height: 38)
          .background(FormaTheme.lime, in: Circle())
        Text(navigation.selection.title).font(.subheadline.weight(.semibold))
          .lineLimit(1).minimumScaleFactor(0.85)
        Image(systemName: "chevron.up").font(.caption.weight(.bold))
      }
      .formaControlForeground(.primary)
      .padding(.leading, FormaSpacing.xxs).padding(.trailing, FormaSpacing.md)
      .frame(minHeight: 46)
      .contentShape(Capsule())
    }
    .accessibilityLabel("Show all tabs")
    .accessibilityValue("\(navigation.selection.title) selected")
    .accessibilityIdentifier("expand-training-tabs")
  }

  private func tabButton(_ tab: TrainingTab) -> some View {
    let selected = navigation.selection == tab
    let layout =
      sideBySide
      ? AnyLayout(HStackLayout(spacing: FormaSpacing.xs))
      : AnyLayout(VStackLayout(spacing: 2))
    let glyphSize: CGFloat = sideBySide ? 21 : (textSize.isAccessibilitySize ? 26 : 24)
    return Button {
      guard navigation.selection != tab else {
        if navigation.reselect(tab) != .alreadyAtTop { model.haptic(.tabReturned) }
        return
      }
      model.haptic(.tabChanged)
      navigation.select(tab)
      if motion.allowsSpatialMotion { selectionEvents[tab, default: 0] &+= 1 }
    } label: {
      layout {
        TrainingTabGlyph(
          tab: tab, selected: selected, trigger: selectionEvents[tab, default: 0],
          animated: motion.allowsSpatialMotion
        )
        .frame(width: glyphSize, height: glyphSize)
        Text(tab.title)
          .font(.caption.weight(selected ? .bold : .semibold))
          .lineLimit(1)
          .minimumScaleFactor(0.65)
          .dynamicTypeSize(...DynamicTypeSize.accessibility1)
      }
      .accessibilityShowsLargeContentViewer {
        Label(tab.title, systemImage: selected ? tab.selectedSymbol : tab.symbol)
      }
      .foregroundStyle(selected ? FormaTheme.ink : FormaTheme.primary)
      .padding(.horizontal, FormaSpacing.xxs)
      .frame(minWidth: 0, maxWidth: .infinity, minHeight: tabHeight)
      .background {
        if selected {
          if motion.allowsSpatialMotion {
            TrainingSelectionPlate().matchedGeometryEffect(id: "selected-tab", in: highlight)
          } else {
            TrainingSelectionPlate().transition(motion.transition(.opacity))
          }
        }
      }
      .contentShape(Rectangle())
    }
    .accessibilityLabel(tab.title)
    .accessibilityAddTraits(selected ? [.isSelected] : [])
    .accessibilityIdentifier("tab-\(tab.rawValue)")
  }
}

private struct TrainingSelectionPlate: View {
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let increased = contrast == .increased
    Capsule()
      .fill(FormaTheme.lime)
      .overlay {
        if !increased {
          Capsule().fill(
            LinearGradient(
              colors: [.white.opacity(0.32), .clear, FormaTheme.ink.opacity(0.065)],
              startPoint: .topLeading, endPoint: .bottomTrailing))
        }
      }
      .overlay {
        Capsule().strokeBorder(
          scheme == .light ? FormaTheme.accent : Color.white.opacity(increased ? 1 : 0.45),
          lineWidth: increased ? 2 : 1)
      }
      .shadow(color: .black.opacity(increased ? 0 : 0.11), radius: 3, y: 2)
      .allowsHitTesting(false)
  }
}

private struct TrainingTabPress: ButtonStyle {
  @Environment(\.formaMotion) private var motion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .scaleEffect(configuration.isPressed && motion.allowsSpatialMotion ? 0.94 : 1)
      .opacity(configuration.isPressed ? 0.8 : 1)
      .animation(motion.animation(FormaMotion.press), value: configuration.isPressed)
  }
}
