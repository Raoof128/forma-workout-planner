import FORMACore
import ImageIO
import SwiftUI
import UIKit

/// The exercise library. Two roles, one screen:
///
/// - **Library** (`onSelect == nil`), pushed from Plan and You: browse and
///   search the selectable catalogue; a row opens its technique guide.
/// - **Picker**, pushed by the routine editor: tap rows to choose several
///   exercises, then Add hands them to `onSelect` in the order chosen and
///   returns to the routine. Nothing reaches the routine before Add, so
///   Cancel (shown while anything is chosen) leaves it untouched.
///
/// Search, ranking and filters run on `ExerciseLibraryIndex` (FORMACore),
/// built once per catalogue and kept between visits.
struct ExerciseLibraryView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.dismiss) private var dismiss

  /// Picker mode: called once per chosen exercise when the person taps Add;
  /// returns whether it was added (false once the routine is full).
  private let onSelect: ((Exercise) -> Bool)?
  /// Picker mode: false once the routine holds its 100 exercises.
  private let canAdd: () -> Bool
  /// Picker mode: how many more exercises the routine can take. Without it,
  /// `canAdd` decides: no limit while it is true, none at all once false.
  private let capacity: (() -> Int)?
  /// Picker mode: exercises the routine already has, marked on their rows.
  private let routineExerciseIDs: Set<String>
  /// Picker mode: told how many exercises are chosen whenever that changes,
  /// so the sheet holding the picker can refuse a swipe-down while any are.
  private let onChoicesChange: ((Int) -> Void)?

  @State private var query = ExerciseLibraryQuery()
  @State private var index: ExerciseLibraryIndex?
  @State private var results: [Exercise] = []
  @State private var recent: [Exercise] = []
  /// Picker mode: chosen exercise IDs, in the order they were chosen.
  @State private var picked: [String] = []
  @State private var guideExercise: Exercise?
  @State private var confirmingCancel = false
  @State private var reviewing = false

  init(
    onSelect: ((Exercise) -> Bool)? = nil, canAdd: @escaping () -> Bool = { true },
    capacity: (() -> Int)? = nil, routineExerciseIDs: Set<String> = [],
    onChoicesChange: ((Int) -> Void)? = nil
  ) {
    self.onSelect = onSelect
    self.canAdd = canAdd
    self.capacity = capacity
    self.routineExerciseIDs = routineExerciseIDs
    self.onChoicesChange = onChoicesChange
  }

  private var isPicker: Bool { onSelect != nil }

  private var usesLegacyPickerActions: Bool {
    if #available(iOS 17.1, *) { return false }
    return isPicker
  }

  /// Picker mode: how many more can be chosen now.
  private var room: Int {
    let total = capacity?() ?? (canAdd() ? Int.max : 0)
    return total == Int.max ? total : max(0, total - picked.count)
  }

  private var showsRecent: Bool { !query.hasText && !query.hasFilters && !recent.isEmpty }

  var body: some View {
    let chosen = Set(picked)
    let full = isPicker && room == 0
    List {
      if let index { filterSection(index) }
      if isPicker { reviewChoices }
      if showsRecent {
        Section {
          ForEach(recent) { exercise in row(exercise, chosen: chosen, full: full) }
        } header: {
          libraryHeading("Recent", count: recent.count)
        }
      }
      Section {
        if index != nil && results.isEmpty { emptyState }
        ForEach(results) { exercise in row(exercise, chosen: chosen, full: full) }
      } header: {
        resultsHeader
      }
    }
    .listSectionSpacing(FormaSpacing.sm)
    .searchable(
      text: $query.text, placement: .navigationBarDrawer(displayMode: .always),
      prompt: "Name, muscle or equipment"
    )
    // While searching, the picker's Add and Cancel stay in the bar: by
    // default iOS hides the navigation bar's buttons while the search field
    // is active, so a choice made in a search had no Add until search closed.
    .modifier(KeepsToolbarWhileSearching())
    .autocorrectionDisabled()
    .textInputAutocapitalization(.never)
    .scrollDismissesKeyboard(.immediately)
    // Typed queries never animate: moving rows under the keyboard while the
    // person is still typing is distracting. Filter taps animate only when
    // few rows move (`LibraryFilterMotion`).
    .onChange(of: query.text) { refresh(animated: false) }
    .safeAreaInset(edge: .top, spacing: 0) {
      if full { limitBanner }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if usesLegacyPickerActions { legacyPickerActions }
    }
    .accessibilityIdentifier(isPicker ? "exercise-picker" : "exercise-library")
    .navigationTitle(isPicker ? "Add exercises" : "Exercise library")
    .navigationBarTitleDisplayMode(.inline)
    // Once something is chosen, leaving is an explicit Cancel or Add: a back
    // swipe would drop the choices without a word.
    .navigationBarBackButtonHidden(!picked.isEmpty)
    // Nor may a swipe-down close the sheet around the picker. The editor also
    // hears the count (`onChoicesChange`) and asks before discarding.
    .interactiveDismissDisabled(!picked.isEmpty)
    .onChange(of: picked.count) { _, count in
      if count == 0 { reviewing = false }
      onChoicesChange?(count)
    }
    // A popover can omit the cancel action on compact iPhones. Keep both
    // paths visible and named, including with search and its keyboard open.
    .alert(
      picked.count == 1
        ? "Discard 1 chosen exercise?" : "Discard \(picked.count) chosen exercises?",
      isPresented: $confirmingCancel
    ) {
      Button("Discard choices", role: .destructive) {
        picked = []
        onChoicesChange?(0)
        dismiss()
      }
      Button("Keep choosing", role: .cancel) {}
    } message: {
      Text("Your routine won’t change.")
    }
    .toolbar { if isPicker && !usesLegacyPickerActions { pickerToolbar } }
    .navigationDestination(
      isPresented: Binding(get: { guideExercise != nil }, set: { if !$0 { guideExercise = nil } })
    ) {
      if let guideExercise {
        GuideView(exercise: guideExercise, matchSelection: matchSelection)
      }
    }
    .scrollContentBackground(.hidden)
    .background(FormaTheme.canvas)
    .task(id: model.catalog.count) { await prepare() }
  }

  private var matchSelection: MovementMatchSelection? {
    guard isPicker else { return nil }
    return MovementMatchSelection(
      chosenIDs: Set(picked), routineIDs: routineExerciseIDs, hasRoom: room > 0
    ) { option in
      guard let current = index?.exercise(id: option.id), current == option,
        !picked.contains(current.id), room > 0
      else { return }
      toggle(current)
      guideExercise = nil
    }
  }

  // MARK: Sections

  /// Keep the same space before and after the first choice, so the row
  /// under a finger never moves when the selection count changes.
  private var reviewChoices: some View {
    Section {
      Button {
        reviewing.toggle()
      } label: {
        HStack(spacing: FormaSpacing.sm) {
          Text("Review choices")
            .font(FormaDisplayFont.font(size: 23, relativeTo: .headline))
            .foregroundStyle(picked.isEmpty ? FormaTheme.heroDetail : Color.white)
            .multilineTextAlignment(.leading)
            .layoutPriority(1)
          Spacer(minLength: 0)
          if !textSize.isAccessibilitySize {
            // Preview only as many illustrations as fit beside the title.
            ViewThatFits(in: .horizontal) {
              HStack(spacing: -FormaSpacing.xxs) {
                ForEach(picked.prefix(3), id: \.self) { id in
                  ExerciseThumbnail(id: id, side: 32)
                }
              }
              .fixedSize()
              Color.clear.frame(width: 0, height: 0)
            }
          }
          Text(picked.count.formatted())
            .font(FormaFont.numeral(.title3))
            .foregroundStyle(picked.isEmpty ? FormaTheme.heroDetail : FormaTheme.lime)
            .fixedSize()
            .contentTransition(
              motion.allowsSpatialMotion ? .numericText(value: Double(picked.count)) : .opacity
            )
            .formaAnimation(FormaMotion.state, value: picked.count)
          Image(systemName: "chevron.down")
            .font(.subheadline.bold()).foregroundStyle(FormaTheme.heroDetail)
            .rotationEffect(.degrees(reviewing ? 180 : 0))
            .animation(motion.allowsSpatialMotion ? FormaMotion.state : nil, value: reviewing)
        }
        .frame(minHeight: 48).contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(picked.isEmpty)
      .listRowBackground(FormaTheme.heroInk)
      .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
      .accessibilityLabel("Review choices")
      .accessibilityValue("\(exerciseCount(picked.count)), \(reviewing ? "expanded" : "collapsed")")
      .accessibilityIdentifier("exercise-review-choices")
      if reviewing {
        ForEach(Array(picked.enumerated()), id: \.element) { position, id in
          if let exercise = index?.exercise(id: id) {
            Button {
              toggle(exercise)
            } label: {
              HStack(spacing: FormaSpacing.sm) {
                Text(String(format: "%02d", position + 1))
                  .font(FormaFont.numeral(.subheadline, weight: .semibold))
                Text(exercise.name).font(.headline).foregroundStyle(FormaTheme.primary)
                  .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "minus.circle").font(.title3)
              }
              .foregroundStyle(FormaTheme.accent)
              .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Remove \(exercise.name) from choices")
            .accessibilityValue("Choice \(position + 1) of \(picked.count)")
            .accessibilityIdentifier("exercise-choice-remove-\(id)")
          }
        }
      }
    }
  }

  private func libraryHeading(_ title: String, count: Int?) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.xs) {
      Text(title).font(FormaDisplayFont.font(size: 26, relativeTo: .title2))
        .foregroundStyle(FormaTheme.primary)
      if let count {
        Text(count.formatted())
          .font(FormaFont.numeral(.subheadline, weight: .semibold))
          .foregroundStyle(FormaTheme.secondary)
          .contentTransition(
            motion.allowsSpatialMotion ? .numericText(value: Double(count)) : .opacity)
      }
    }
    .textCase(nil)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  private var resultsHeader: some View {
    let stacked = textSize.isAccessibilitySize
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
    return layout {
      libraryHeading(
        query.hasText || query.hasFilters ? "Results" : "All exercises",
        count: index == nil ? nil : results.count
      )
      .accessibilityLabel(resultsTitle)
      if !stacked { Spacer(minLength: FormaSpacing.xs) }
      if query.hasFilters {
        Button {
          setFilters(muscles: [], equipment: [])
        } label: {
          Text("Clear filters").font(.subheadline).textCase(nil)
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier("exercise-filters-clear")
      }
    }
  }

  private var resultsTitle: String {
    guard query.hasText || query.hasFilters else {
      return index.map { "All exercises · \($0.exercises.count.formatted())" } ?? "All exercises"
    }
    return exerciseCount(results.count)
  }

  /// Two scrolling rows of toggle chips: muscle groups, then equipment. Any
  /// chosen chip in a row matches; both rows must match.
  private func filterSection(_ index: ExerciseLibraryIndex) -> some View {
    Section {
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        chipRow("Muscle filters") {
          ForEach(index.muscles, id: \.self) { muscle in
            FilterChip(title: muscle, isOn: query.muscles.contains(muscle)) {
              var muscles = query.muscles
              if muscles.remove(muscle) == nil { muscles.insert(muscle) }
              setFilters(muscles: muscles, equipment: query.equipment)
            }
            .accessibilityIdentifier("exercise-filter-muscle-\(muscle)")
          }
        }
        Divider().overlay(FormaTheme.line).padding(.horizontal, FormaSpacing.xxs)
          .accessibilityHidden(true)
        chipRow("Equipment filters") {
          ForEach(index.equipmentFamilies) { family in
            FilterChip(title: family.title, isOn: query.equipment.contains(family)) {
              var equipment = query.equipment
              if equipment.remove(family) == nil { equipment.insert(family) }
              setFilters(muscles: query.muscles, equipment: equipment)
            }
            .accessibilityIdentifier("exercise-filter-equipment-\(family.rawValue)")
          }
        }
      }
      .listRowInsets(EdgeInsets())
      .listRowBackground(Color.clear)
    }
  }

  private func chipRow<Chips: View>(_ label: String, @ViewBuilder chips: () -> Chips) -> some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: FormaSpacing.xs) { chips() }
        .padding(.horizontal, FormaSpacing.xxs)
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(label)
  }

  @ViewBuilder
  private var emptyState: some View {
    if query.hasText && !query.hasFilters {
      ContentUnavailableView.search(text: query.text)
    } else {
      ContentUnavailableView {
        Label(
          query.hasText
            ? "No exercises match this search and these filters"
            : "No exercises match these filters",
          systemImage: "line.3.horizontal.decrease.circle")
      } description: {
        Text("Try another muscle group or piece of equipment.")
      } actions: {
        Button("Clear filters") { setFilters(muscles: [], equipment: []) }
      }
    }
  }

  /// Pinned under the search field, so it is in view wherever the list is
  /// scrolled when the routine fills up.
  private var limitBanner: some View {
    Label {
      Text(
        picked.isEmpty
          ? "This routine has \(RoutineDraftRules.maxExercises) exercises. Remove one before adding another."
          : "That fills this routine's \(RoutineDraftRules.maxExercises) exercises. Deselect one to choose another."
      )
      .foregroundStyle(FormaTheme.primary)
    } icon: {
      Image(systemName: "exclamationmark.circle").foregroundStyle(FormaTheme.error)
    }
    .font(.footnote)
    .padding(.horizontal, FormaSpacing.md).padding(.vertical, FormaSpacing.sm)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(FormaTheme.surface)
    .overlay(alignment: .bottom) { Rectangle().fill(FormaTheme.line).frame(height: 1) }
    .accessibilityIdentifier("exercise-picker-full")
  }

  @ToolbarContentBuilder
  private var pickerToolbar: some ToolbarContent {
    if !picked.isEmpty {
      ToolbarItem(placement: .cancellationAction) { cancelChoices }
    }
    ToolbarItem(placement: .confirmationAction) { addChoices }
  }

  // On iOS 17.0 the system hides navigation items during search. A bottom
  // inset keeps the same actions above the keyboard without a second toolbar.
  private var legacyPickerActions: some View {
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: FormaSpacing.xs))
      : AnyLayout(HStackLayout(spacing: FormaSpacing.sm))
    return layout {
      if !picked.isEmpty {
        cancelChoices.buttonStyle(.bordered)
      }
      addChoices
    }
    .controlSize(.large)
    .padding(.horizontal, FormaSpacing.md)
    .padding(.vertical, FormaSpacing.sm)
    .frame(maxWidth: .infinity)
    .background(FormaTheme.surface)
    .overlay(alignment: .top) { Rectangle().fill(FormaTheme.line).frame(height: 1) }
  }

  private var cancelChoices: some View {
    Button("Cancel") { confirmingCancel = true }
      .accessibilityHint("Asks before returning to the routine without the chosen exercises.")
      .accessibilityIdentifier("exercise-picker-cancel")
  }

  private var addChoices: some View {
    Button(picked.isEmpty ? "Add" : "Add \(picked.count)") { commit() }
      .modifier(ProminentConfirmation())
      .disabled(picked.isEmpty)
      .accessibilityLabel(picked.isEmpty ? "Add" : "Add \(exerciseCount(picked.count))")
      // Voice Control matches what is on screen ("Add 3") as well as the label.
      .accessibilityInputLabels(picked.isEmpty ? ["Add"] : ["Add \(picked.count)", "Add"])
      .accessibilityHint(picked.isEmpty ? "Choose exercises to add first." : "")
      .accessibilityIdentifier("exercise-picker-add")
  }

  // MARK: Rows

  @ViewBuilder
  private func row(_ exercise: Exercise, chosen: Set<String>, full: Bool) -> some View {
    if isPicker {
      pickerRow(exercise, isChosen: chosen.contains(exercise.id), full: full)
    } else {
      // One element, named in full: "·" is not read as a pause.
      NavigationLink(value: TrainingRoute.guide(exercise.id)) {
        ExerciseLibraryRow(exercise: exercise)
      }
      .accessibilityLabel(Self.spokenName(exercise))
      .accessibilityInputLabels([exercise.name, Self.spokenName(exercise)])
      .accessibilityHint("Opens its technique guide.")
      .accessibilityIdentifier("exercise-row-\(exercise.id)")
    }
  }

  /// The row toggles the exercise; the trailing ⓘ opens its guide. Two
  /// elements, each named, so Voice Control can reach both by name: the
  /// toggle (name, muscle, equipment, Selected, "Already in this routine",
  /// with the guide also as a VoiceOver action) and the guide button.
  private func pickerRow(_ exercise: Exercise, isChosen: Bool, full: Bool) -> some View {
    let inRoutine = routineExerciseIDs.contains(exercise.id)
    let stacked = textSize.isAccessibilitySize
    let layout =
      stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
      : AnyLayout(HStackLayout(alignment: .center, spacing: FormaSpacing.xxs))
    return layout {
      Button {
        toggle(exercise)
      } label: {
        HStack(spacing: FormaSpacing.sm) {
          SelectionMark(isOn: isChosen, dimmed: full && !isChosen)
          ExerciseLibraryRow(exercise: exercise, inRoutine: inRoutine, chosen: isChosen)
          Spacer(minLength: 0)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
      }
      .buttonStyle(.borderless)
      .accessibilityLabel(Self.spokenName(exercise))
      .accessibilityInputLabels([exercise.name, Self.spokenName(exercise)])
      .accessibilityValue(inRoutine ? "Already in this routine" : "")
      .accessibilityAddTraits(isChosen ? .isSelected : [])
      .accessibilityHint(
        isChosen
          ? "Removes it from your choices."
          : full ? "This routine is full." : "Chooses it for this routine."
      )
      .accessibilityAction(named: "Technique guide") { guideExercise = exercise }
      .accessibilityIdentifier("exercise-row-\(exercise.id)")
      Button {
        guideExercise = exercise
      } label: {
        if stacked {
          Label("Technique guide", systemImage: "info.circle")
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        } else {
          Image(systemName: "info.circle").font(.title3)
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
      }
      .buttonStyle(.borderless)
      .foregroundStyle(FormaTheme.accent)
      .accessibilityLabel("Technique guide for \(exercise.name)")
      // Voice Control: the visible "Technique guide" when stacked, and names
      // that say which exercise.
      .accessibilityInputLabels(
        stacked
          ? ["Technique guide", "Guide for \(exercise.name)", "Info \(exercise.name)"]
          : ["Guide for \(exercise.name)", "Info \(exercise.name)"]
      )
      .accessibilityIdentifier("exercise-guide-\(exercise.id)")
    }
  }

  static func spokenName(_ exercise: Exercise) -> String {
    "\(exercise.name), \(exercise.muscle), \(exercise.equipment)"
  }

  // MARK: Actions

  private func prepare() async {
    let catalog = model.catalog
    let built: ExerciseLibraryIndex
    // `==` on the same array storage returns at once; a reloaded catalogue,
    // even one of the same size, rebuilds.
    if let cached = ExerciseLibraryIndexCache.entry, cached.catalog == catalog {
      built = cached.index
    } else {
      // Folding 1,411 names is quick, but the first frame should not wait on it.
      built = await Task.detached(priority: .userInitiated) {
        ExerciseLibraryIndex(catalog: catalog)
      }.value
      ExerciseLibraryIndexCache.entry = (catalog, built)
    }
    if Task.isCancelled { return }
    index = built
    recent = built.recent(history: model.history, routines: model.routines)
    refresh(animated: false)
  }

  private func refresh(animated: Bool) {
    guard let index else { return }
    let next = index.results(for: query)
    // List animates its own row positions even with a fade timing curve.
    // Only the chip itself should cross-fade under Reduce Motion.
    if animated && motion.allowsSpatialMotion
      && LibraryFilterMotion.animates(from: results.map(\.id), to: next.map(\.id))
    {
      withFormaAnimation(motion, FormaMotion.reveal) { results = next }
    } else {
      results = next
    }
  }

  private func setFilters(muscles: Set<String>, equipment: Set<EquipmentFamily>) {
    guard muscles != query.muscles || equipment != query.equipment else { return }
    query.muscles = muscles
    query.equipment = equipment
    refresh(animated: true)
    model.haptic(.selected)
    AccessibilityNotification.Announcement(exerciseCount(results.count)).post()
  }

  private func toggle(_ exercise: Exercise) {
    if let position = picked.firstIndex(of: exercise.id) {
      picked.remove(at: position)
      model.haptic(.selected)
      AccessibilityNotification.Announcement(
        "\(exercise.name) removed. \(pickedSummary)"
      ).post()
    } else if room > 0 {
      picked.append(exercise.id)
      model.haptic(.selected)
      AccessibilityNotification.Announcement("\(exercise.name) chosen. \(pickedSummary)").post()
    } else {
      // Refused, and the pinned banner says why.
      model.haptic(.warning)
      AccessibilityNotification.Announcement(
        "This routine can't take more than \(RoutineDraftRules.maxExercises) exercises."
      ).post()
    }
  }

  private var pickedSummary: String {
    picked.isEmpty ? "Nothing chosen." : "\(exerciseCount(picked.count)) to add."
  }

  /// Hands the chosen exercises to the routine in the order chosen. Stops at
  /// the first one the routine refuses and keeps the rest chosen, on screen.
  private func commit() {
    guard let onSelect, !picked.isEmpty else { return }
    // Only selectable exercises can be chosen, so every ID resolves.
    picked.removeAll { index?.exercise(id: $0) == nil }
    var added = 0
    for id in picked {
      guard let exercise = index?.exercise(id: id), onSelect(exercise) else { break }
      added += 1
    }
    if added > 0 { model.haptic(.added) }
    guard added == picked.count else {
      picked.removeFirst(added)
      if added == 0 { model.haptic(.warning) }
      AccessibilityNotification.Announcement(
        "Added \(exerciseCount(added)). This routine is full; the rest were not added."
      ).post()
      return
    }
    let message = "Added \(exerciseCount(added))."
    picked = []
    onChoicesChange?(0)
    dismiss()
    // After the pop, so the screen change does not swallow it.
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(600))
      AccessibilityNotification.Announcement(message).post()
    }
  }
}

/// Kept between visits, with the catalogue it was built from: the catalogue
/// only changes on relaunch or a resource reload.
@MainActor
private enum ExerciseLibraryIndexCache {
  static var entry: (catalog: [Exercise], index: ExerciseLibraryIndex)?
}

/// One exercise: its illustration, name, and muscle · equipment. Above the
/// accessibility text sizes the picture is dropped so the name keeps the row.
struct ExerciseLibraryRow: View {
  @Environment(\.dynamicTypeSize) private var textSize
  let exercise: Exercise
  var inRoutine = false
  var chosen = false

  var body: some View {
    HStack(spacing: FormaSpacing.sm) {
      if !textSize.isAccessibilitySize {
        ExerciseThumbnail(id: exercise.id, chosen: chosen)
      }
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        Text(exercise.name)
          .font(
            textSize.isAccessibilitySize
              ? .headline : FormaDisplayFont.font(size: 22, relativeTo: .headline)
          )
          .foregroundStyle(FormaTheme.primary)
          .multilineTextAlignment(.leading)
        Text("\(exercise.muscle) · \(exercise.equipment)").font(.subheadline)
          .foregroundStyle(FormaTheme.secondary)
          .multilineTextAlignment(.leading)
        if inRoutine {
          Label("In this routine", systemImage: "checkmark.seal.fill")
            .font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.accent)
        }
      }
    }
    .padding(.vertical, 4)
  }
}

/// Keeps the navigation bar's buttons in view while search is active
/// (`searchPresentationToolbarBehavior`, iOS 17.1 and later).
private struct KeepsToolbarWhileSearching: ViewModifier {
  func body(content: Content) -> some View {
    if #available(iOS 17.1, *) {
      content.searchPresentationToolbarBehavior(.avoidHidingContent)
    } else {
      content
    }
  }
}

/// A capsule filter that is on or off; read as a toggle button.
private struct FilterChip: View {
  @Environment(\.formaMotion) private var motion
  @Environment(\.colorSchemeContrast) private var contrast
  @ScaledMetric(relativeTo: .subheadline) private var inset: CGFloat = 16
  let title: String
  let isOn: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      // Reserve the check in the inset. Changing a filter should never
      // change its width or slide any neighbouring chip under a finger.
      Text(title).font(.subheadline.weight(.medium)).lineLimit(1)
        .foregroundStyle(isOn ? Color.white : FormaTheme.primary)
        .padding(.horizontal, inset)
        .frame(minHeight: 36)
        .overlay(alignment: .leading) {
          Image(systemName: "checkmark")
            .font(.system(size: inset * 0.63, weight: .black))
            .foregroundStyle(FormaTheme.lime)
            .frame(width: inset)
            .opacity(isOn ? 1 : 0)
            .scaleEffect(!isOn && motion.allowsSpatialMotion ? 0.6 : 1)
            .accessibilityHidden(true)
        }
        .background(isOn ? FormaTheme.heroInk : FormaTheme.surface, in: Capsule())
        .overlay {
          Capsule().strokeBorder(FormaTheme.boundary, lineWidth: contrast == .increased ? 2 : 1)
        }
        .formaAnimation(FormaMotion.state, value: isOn)
        .padding(.vertical, FormaSpacing.xxs)
        .contentShape(Rectangle())
    }
    .buttonStyle(PressableCardStyle())
    .accessibilityLabel(title)
    .accessibilityAddTraits(.isToggle)
    .accessibilityValue(isOn ? "On" : "Off")
  }
}

/// The fill settles inside a fixed ring. Neither state changes the row width.
private struct SelectionMark: View {
  @Environment(\.formaMotion) private var motion
  @Environment(\.colorSchemeContrast) private var contrast
  @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 23
  let isOn: Bool
  let dimmed: Bool

  var body: some View {
    ZStack {
      Circle().strokeBorder(FormaTheme.boundary, lineWidth: contrast == .increased ? 2 : 1.5)
      Circle().fill(FormaTheme.accent)
        .overlay {
          Image(systemName: "checkmark")
            .font(.system(size: size * 0.55, weight: .black))
            .foregroundStyle(FormaTheme.surface)
        }
        .opacity(isOn ? 1 : 0)
        .scaleEffect(!isOn && motion.allowsSpatialMotion ? 0.58 : 1)
    }
    .frame(width: size, height: size)
    .opacity(dimmed ? 0.5 : 1)
    .formaAnimation(FormaMotion.state, value: isOn)
    .accessibilityHidden(true)
  }
}

/// A small square of the exercise's illustration, cut from its sheet off the
/// main thread. Rows only ask for it while on screen.
struct ExerciseThumbnail: View {
  @Environment(\.formaMotion) private var motion
  let id: String
  var side: CGFloat = 60
  var chosen = false
  @State private var loaded: (id: String, image: UIImage?)?

  var body: some View {
    let image = loaded?.id == id ? loaded?.image : ExerciseThumbnailCache.cached(id)
    let frame = RoundedRectangle(cornerRadius: min(FormaRadius.field, side / 4), style: .continuous)
    ZStack {
      // Preserve the complete movement on its original white background.
      frame.fill(Color.white)
      if let image {
        Image(uiImage: image).resizable().scaledToFit().padding(2)
          .transition(motion.transition(.opacity))
      } else if loaded?.id == id {
        Image(systemName: "figure.strengthtraining.traditional")
          .font(.title3).foregroundStyle(Color.black.opacity(0.45))
      }
    }
    .frame(width: side, height: side)
    .clipShape(frame)
    .overlay {
      frame.strokeBorder(chosen ? FormaTheme.accent : FormaTheme.line, lineWidth: chosen ? 2 : 1)
        .formaAnimation(FormaMotion.state, value: chosen)
    }
    .accessibilityIgnoresInvertColors()
    .accessibilityHidden(true)
    .task(id: id) {
      if let cached = ExerciseThumbnailCache.cached(id) {
        // Held here too, in case the cache lets it go while the row is on screen.
        loaded = (id, cached)
        return
      }
      let image = await ExerciseThumbnailCache.load(id)
      if Task.isCancelled { return }
      withFormaAnimation(motion, FormaMotion.fade) { loaded = (id, image) }
    }
  }
}

/// Thumbnails by exercise ID. Bounded: 1,411 of them would not all fit.
@MainActor
enum ExerciseThumbnailCache {
  /// Longest side in pixels: a 60 pt square on a 3× screen.
  static let maxPixel: CGFloat = 180

  private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 240
    cache.totalCostLimit = 24 * 1_024 * 1_024
    return cache
  }()

  static func cached(_ id: String) -> UIImage? { cache.object(forKey: id as NSString) }

  static func load(_ id: String) async -> UIImage? {
    if let image = cached(id) { return image }
    let library = ExerciseMediaLibrary.shared
    guard let illustration = library.images[id] else { return nil }
    let sheet = library.sheets[illustration.sheet]
    let image = await ExerciseThumbnailRenderer.shared.thumbnail(
      sheet: illustration.sheet,
      catalogueSize: sheet.map { CGSize(width: $0.width, height: $0.height) },
      cell: CGRect(
        x: illustration.x, y: illustration.y, width: illustration.width,
        height: illustration.height),
      maxPixel: maxPixel)
    if let image {
      let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
      cache.setObject(image, forKey: id as NSString, cost: cost)
    }
    return image
  }
}

/// Decodes sheets at half size and keeps the last few, so the neighbouring
/// rows cut from the same sheet cost one decode between them. One request at
/// a time; a row that has scrolled away is skipped before any work.
actor ExerciseThumbnailRenderer {
  static let shared = ExerciseThumbnailRenderer()

  private var sheets: [(name: String, image: CGImage)] = []
  private static let keptSheets = 3
  /// Half the 1536 × 1024 sheet: each cell still has more pixels than a thumbnail needs.
  private static let sheetPixels = 768

  func thumbnail(sheet name: String, catalogueSize: CGSize?, cell: CGRect, maxPixel: CGFloat)
    -> UIImage?
  {
    if Task.isCancelled { return nil }
    guard let sheet = decodedSheet(name) else { return nil }
    let decoded = CGSize(width: sheet.width, height: sheet.height)
    let scaleX = decoded.width / max(1, catalogueSize?.width ?? decoded.width)
    let scaleY = decoded.height / max(1, catalogueSize?.height ?? decoded.height)
    let rect = CGRect(
      x: cell.minX * scaleX, y: cell.minY * scaleY, width: cell.width * scaleX,
      height: cell.height * scaleY
    ).integral.intersection(CGRect(origin: .zero, size: decoded))
    guard !rect.isEmpty, let crop = sheet.cropping(to: rect) else { return nil }
    let fit = min(1, maxPixel / max(rect.width, rect.height))
    let width = max(1, Int((rect.width * fit).rounded()))
    let height = max(1, Int((rect.height * fit).rounded()))
    // Redrawn small into its own buffer, so the thumbnail never keeps the sheet.
    guard
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    context.interpolationQuality = .high
    context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage().map { UIImage(cgImage: $0, scale: 1, orientation: .up) }
  }

  private func decodedSheet(_ name: String) -> CGImage? {
    if let position = sheets.firstIndex(where: { $0.name == name }) {
      let entry = sheets.remove(at: position)
      sheets.append(entry)
      return entry.image
    }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: Self.sheetPixels,
    ]
    guard let url = ExerciseMediaLibrary.url(name, "heic", in: "sheets"),
      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    sheets.append((name, image))
    if sheets.count > Self.keptSheets { sheets.removeFirst() }
    return image
  }
}
