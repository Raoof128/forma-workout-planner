import FORMACore
import SwiftUI

/// "1,411 exercises": grouped digits and one noun for the catalogue everywhere
/// on this tab and in the exercise library (`countPhrase` does not group).
func exerciseCount(_ count: Int) -> String {
  count == 1 ? "1 exercise" : "\(count.formatted()) exercises"
}

struct PlanView: View {
  @Environment(AppModel.self) private var model
  @State private var creating = false
  @State private var editing: Routine?
  @State private var pendingDelete: Routine?
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass
  private var showsHeader: Bool { !textSize.isAccessibilitySize && verticalSizeClass != .compact }

  var body: some View {
    // `routines` filters the workspace on every read; read it once per render.
    let routines = model.routines
    let full = (model.workspace?.routines.count ?? 0) >= RoutineDraftRules.maxRoutines
    List {
      routineSection(routines, full: full)
      Section {
        ExerciseLibraryLink()
        NavigationLink(value: TrainingRoute.trainingDays) {
          Label {
            Text("Training days").font(.headline)
          } icon: {
            Image(systemName: "calendar").foregroundStyle(FormaTheme.accent).frame(width: 32)
          }
          .padding(.vertical, FormaSpacing.xs)
        }
      }
    }
    .scrollContentBackground(.hidden)
    .contentMargins(.top, FormaSpacing.sm, for: .scrollContent)
    .formaTabRoot(.plan)
    .background(FormaTheme.canvas)
    .navigationTitle("Plan")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(isPresented: $creating) {
      NavigationStack { RoutineEditorView(routine: nil) }.protectWidgetNavigation()
    }
    .sheet(item: $editing) { routine in
      NavigationStack { RoutineEditorView(routine: routine) }.protectWidgetNavigation()
    }
    .confirmationDialog(
      "Delete this routine?",
      isPresented: Binding(
        get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
      titleVisibility: .visible, presenting: pendingDelete
    ) { routine in
      Button("Delete routine", role: .destructive) { delete(routine) }
    } message: { _ in
      Text("This removes the plan only. Active and completed workouts will be kept.")
    }
  }

  private func routineSection(_ routines: [Routine], full: Bool) -> some View {
    let ids = routines.map(\.id)
    return Section {
      // Keep the heading in the same section as the rows, so the first
      // routine follows it directly even on a compact phone.
      if showsHeader {
        HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.sm) {
          Text("Your routines")
            .font(FormaDisplayFont.font(size: 46, relativeTo: .largeTitle))
            .tracking(-0.5).foregroundStyle(FormaTheme.primary)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          Text(String(format: "%02d", routines.count))
            .font(FormaFont.numeral(.title3, weight: .semibold))
            .foregroundStyle(FormaTheme.accent)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(countPhrase(routines.count, "routine"))
        .accessibilityAddTraits(.isHeader)
        .padding(.bottom, FormaSpacing.xs)
        .id(TabScrollAnchor.top)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
      }
      if routines.isEmpty {
        ContentUnavailableView {
          Label("No routines yet", systemImage: "square.stack")
        } description: {
          Text("Choose exercises and set targets for each session you train.")
        } actions: {
          createButton(full: full)
        }
      } else {
        ForEach(Array(routines.enumerated()), id: \.element.id) { position, routine in
          routineRow(routine, position: position, ids: ids, full: full)
        }
        .onMove { source, destination in
          var reordered = ids
          reordered.move(fromOffsets: source, toOffset: destination)
          Task { await reorder(reordered, from: ids) }
        }
        createButton(full: full)
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets())
      }
    } header: {
      if !showsHeader {
        Text("Routines · \(routines.count)").id(TabScrollAnchor.top)
      }
    } footer: {
      if full {
        Text("You can keep up to 200 routines. Delete one before adding another.")
      } else {
        Text("Starter loads are examples. Change them to a load you can control.")
      }
    }
  }

  /// Edit, duplicate, move and delete where the list is (HIG Lists and tables),
  /// not three screens down. Delete always confirms: there is no undo.
  private func routineRow(_ routine: Routine, position: Int, ids: [String], full: Bool)
    -> some View
  {
    NavigationLink(value: TrainingRoute.routine(routine.id)) {
      RoutinePlanRow(routine: routine, number: position + 1)
    }
    .listRowBackground(Color.clear)
    .listRowInsets(EdgeInsets())
    .listRowSeparatorTint(FormaTheme.line)
    .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      // No destructive role: that role removes the row before the confirmation.
      Button("Delete", systemImage: "trash") { pendingDelete = routine }
        .tint(FormaTheme.error)
    }
    .contextMenu {
      Button("Edit", systemImage: "pencil") { editing = routine }
      Button("Duplicate", systemImage: "plus.square.on.square") {
        Task { await duplicate(routine) }
      }
      .disabled(full)
      if position > 0 {
        Button("Move up", systemImage: "arrow.up") {
          Task { await move(position, by: -1, in: ids) }
        }
      }
      if position < ids.count - 1 {
        Button("Move down", systemImage: "arrow.down") {
          Task { await move(position, by: 1, in: ids) }
        }
      }
      Divider()
      Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = routine }
    }
    .accessibilityActions {
      Button("Edit") { editing = routine }
      if !full {
        Button("Duplicate") { Task { await duplicate(routine) } }
      }
      if position > 0 {
        Button("Move up") { Task { await move(position, by: -1, in: ids) } }
      }
      if position < ids.count - 1 {
        Button("Move down") { Task { await move(position, by: 1, in: ids) } }
      }
    }
  }

  private func createButton(full: Bool) -> some View {
    Button {
      creating = true
    } label: {
      Label("Create a routine", systemImage: "plus")
        .font(.headline).frame(minHeight: 48)
    }
    .disabled(model.busy || full)
    .accessibilityIdentifier("create-routine")
  }

  private func delete(_ routine: Routine) {
    Task {
      await model.commit { workspace in
        try RoutineDraftRules.delete(routine, from: &workspace.routines)
      }
    }
  }

  private func duplicate(_ routine: Routine) async {
    let copy = RoutineDraftRules.duplicate(routine)
    let saved = await model.commit { workspace in
      guard workspace.routines.first(where: { $0.id == routine.id }) == routine else {
        throw AppFailure("This routine changed. Reopen it before duplicating.")
      }
      guard workspace.routines.count < RoutineDraftRules.maxRoutines else {
        throw AppFailure("Your workspace already has 200 routines.")
      }
      workspace.routines.append(copy)
    }
    if saved { AccessibilityNotification.Announcement("Duplicated as \(copy.name)").post() }
  }

  private func move(_ position: Int, by offset: Int, in ids: [String]) async {
    let target = position + offset
    guard ids.indices.contains(position), ids.indices.contains(target) else { return }
    var reordered = ids
    reordered.swapAt(position, target)
    await reorder(reordered, from: ids)
  }

  /// Same contract as the web's `reorderRoutines`: the workspace order is the
  /// order every client shows, and archived routines keep their slots.
  private func reorder(_ ids: [String], from original: [String]) async {
    await model.commit { workspace in
      let current = workspace.routines.filter { $0.archivedAt == nil }.map(\.id)
      guard current == original,
        let next = RoutineDraftRules.reorder(workspace.routines, visibleIDs: ids)
      else {
        throw AppFailure("Your routines changed. Try moving it again.")
      }
      workspace.routines = next
    }
  }
}

/// Own view so the catalogue count is recomputed only when the catalogue
/// changes, not on every workspace commit that re-renders `PlanView`.
private struct ExerciseLibraryLink: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    // Lazy count: no 1,700-element array copy just to read `count`.
    let movementCount = model.catalog.lazy.filter(\.selectable).count
    NavigationLink(value: TrainingRoute.exerciseLibrary) {
      Label {
        VStack(alignment: .leading, spacing: 4) {
          Text("Exercise library").font(.headline)
          Text("\(exerciseCount(movementCount)), each with a technique guide.")
            .font(.footnote).foregroundStyle(FormaTheme.secondary)
        }
      } icon: {
        Image(systemName: "figure.strengthtraining.traditional")
          .foregroundStyle(FormaTheme.accent).frame(width: 32)
      }
      .padding(.vertical, 8)
    }
  }
}

/// Press feedback for tappable cards and rows outside a List (a List row keeps
/// the system highlight): a 0.98 scale at full motion, opacity alone at minimal
/// and off. Leaves the label's own colours and layout alone, unlike `.plain`
/// which gives no feedback at all.
struct PressableCardStyle: ButtonStyle {
  @Environment(\.formaMotion) private var motion
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .opacity(configuration.isPressed ? 0.85 : 1)
      .scaleEffect(configuration.isPressed && motion.allowsSpatialMotion ? 0.98 : 1)
      .animation(motion.animation(FormaMotion.press), value: configuration.isPressed)
  }
}

/// Keep the art separate from the title so the photograph can change without
/// affecting text contrast. Both screens use the saved image index.
private struct RoutineStudioArt: View {
  let index: Int
  let width: CGFloat

  var body: some View {
    Color.clear
      .overlay {
        Image(StudioCover(index: index).asset).resizable().scaledToFill()
          .accessibilityIgnoresInvertColors()
      }
      // Keep both rims of the upper-body dumbbell inside the crop.
      .frame(width: width, height: (width * 0.7).rounded())
      .clipShape(RoundedRectangle(cornerRadius: FormaRadius.field))
      .accessibilityHidden(true)
  }
}

private struct RoutinePlanRow: View {
  @Environment(\.dynamicTypeSize) private var textSize
  let routine: Routine
  let number: Int

  var body: some View {
    let counts = RoutineBlueprint.setCounts(for: routine)
    let width: CGFloat = textSize >= .xLarge ? 96 : 120
    HStack(spacing: FormaSpacing.md) {
      if textSize < .xxxLarge {
        RoutineStudioArt(index: routine.image, width: width)
      }
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.xs) {
          Text(String(format: "%02d", number))
            .font(FormaFont.numeral(.caption, weight: .bold))
            .foregroundStyle(FormaTheme.accent)
            .accessibilityLabel("Routine \(number)")
          Spacer(minLength: 0)
          Text("\(routine.minutes) min")
            .font(FormaFont.numeral(.caption, weight: .medium))
            .foregroundStyle(FormaTheme.secondary)
            .accessibilityLabel(countPhrase(routine.minutes, "minute"))
        }
        Text(routine.name)
          .font(FormaDisplayFont.font(size: 26, relativeTo: .title3))
          .fixedSize(horizontal: false, vertical: true)
          .foregroundStyle(FormaTheme.primary)
        Text("\(countPhrase(counts.reduce(0, +), "set")) · \(exerciseCount(counts.count))")
          .font(.footnote.monospacedDigit()).foregroundStyle(FormaTheme.secondary)
        SetMap(counts: counts, completed: Array(repeating: 0, count: counts.count), onDark: false)
          .frame(height: FormaSpacing.sm).padding(.top, FormaSpacing.xxs)
      }
    }
    .padding(.vertical, FormaSpacing.md)
  }
}

struct RoutineDetailView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.verticalSizeClass) private var verticalSizeClass
  private let routineID: String
  @State private var editing: Routine?
  @State private var pendingDelete: Routine?
  /// True from a confirmed delete until the pop, so the screen does not flash
  /// the unavailable state in between.
  @State private var removing = false
  /// True while `requestStart` waits on the Watch check or the first save, so
  /// the tap is acknowledged at once.
  @State private var starting = false
  private var current: Routine? {
    model.workspace?.routines.first { $0.id == routineID && $0.archivedAt == nil }
  }

  init(routine: Routine) {
    routineID = routine.id
  }

  init(routineID: String) {
    self.routineID = routineID
  }

  var body: some View {
    let current = self.current
    Group {
      if let current {
        let blueprint = RoutineBlueprint(routine: current, exercise: model.exercise)
        List {
          Section {
            header(current, blueprint: blueprint)
              .padding(.vertical, FormaSpacing.xs)
              .listRowBackground(Color.clear)
              .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
              .listRowSeparator(.hidden)
            // Keep Start separate from the map and the one-session adjustment.
            startButton(current)
              .listRowBackground(Color.clear)
              .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
              .listRowSeparator(.hidden)
            if model.workspace?.active == nil {
              NavigationLink(value: TrainingRoute.sessionCut(current.id)) {
                Label("Session Cut", systemImage: "slider.horizontal.3")
                  .font(.headline)
                  .frame(minHeight: 44)
              }
              .accessibilityHint("Adjust the time and equipment for just this workout.")
              .accessibilityIdentifier("routine-session-cut")
              .disabled(model.busy || starting)
            }
          } footer: {
            if model.workspace?.active == nil {
              Text("Adjust for time or equipment without changing your routine.")
            }
          }
          Section {
            if !blueprint.equipment.isEmpty {
              Text(blueprint.equipment.joined(separator: " · "))
                .fixedSize(horizontal: false, vertical: true)
            }
            if blueprint.unknownEquipmentCount > 0 {
              Text("Equipment unknown for \(exerciseCount(blueprint.unknownEquipmentCount)).")
                .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            }
          } header: {
            Text("Equipment")
          } footer: {
            if !current.description.isEmpty {
              Text(current.description)
            }
          }
          Section {
            ForEach(Array(current.exercises.enumerated()), id: \.element.id) { index, entry in
              exerciseRow(index: index, entry: entry, blueprint: blueprint)
            }
          } header: {
            Text(
              blueprint.supersetCount == 0
                ? "Exercise by exercise"
                : "Exercise by exercise · \(countPhrase(blueprint.supersetCount, "superset"))")
          }
          Section {
            Button("Edit routine") { editing = current }.frame(minHeight: 44)
              .accessibilityIdentifier("edit-routine")
            Button("Delete routine", role: .destructive) { pendingDelete = current }
              .frame(minHeight: 44).disabled(model.busy)
          } footer: {
            Text(
              "Editing or deleting a routine leaves your active workout and completed history intact."
            )
          }
        }
      } else if removing {
        Color.clear
      } else {
        ContentUnavailableView(
          "This routine is unavailable", systemImage: "square.stack",
          description: Text("Your completed workouts are still in Progress."))
      }
    }
    .scrollContentBackground(.hidden)
    .background(FormaTheme.canvas)
    .navigationTitle(current?.name ?? "Routine")
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $editing) { routine in
      NavigationStack { RoutineEditorView(routine: routine) }.protectWidgetNavigation()
    }
    .confirmationDialog(
      "Delete this routine?",
      isPresented: Binding(
        get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
      titleVisibility: .visible, presenting: pendingDelete
    ) { routine in
      Button("Delete routine", role: .destructive) {
        removing = true
        Task {
          let saved = await model.commit { workspace in
            try RoutineDraftRules.delete(routine, from: &workspace.routines)
          }
          if saved {
            dismiss()
          } else {
            removing = false
          }
        }
      }
    } message: { _ in
      Text("This removes the plan only. Active and completed workouts will be kept.")
    }
  }

  private func header(_ current: Routine, blueprint: RoutineBlueprint) -> some View {
    let shape = RoundedRectangle(cornerRadius: FormaRadius.hero)
    let showArt = textSize < .xxLarge && verticalSizeClass != .compact
    return VStack(alignment: .leading, spacing: FormaSpacing.xs) {
      HStack(spacing: FormaSpacing.sm) {
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text("Routine blueprint")
            .font(.caption.weight(.bold)).tracking(0.8).textCase(.uppercase)
            .foregroundStyle(FormaTheme.lime)
          Text(current.name)
            .font(FormaDisplayFont.font(size: 36, relativeTo: .largeTitle))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if showArt {
          RoutineStudioArt(index: current.image, width: textSize >= .xLarge ? 108 : 132)
        }
      }
      Text("\(current.minutes) min estimated · \(current.level)")
        .font(.subheadline.monospacedDigit()).foregroundStyle(FormaTheme.heroDetail)
        .accessibilityLabel(
          "Estimated time \(countPhrase(current.minutes, "minute")), \(current.level)")
      SetMap(
        counts: blueprint.counts, completed: Array(repeating: 0, count: blueprint.counts.count),
        onDark: true
      )
      .frame(height: 28)
      .padding(.top, FormaSpacing.xxs)
      Text("\(countPhrase(blueprint.totalSets, "set")) · \(exerciseCount(blueprint.counts.count))")
        .font(FormaFont.numeral(.headline, weight: .semibold))
        .accessibilityIdentifier("routine-blueprint-totals")
    }
    .foregroundStyle(.white)
    .padding(FormaSpacing.md)
    .background(FormaTheme.heroInk, in: shape)
    .overlay { shape.strokeBorder(FormaTheme.line) }
  }

  private func startButton(_ current: Routine) -> some View {
    let startTitle = model.workspace?.active == nil ? "Start workout" : "Resume active workout"
    return Button {
      starting = true
      Task {
        await model.requestStart(current)
        starting = false
      }
    } label: {
      HStack(spacing: FormaSpacing.sm) {
        Text(startTitle)
        Spacer(minLength: 0)
        if starting {
          ProgressView().tint(FormaTheme.ink)
        } else {
          Image(systemName: "play.fill").accessibilityHidden(true)
        }
      }
    }
    .buttonStyle(PrimaryButtonStyle())
    .disabled(model.busy || starting)
    .accessibilityLabel(startTitle)
    .accessibilityValue(starting ? "Starting" : "")
    .accessibilityIdentifier("start-routine-workout")
  }

  /// One row per entry, always: an exercise missing from the catalogue shows
  /// as unavailable instead of vanishing while it still counts.
  @ViewBuilder
  private func exerciseRow(index: Int, entry: Prescription, blueprint: RoutineBlueprint)
    -> some View
  {
    if let exercise = model.exercise(entry.exerciseId) {
      NavigationLink(value: TrainingRoute.guide(exercise.id)) {
        exerciseDetails(index: index, entry: entry, exercise: exercise, blueprint: blueprint)
      }
    } else {
      exerciseDetails(index: index, entry: entry, exercise: nil, blueprint: blueprint)
    }
  }

  private func exerciseDetails(
    index: Int, entry: Prescription, exercise: Exercise?, blueprint: RoutineBlueprint
  ) -> some View {
    let continues = blueprint.continuesSuperset(at: index)
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
      : AnyLayout(HStackLayout(alignment: .top, spacing: FormaSpacing.sm))
    return layout {
      Text(String(format: "%02d", index + 1))
        .font(FormaFont.numeral(.title3, weight: .semibold))
        .foregroundStyle(FormaTheme.accent)
        .accessibilityLabel("Exercise \(index + 1)")
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        if let group = blueprint.supersetNumbers[index] {
          Label(
            continues ? "Superset \(group) · No rest" : "Superset \(group) · Last exercise",
            systemImage: "link"
          )
          .font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.accent)
        }
        if let exercise {
          Text(exercise.name).font(.headline)
          PrescriptionSummary(
            entry: entry, exercise: exercise, continuesSuperset: continues,
            defaultRest: model.workspace?.profile.restSeconds
          )
          .font(.subheadline).foregroundStyle(FormaTheme.secondary)
        } else {
          UnavailableExerciseText(entry: entry, advice: "Edit the routine to remove it.")
          Text(countPhrase(entry.sets, "set")).font(.subheadline)
        }
        if let note = entry.note, !note.isEmpty {
          Text(note).font(.footnote).foregroundStyle(FormaTheme.secondary)
        }
      }
    }
    .padding(.vertical, FormaSpacing.xs)
  }
}

/// An entry whose exercise is not in this build's catalogue.
private struct UnavailableExerciseText: View {
  let entry: Prescription
  let advice: String
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Unavailable exercise").font(.headline).foregroundStyle(FormaTheme.primary)
      Text("This app doesn't include \u{201C}\(entry.exerciseId)\u{201D}. \(advice)")
        .font(.subheadline).foregroundStyle(FormaTheme.secondary)
    }
    .accessibilityElement(children: .combine)
  }
}

/// A removal or a superset unlink the editor can put back. Shown only while
/// the exercise list is still exactly what the change left.
private struct EditorUndo {
  let message: String
  let before: [Prescription]
  let after: [Prescription]
  let removedDrafts: [String: TargetInputDraft]
}

private struct RoutineEditorView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var textSize
  let original: Routine?
  @State private var draft: Routine
  /// What the draft started as. Cancel and swipe-down compare against it, so
  /// an untouched new routine closes without asking to discard anything.
  @State private var baseline: Routine
  @State private var choosingExercise = false
  @State private var failure: String?
  /// The failure is a save conflict, so it offers Replace and Discard.
  @State private var conflict: RoutineDraftConflict?
  @State private var confirmingDiscard = false
  @State private var targetDrafts: [String: TargetInputDraft] = [:]
  @State private var lastChange: EditorUndo?
  /// Exercises chosen in the open picker but not yet added: the draft is
  /// unchanged until Add, yet a swipe-down would drop them.
  @State private var pickerChoices = 0

  private static let failureID = "routine-editor-failure"

  init(routine: Routine?) {
    original = routine
    let start = routine ?? Routine(name: "My routine")
    _draft = State(initialValue: start)
    _baseline = State(initialValue: start)
  }

  private var changed: Bool { !targetDrafts.isEmpty || draft != baseline }

  private var actionLayout: AnyLayout {
    textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
      : AnyLayout(HStackLayout(spacing: FormaSpacing.xs))
  }

  private var issues: RoutineDraftIssues {
    let target = targetDrafts.keys.sorted().compactMap { targetDrafts[$0] }
      .first { $0.error != nil }
    return RoutineDraftRules.issues(
      for: draft,
      targetError: target.flatMap { draft in draft.error.map { "\(draft.context): \($0)" } },
      metric: { model.exercise($0)?.metric })
  }

  var body: some View {
    // `issues` walks the whole draft (and sorts the target drafts); the body
    // and the toolbar both need it, so evaluate it once per render.
    let issues = self.issues
    ScrollViewReader { proxy in
      Form {
        if let failure { failureSection(failure) }
        detailsSection(issues.details)
        exercisesSection(issues.exercises)
      }
      .onChange(of: failure) { _, message in
        guard let message else { return }
        AccessibilityNotification.Announcement(message).post()
        withFormaAnimation(motion, FormaMotion.navigation) {
          proxy.scrollTo(Self.failureID, anchor: .top)
        }
      }
    }
    .disabled(model.busy)
    .navigationTitle(original == nil ? "New routine" : "Edit routine")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("Cancel") {
          if changed { confirmingDiscard = true } else { dismiss() }
        }
        .disabled(model.busy)
      }
      ToolbarItem(placement: .confirmationAction) {
        Button(model.busy ? "Saving…" : "Save") { Task { await save() } }
          .modifier(ProminentConfirmation())
          .disabled(model.busy || issues.first != nil)
          .accessibilityHint(issues.first ?? "")
          .accessibilityIdentifier("save-routine")
      }
    }
    .interactiveDismissDisabled(changed || pickerChoices > 0 || model.busy)
    .background {
      // A refused swipe-down asks, as Cancel does (HIG Sheets).
      SheetDismissAttemptObserver {
        // Choices still in the picker only hold the sheet: the picker on top
        // offers its own Cancel and Add.
        if changed && !model.busy { confirmingDiscard = true }
      }
      .frame(width: 0, height: 0)
      .accessibilityHidden(true)
    }
    .confirmationDialog(
      "Discard your routine changes?", isPresented: $confirmingDiscard, titleVisibility: .visible
    ) {
      Button("Discard changes", role: .destructive) { dismiss() }
    }
    // Back with the picker closed, nothing is still chosen in it.
    .onChange(of: choosingExercise) { _, open in if !open { pickerChoices = 0 } }
    .navigationDestination(isPresented: $choosingExercise) {
      ExerciseLibraryView(
        onSelect: { exercise in
          guard draft.exercises.count < RoutineDraftRules.maxExercises else { return false }
          let defaults = exercise.defaults
          draft.exercises.append(
            Prescription(
              exerciseId: exercise.id, entryId: UUID().uuidString,
              sets: defaults.sets, reps: defaults.reps, weight: defaults.weight,
              durationSeconds: defaults.durationSeconds, distanceMeters: defaults.distanceMeters,
              perSide: defaults.perSide
            ))
          // Called once per exercise chosen in the picker, in the order chosen.
          return true
        },
        canAdd: { draft.exercises.count < RoutineDraftRules.maxExercises },
        capacity: { RoutineDraftRules.maxExercises - draft.exercises.count },
        routineExerciseIDs: Set(draft.exercises.map(\.exerciseId)),
        onChoicesChange: { pickerChoices = $0 })
    }
  }

  private func failureSection(_ message: String) -> some View {
    Section {
      Label {
        Text(message).foregroundStyle(FormaTheme.primary)
          .accessibilityIdentifier("routine-save-error")
      } icon: {
        Image(systemName: "exclamationmark.circle").foregroundStyle(FormaTheme.error)
      }
      if let conflict {
        Button("Replace with my version") { Task { await save(replacing: conflict) } }
          .frame(minHeight: 44)
        Button("Discard my changes", role: .destructive) { dismiss() }
          .frame(minHeight: 44)
      }
    }
    .id(Self.failureID)
  }

  private func detailsSection(_ issue: String?) -> some View {
    Section {
      LabeledField("Name") {
        TextField("Routine name", text: $draft.name).accessibilityLabel("Routine name")
          .accessibilityIdentifier("routine-name")
      }
      LabeledField("Description") {
        TextField("What is this session for?", text: $draft.description, axis: .vertical)
          .lineLimit(2...5).accessibilityLabel("Routine description")
          .accessibilityIdentifier("routine-description")
      }
      Stepper {
        Text("Estimated time: \(draft.minutes) min")
      } onIncrement: {
        draft.minutes = RoutineDraftRules.steppedMinutes(draft.minutes, up: true)
      } onDecrement: {
        draft.minutes = RoutineDraftRules.steppedMinutes(draft.minutes, up: false)
      }
      StudioCoverPicker(index: $draft.image)
    } header: {
      Text("Make it yours")
    } footer: {
      if let issue { IssueText(issue, identifier: "routine-details-issue") }
    }
  }

  private func exercisesSection(_ issue: String?) -> some View {
    Section {
      ForEach($draft.exercises) { $entry in
        editorRow($entry)
      }
      .onMove { source, destination in
        let before = draft.exercises
        draft.exercises.move(fromOffsets: source, toOffset: destination)
        noteUnlink(before: before)
      }
      .onDelete { offsets in remove(at: offsets) }
      Button {
        choosingExercise = true
      } label: {
        Label("Add exercise", systemImage: "plus").frame(minHeight: 44)
      }
      .disabled(draft.exercises.count >= RoutineDraftRules.maxExercises)
      if let lastChange, lastChange.after == draft.exercises {
        actionLayout {
          Text(lastChange.message).font(.subheadline).foregroundStyle(FormaTheme.secondary)
          if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
          Button("Undo") { undo(lastChange) }
            .buttonStyle(.borderless)
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityHint(lastChange.message)
        }
      }
    } header: {
      actionLayout {
        Text("Exercises · \(draft.exercises.count)/100")
        if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
        EditButton().textCase(nil)
          .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
      }
    } footer: {
      VStack(alignment: .leading, spacing: 8) {
        if let issue { IssueText(issue, identifier: "routine-exercises-issue") }
        Text(
          "Tap an exercise to set its targets. Touch and hold it, or use Edit, to move or remove it. Moving a superset apart unlinks it."
        )
      }
    }
  }

  /// Exactly one row per entry, so the section builds lazily and every entry,
  /// even one missing from the catalogue, can be moved or removed.
  private func editorRow(_ entry: Binding<Prescription>) -> some View {
    let value = entry.wrappedValue
    let position = draft.exercises.firstIndex { $0.id == value.id }
    let name = model.exercise(value.exerciseId)?.name ?? "Unavailable exercise"
    return Group {
      if let exercise = model.exercise(value.exerciseId) {
        NavigationLink {
          PrescriptionEditor(entry: entry, exercise: exercise, targetDrafts: $targetDrafts)
        } label: {
          RoutineEditorRow(entry: value, exercise: exercise)
        }
      } else {
        UnavailableExerciseText(entry: value, advice: "Swipe or touch and hold to remove it.")
          .padding(.vertical, 6)
      }
    }
    .contextMenu {
      if let position, position > 0 {
        Button("Move up", systemImage: "arrow.up") { move(value.id, name: name, by: -1) }
      }
      if let position, position < draft.exercises.count - 1 {
        Button("Move down", systemImage: "arrow.down") { move(value.id, name: name, by: 1) }
      }
      Button("Remove", systemImage: "minus.circle", role: .destructive) {
        remove(id: value.id)
      }
    }
    .accessibilityActions {
      if let position, position > 0 {
        Button("Move up") { move(value.id, name: name, by: -1) }
      }
      if let position, position < draft.exercises.count - 1 {
        Button("Move down") { move(value.id, name: name, by: 1) }
      }
      Button("Remove") { remove(id: value.id) }
    }
  }

  private func move(_ id: String, name: String, by offset: Int) {
    let before = draft.exercises
    guard RoutineDraftRules.move(&draft.exercises, id: id, by: offset),
      let position = draft.exercises.firstIndex(where: { $0.id == id })
    else { return }
    let unlinked = noteUnlink(before: before)
    if !unlinked {
      AccessibilityNotification.Announcement(
        "\(name), position \(position + 1) of \(draft.exercises.count)"
      ).post()
    }
  }

  /// After a move: unlinks any split superset and, if one was, says so and
  /// offers Undo.
  @discardableResult
  private func noteUnlink(before: [Prescription]) -> Bool {
    guard RoutineDraftRules.preserveValidGroups(&draft.exercises) else { return false }
    let message = "Superset unlinked."
    lastChange = EditorUndo(
      message: message, before: before, after: draft.exercises, removedDrafts: [:])
    AccessibilityNotification.Announcement(message).post()
    return true
  }

  private func remove(id: String) {
    guard let index = draft.exercises.firstIndex(where: { $0.id == id }) else { return }
    remove(at: IndexSet(integer: index))
  }

  private func remove(at offsets: IndexSet) {
    let before = draft.exercises
    guard !offsets.isEmpty, offsets.allSatisfy(before.indices.contains) else { return }
    let names = offsets.map { model.exercise(before[$0].exerciseId)?.name ?? "an exercise" }
    let removed = Set(offsets.map { before[$0].id })
    draft.exercises.remove(atOffsets: offsets)
    // Saved entry IDs may contain "|". Remove only that exact row's fields,
    // keeping another row's invalid input and validation intact.
    let isRemoved: (String) -> Bool = { key in
      guard let separator = key.lastIndex(of: "|") else { return false }
      return removed.contains(String(key[..<separator]))
    }
    let removedDrafts = targetDrafts.filter { isRemoved($0.key) }
    targetDrafts = targetDrafts.filter { !isRemoved($0.key) }
    let unlinked = RoutineDraftRules.preserveValidGroups(&draft.exercises)
    var message = names.count == 1 ? "Removed \(names[0])." : "Removed \(names.count) exercises."
    if unlinked { message += " Superset unlinked." }
    lastChange = EditorUndo(
      message: message, before: before, after: draft.exercises, removedDrafts: removedDrafts)
    AccessibilityNotification.Announcement(message).post()
  }

  private func undo(_ change: EditorUndo) {
    draft.exercises = change.before
    targetDrafts.merge(change.removedDrafts) { current, _ in current }
    lastChange = nil
    AccessibilityNotification.Announcement("Undone.").post()
  }

  private func save(replacing replacement: RoutineDraftConflict? = nil) async {
    guard !model.busy else { return }
    if let issue = issues.first {
      failure = issue
      return
    }
    var candidate = draft
    candidate.name = candidate.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let expected = replacement == nil ? original : replacement?.current
    var nextConflict: RoutineDraftConflict?
    let saved = await model.commit { workspace in
      do {
        try RoutineDraftRules.save(candidate, replacing: expected, in: &workspace.routines)
      } catch let update as RoutineDraftConflict {
        nextConflict = update
        throw AppFailure("This routine changed while you were editing.")
      }
    }
    if saved {
      dismiss()
      return
    }
    conflict = nextConflict
    if let nextConflict {
      if nextConflict.current == nil {
        failure = "This routine was deleted elsewhere. Replace it to restore your version."
      } else {
        failure =
          replacement == nil
          ? "This routine changed elsewhere. Replace it with your version, or discard your changes."
          : "This routine changed again. Replace the latest version, or discard your changes."
      }
    } else {
      failure =
        model.errorMessage ?? "Your routine has not been saved. Keep your draft open and try again."
    }
    // Shown inline above; the root alert can't present over this sheet and
    // would otherwise replay the same error after it closes.
    model.errorMessage = nil
  }
}

/// A caption that stays above a text field once its placeholder is gone (HIG
/// Text fields). The field keeps its own accessibility label.
private struct LabeledField<Field: View>: View {
  let title: String
  let field: Field

  init(_ title: String, @ViewBuilder field: () -> Field) {
    self.title = title
    self.field = field()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title).font(.caption).foregroundStyle(FormaTheme.secondary)
        .accessibilityHidden(true)
      field
    }
    .padding(.vertical, 2)
  }
}

/// A validation message under the section it is about. Primary text with an
/// error-coloured icon, so colour is not the only signal.
private struct IssueText: View {
  let message: String
  let identifier: String

  init(_ message: String, identifier: String) {
    self.message = message
    self.identifier = identifier
  }

  var body: some View {
    Label {
      Text(message).foregroundStyle(FormaTheme.primary)
    } icon: {
      Image(systemName: "exclamationmark.circle").foregroundStyle(FormaTheme.error)
    }
    .accessibilityIdentifier(identifier)
  }
}

/// Row label for the editor list. Its inputs are Equatable values, so typing in
/// the name or description fields (which re-renders the editor) skips rebuilding
/// the prescription summary for every unchanged exercise row.
private struct RoutineEditorRow: View {
  let entry: Prescription
  let exercise: Exercise

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(exercise.name).font(.headline)
      PrescriptionSummary(entry: entry, exercise: exercise)
        .font(.caption).foregroundStyle(FormaTheme.secondary)
      if entry.groupId != nil {
        Label("Superset", systemImage: "link").font(.caption)
          .foregroundStyle(FormaTheme.accent)
      }
    }
    .padding(.vertical, 6)
  }
}

private struct TargetInputDraft {
  var text: String
  var context: String
  var error: String?
}

// MARK: - Target number parsing
// Foundation's formatted numeric parser can accept only a valid prefix of an
// invalid string. Consume every character before creating a canonical value.
private typealias TargetNumberInput = MeasurementNumberInput
// MARK: - Target number field

private struct TargetNumberField: View {
  @Environment(\.locale) private var locale
  @Environment(\.dynamicTypeSize) private var textSize
  let title: String
  let unit: String
  @Binding var value: Double
  let range: ClosedRange<Double>
  let fieldKey: String
  let context: String
  @Binding var drafts: [String: TargetInputDraft]
  let focus: FocusState<String?>.Binding

  private var input: Binding<String> {
    Binding(
      get: { drafts[fieldKey]?.text ?? TargetNumberInput.display(value, locale: locale) },
      set: { text in
        let error: String?
        if let number = TargetNumberInput.parse(text, locale: locale) {
          if range.contains(number) {
            value = number
            error = nil
          } else {
            error =
              "Use a value from \(range.lowerBound.formatted()) to \(range.upperBound.formatted()) \(unit)."
          }
        } else {
          error =
            "Enter a valid \(title.lowercased()). Use a decimal point or comma without thousands separators."
        }
        // The routine editor owns drafts so an invalid edit survives Back.
        drafts[fieldKey] = TargetInputDraft(text: text, context: context, error: error)
      }
    )
  }

  var body: some View {
    let error = drafts[fieldKey]?.error
    let layout =
      textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: FormaSpacing.sm))
    VStack(alignment: .leading, spacing: 8) {
      Text(title).font(.subheadline).accessibilityHidden(true)
      layout {
        TextField(title, text: input)
          .keyboardType(.decimalPad)
          .font(.title3.monospacedDigit())
          .multilineTextAlignment(textSize.isAccessibilitySize ? .leading : .trailing)
          .frame(minHeight: 44)
          .focused(focus, equals: fieldKey)
          .accessibilityLabel("\(title), \(unit == "kg" ? "kilograms" : unit)")
          // The error is read with the field when focus lands on it, not
          // announced on every keystroke.
          .accessibilityValue(
            error.map { "\(input.wrappedValue). Invalid. \($0)" } ?? input.wrappedValue
          )
          .accessibilityIdentifier("routine-target-\(fieldKey)")
        Text(unit).font(.subheadline).foregroundStyle(FormaTheme.secondary)
          .accessibilityHidden(true)
      }
      if let error {
        Label {
          Text(error).foregroundStyle(FormaTheme.primary)
        } icon: {
          Image(systemName: "exclamationmark.circle").foregroundStyle(FormaTheme.error)
        }
        .font(.footnote)
        .accessibilityHidden(true)
        .accessibilityIdentifier("routine-target-error-\(fieldKey)")
      }
    }
    .padding(.vertical, 4)
  }
}

private struct PrescriptionEditor: View {
  @Environment(AppModel.self) private var model
  @Binding var entry: Prescription
  let exercise: Exercise
  @Binding var targetDrafts: [String: TargetInputDraft]
  @FocusState private var focusedTarget: String?
  private var usesReps: Bool { exercise.metric == "load_reps" }
  private var usesTime: Bool { ["duration", "duration_distance"].contains(exercise.metric) }
  private var usesDistance: Bool {
    ["load_distance", "duration_distance"].contains(exercise.metric)
  }
  private var showsLoad: Bool {
    // Keep a legacy load editable while typing a fraction beginning with 0.
    exercise.loadType != "none" || entry.weight > 0 || targetDrafts["\(entry.id)|weight"] != nil
  }

  var body: some View {
    Form {
      Section {
        NavigationLink {
          GuideView(exercise: exercise)
        } label: {
          Label("Technique & source", systemImage: "book")
        }
      } header: {
        Text(exercise.name)
      } footer: {
        Text("\(exercise.muscle) · \(exercise.equipment)")
      }
      targetsSection
      cuesSection
    }
    .disabled(model.busy)
    .navigationTitle("Exercise targets")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .keyboard) {
        Spacer()
        Button("Done") { focusedTarget = nil }
      }
    }
  }

  private var targetsSection: some View {
    Section {
      Stepper("Sets: \(entry.sets)", value: $entry.sets, in: 1...12)
      if showsLoad {
        TargetNumberField(
          title: exercise.loadType == "added" ? "Added load" : "Weight",
          unit: "kg", value: $entry.weight, range: 0...1000,
          fieldKey: "\(entry.id)|weight", context: exercise.name,
          drafts: $targetDrafts, focus: $focusedTarget)
      }
      if usesReps { repsTargets }
      if usesTime {
        TargetNumberField(
          title: "Duration", unit: "seconds",
          value: Binding(
            get: { entry.durationSeconds ?? 60 }, set: { entry.durationSeconds = $0 }),
          range: 1...86400, fieldKey: "\(entry.id)|durationSeconds", context: exercise.name,
          drafts: $targetDrafts, focus: $focusedTarget)
      }
      if usesDistance {
        TargetNumberField(
          title: "Distance", unit: "metres",
          value: Binding(
            get: { entry.distanceMeters ?? 100 }, set: { entry.distanceMeters = $0 }),
          range: 1...1_000_000, fieldKey: "\(entry.id)|distanceMeters", context: exercise.name,
          drafts: $targetDrafts, focus: $focusedTarget)
      }
    } header: {
      Text("Targets")
    } footer: {
      Text("Enter a number directly. Use a decimal point or comma, without thousands separators.")
    }
  }

  @ViewBuilder
  private var repsTargets: some View {
    Stepper(
      entry.perSide ? "Reps per side: \(entry.reps)" : "Reps: \(entry.reps)",
      value: $entry.reps, in: 1...max(entry.reps, entry.perSide ? 50 : 100)
    )
    .onChange(of: entry.reps) { _, value in
      if let max = entry.repsMax, max < value { entry.repsMax = value }
    }
    Toggle("Reps per side", isOn: $entry.perSide)
      .onChange(of: entry.perSide) { _, perSide in
        if perSide {
          entry.reps = min(entry.reps, 50)
          if let max = entry.repsMax { entry.repsMax = min(max, 50) }
        }
      }
    Toggle(
      "Use a rep range",
      isOn: Binding(
        get: { entry.repsMax != nil }, set: { entry.repsMax = $0 ? entry.reps : nil }))
    if entry.repsMax != nil {
      Stepper(
        "Maximum reps: \(entry.repsMax ?? entry.reps)",
        value: Binding(get: { entry.repsMax ?? entry.reps }, set: { entry.repsMax = $0 }),
        in: entry.reps...max(entry.reps, entry.repsMax ?? 0, entry.perSide ? 50 : 100))
    }
    if entry.perSide && (entry.reps > 50 || (entry.repsMax ?? 0) > 50) {
      Text("Reduce this target to 50 reps per side or fewer before saving.")
        .font(.footnote).foregroundStyle(FormaTheme.error)
    }
    if exercise.id == "plank" {
      Text("For Forearm plank, each rep counts as a 10-second hold.")
        .font(.footnote).foregroundStyle(FormaTheme.secondary)
    }
  }

  private var cuesSection: some View {
    let cueLength = entry.note?.utf16.count ?? 0
    return Section {
      Toggle(
        "Set a target RPE",
        isOn: Binding(get: { entry.rpe != nil }, set: { entry.rpe = $0 ? 7 : nil }))
      if entry.rpe != nil {
        Stepper(
          "Target RPE: \((entry.rpe ?? 7).formatted()) / 10",
          value: Binding(get: { entry.rpe ?? 7 }, set: { entry.rpe = $0 }), in: 1...10, step: 0.5)
      }
      Toggle(
        "Custom rest",
        isOn: Binding(
          get: { entry.restSeconds != nil }, set: { entry.restSeconds = $0 ? 90 : nil }))
      if entry.restSeconds != nil {
        Stepper(
          "Rest: \(entry.restSeconds ?? 90) sec",
          value: Binding(get: { entry.restSeconds ?? 90 }, set: { entry.restSeconds = $0 }),
          in: 10...600, step: 5)
      }
      LabeledField("Cue") {
        TextField(
          "A cue for your next session",
          text: Binding(get: { entry.note ?? "" }, set: { entry.note = $0.isEmpty ? nil : $0 }),
          axis: .vertical
        )
        .lineLimit(2...4).accessibilityLabel("Exercise cue, up to 140 characters")
        Text("\(cueLength)/\(RoutineDraftRules.maxCueLength)")
          .font(.caption.monospacedDigit())
          .foregroundStyle(
            cueLength > RoutineDraftRules.maxCueLength ? FormaTheme.error : FormaTheme.secondary
          )
          .frame(maxWidth: .infinity, alignment: .trailing)
          .accessibilityLabel("\(cueLength) of 140 characters")
      }
      if cueLength > RoutineDraftRules.maxCueLength {
        Text("Shorten this cue to 140 characters before saving the routine.").foregroundStyle(
          FormaTheme.error)
      }
    } header: {
      Text("Training cues")
    } footer: {
      Text(
        "RPE is your perceived effort from 1 to 10. Leave it off when you don't need a target.")
    }
  }
}

struct GuideView: View {
  let exercise: Exercise
  var matchSelection: MovementMatchSelection? = nil
  var showsMatches = true
  @State private var matchPreview: Exercise?

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 14) {
          // Capped like the routine title: the guide text below keeps scaling.
          EditorialTitle(text: exercise.name)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
          Text("\(exercise.muscle) · \(exercise.equipment)").font(.subheadline).foregroundStyle(
            FormaTheme.secondary)
        }
        .padding(.vertical, 10)
        .listRowBackground(Color.clear)
      }
      if showsMatches {
        MovementMatchSection(exercise: exercise, selection: matchSelection) { option in
          matchPreview = option
        }
        .id(exercise.id)
      }
      ExerciseMediaSection(exercise: exercise)
      Section("Technique") {
        if exercise.guideUnavailable
          || exercise.guide.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
          Text(
            "A reviewed technique guide isn't available for this saved exercise. Ask a qualified trainer for guidance before trying a movement you don't know."
          )
          .foregroundStyle(FormaTheme.secondary)
        } else {
          // Some imported guides carry Markdown; it reads as headings and bullets, not symbols.
          Text(GuideText.attributed(exercise.guide)).font(.body).lineSpacing(6)
            .textSelection(.enabled)
            .padding(.vertical, 8)
        }
      }
      Section("Train with care") {
        Text(
          "Use a comfortable range of motion and a load you can control. Stop if you feel pain, dizziness or unusual discomfort. These guides are general fitness information, not medical advice."
        )
        .font(.footnote).foregroundStyle(FormaTheme.secondary)
      }
      if let source = exercise.source {
        Section("Guide credits") {
          creditDetails(source)
        }
      }
      if let record = exercise.separateRecordSource {
        Section("Original exercise entry") {
          creditDetails(record)
        }
      }
      if !exercise.references.isEmpty {
        Section("Additional references") {
          ForEach(Array(exercise.references.enumerated()), id: \.offset) { _, reference in
            if let url = safeWebURL(reference.url) {
              Link(reference.title, destination: url)
            } else {
              Text(reference.title)
            }
          }
        }
      }
    }
    .navigationTitle(exercise.name)
    .navigationBarTitleDisplayMode(.inline)
    .scrollContentBackground(.hidden)
    .background(FormaTheme.canvas)
    .modifier(
      MovementMatchPresenter(
        preview: $matchPreview, selection: matchSelection, enabled: showsMatches))
  }

  @ViewBuilder
  private func creditDetails(_ source: ExerciseSource) -> some View {
    if let title = source.title { Text(title).font(.headline) }
    if let author = source.author, !author.isEmpty { Text("By \(author)") }
    if let url = safeWebURL(source.url) { Link("Original source", destination: url) }
    if let license = source.license {
      if let url = safeWebURL(source.licenseUrl) {
        Link(license, destination: url)
      } else {
        Text(license)
      }
    }
    if let modified = source.modified, !modified.isEmpty {
      Text(modified).font(.footnote).foregroundStyle(FormaTheme.secondary)
    }
  }

  private func safeWebURL(_ text: String?) -> URL? {
    guard let text, let url = URL(string: text),
      ["https", "http"].contains(url.scheme?.lowercased() ?? ""), url.host?.isEmpty == false,
      url.user == nil, url.password == nil
    else { return nil }
    return url
  }
}

struct TrainingDaysView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.calendar) private var calendar

  /// Monday-first, as the workspace stores them (0 is Monday), in the
  /// person's language. `weekdaySymbols` starts on Sunday.
  private var days: [String] {
    let symbols = calendar.standaloneWeekdaySymbols
    return (0..<7).map { symbols[($0 + 1) % symbols.count] }
  }

  var body: some View {
    let days = self.days
    Form {
      Section {
        ForEach(days.indices, id: \.self) { day in
          Toggle(
            days[day],
            isOn: Binding(
              get: { model.workspace?.schedule.contains(day) ?? false },
              set: { selected in
                Task {
                  await model.commit { workspace in
                    workspace.schedule.removeAll { $0 == day }
                    if selected {
                      workspace.schedule.append(day)
                      workspace.schedule.sort()
                    }
                  }
                }
              }
            )
          )
          .disabled(model.busy)
        }
      } header: {
        Text("Make space for training")
      } footer: {
        Text(
          "A plan is a guide, not a demand. Rest or move a session when you need to. Training days don't schedule notifications."
        )
      }
      Section { LocalSaveStatus(saving: model.busy) }
    }
    .scrollContentBackground(.hidden)
    .background(FormaTheme.canvas)
    .navigationTitle("Training days")
    .navigationBarTitleDisplayMode(.inline)
  }
}

struct PrescriptionSummary: View {
  @Environment(\.locale) private var locale
  let entry: Prescription
  let exercise: Exercise
  var continuesSuperset = false
  var defaultRest: Int?

  var body: some View {
    let rest = continuesSuperset ? nil : entry.restSeconds ?? defaultRest
    Text(PrescriptionText.summary(entry, exercise: exercise, rest: rest, locale: locale))
      .accessibilityLabel(
        PrescriptionText.summary(
          entry, exercise: exercise, rest: rest, spoken: true, locale: locale))
  }
}

enum PrescriptionText {
  static func summary(_ entry: Prescription, exercise: Exercise) -> String {
    summary(entry, exercise: exercise, rest: entry.restSeconds)
  }

  static func summary(
    _ entry: Prescription, exercise: Exercise, rest: Int?, spoken: Bool = false,
    locale: Locale = .current
  ) -> String {
    func amount(_ value: Double?, _ unit: String, _ abbreviation: String) -> String {
      guard let value else { return "\(unit.capitalized)s not set" }
      let name = spoken ? (value == 1 ? unit : unit + "s") : abbreviation
      return "\(MeasurementNumberInput.display(value, locale: locale)) \(name)"
    }
    var parts: [String] = []
    switch exercise.metric {
    case "duration":
      parts.append(amount(entry.durationSeconds, "second", "sec"))
    case "duration_distance":
      parts.append(amount(entry.durationSeconds, "second", "sec"))
      parts.append(amount(entry.distanceMeters, "metre", "m"))
    case "load_distance":
      parts.append(amount(entry.distanceMeters, "metre", "m"))
    default:
      let reps =
        entry.repsMax.map { "\(entry.reps)\(spoken ? " to " : "–")\($0) reps" }
        ?? countPhrase(entry.reps, "rep")
      parts.append(reps + (entry.perSide ? " per side" : ""))
      if exercise.id == "plank" {
        parts.append(spoken ? "10 seconds per rep" : "10 sec per rep")
      }
    }
    if exercise.loadType != "none" || entry.weight > 0 {
      let weight = amount(entry.weight, "kilogram", "kg")
      parts.append(weight + (exercise.loadType == "added" ? " added" : ""))
    }
    if let rest { parts.append(amount(Double(rest), "second", "sec") + " rest") }
    if let rpe = entry.rpe {
      parts.append("RPE \(MeasurementNumberInput.display(rpe, locale: locale))")
    }
    let prefix = spoken ? countPhrase(entry.sets, "set") + ", " : "\(entry.sets) × "
    return prefix + parts.joined(separator: spoken ? ", " : " · ")
  }
}
