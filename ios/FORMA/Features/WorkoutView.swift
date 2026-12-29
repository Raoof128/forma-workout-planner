import AudioToolbox
import FORMACore
import SwiftUI

/// One hold timer at a time, local to the workout screen as on the web: it is
/// a stopwatch, not workout data. Running while `endsAt` is set; paused with
/// `left` seconds remaining otherwise.
struct ActiveHold: Equatable {
  let id = UUID()
  let basis: WorkoutDraftBasis
  var sessionID: String { basis.sessionID }
  let entryID: String
  let exerciseID: String
  let setIndex: Int
  let length: Int
  var endsAt: Date?
  var left: Int

  func remaining(at date: Date) -> Int {
    guard let endsAt else { return left }
    return Countdown.remainingSeconds(until: endsAt, at: date)
  }
}

/// Digits roll from one real value to the next at full motion. Minimal fades an
/// event (a set completing); a per-second tick changes at once unless motion is
/// full, since a fade every second would only be noise. Off changes at once.
private struct NumericChange<Value: Equatable>: ViewModifier {
  @Environment(\.formaMotion) private var motion
  let value: Value
  var countsDown = false
  var perSecond = false

  func body(content: Content) -> some View {
    let transition: ContentTransition =
      switch motion {
      case .full: .numericText(countsDown: countsDown)
      case .minimal: perSecond ? .identity : .opacity
      case .off: .identity
      }
    content
      .contentTransition(transition)
      .animation(
        perSecond && !motion.allowsSpatialMotion ? nil : motion.animation(FormaMotion.state),
        value: value)
  }
}

/// Separate the live clock from the disclosure so its ticks never change
/// the button's spoken value. Only a committed set changes that value.
private struct WorkoutMapPanel: View {
  @Environment(\.formaMotion) private var motion
  let session: WorkoutSession
  let expanded: Bool
  let toggle: () -> Void

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: FormaRadius.card)
    let map = WorkoutNavigation(session)
    let total = setCount(map.total)
    let count = "\(map.done) of \(total)"
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      let name = Text(session.name).font(.headline).foregroundStyle(.white)
        .accessibilityAddTraits(.isHeader)
      let clock = HStack(spacing: FormaSpacing.xxs) {
        Image(systemName: "stopwatch").font(.footnote).accessibilityHidden(true)
        ElapsedTime(startedAt: session.startedAt)
      }.foregroundStyle(FormaTheme.heroDetail)
      line(name, clock)
      Button(action: toggle) {
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          SetMap(counts: map.counts, completed: map.completed, onDark: true)
            .frame(height: FormaSpacing.lg)
          let title = HStack(spacing: FormaSpacing.xs) {
            Text("Set Map").font(.caption.bold()).tracking(1).textCase(.uppercase)
            Image(systemName: "chevron.down").font(.caption.bold())
              .rotationEffect(.degrees(expanded ? 180 : 0))
              .animation(motion.allowsSpatialMotion ? FormaMotion.state : nil, value: expanded)
          }.foregroundStyle(FormaTheme.lime)
          // A tenth set must not wrap this line and move the inputs.
          let progress = ZStack(alignment: .trailing) {
            Text("\(map.total) of \(total)").hidden()
            Text(count).modifier(NumericChange(value: map.done))
          }
          .font(FormaFont.numeral(.subheadline, weight: .semibold))
          .foregroundStyle(FormaTheme.heroDetail)
          line(title, progress)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(PressableCardStyle())
      .accessibilityLabel("Set Map, Choose exercise")
      .accessibilityValue("\(count) done")
      .accessibilityHint(expanded ? "Hides the exercise list" : "Shows every exercise")
      .accessibilityIdentifier("workout-set-map")
    }
    .padding(FormaSpacing.md)
    .background(FormaTheme.heroInk, in: shape)
    .overlay { shape.strokeBorder(FormaTheme.boundary) }
  }

  private func line(_ leading: some View, _ trailing: some View) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        leading.fixedSize()
        Spacer(minLength: FormaSpacing.sm)
        trailing.fixedSize()
      }
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        leading
        trailing
      }.fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Why the workout could not save or move on. A message about one set names it
/// (`rowKey`, and the `field` to fix) so it shows beside that set; one about the
/// whole screen has neither. Every issue is unique, so repeating the same
/// mistake announces again.
struct DraftIssue: Equatable {
  let id = UUID()
  var rowKey: String?
  var field: String?
  let message: String
}

/// An invalid draft in one set. It carries the set so the screen can say
/// which one, and conforms to `LocalizedError` so a failed commit that wraps
/// it still reads in words.
private struct SetDraftFailure: LocalizedError {
  let rowKey: String
  let field: String?
  let setNumber: Int
  /// The draft's own message, which starts with a capital.
  let reason: String

  var errorDescription: String? {
    "Set \(setNumber): " + reason.prefix(1).lowercased() + reason.dropFirst()
  }
}

/// One clock format for the hold timer, the rest dock and elapsed time:
/// minutes and seconds ("1:05"), with hours once there are some, in the
/// reader's own digits.
enum WorkoutClock {
  static func text(_ seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
    let duration = Duration.seconds(max(0, seconds))
    if seconds >= 3_600 {
      return duration.formatted(.time(pattern: .hourMinuteSecond).locale(locale))
    }
    return duration.formatted(.time(pattern: .minuteSecond(padMinuteToLength: 1)).locale(locale))
  }

  /// "1 minute, 5 seconds", for VoiceOver.
  static func spoken(_ seconds: Int, locale: Locale = .autoupdatingCurrent) -> String {
    Duration.seconds(max(0, seconds)).formatted(
      .units(allowed: [.hours, .minutes, .seconds], width: .wide).locale(locale))
  }
}

/// The hold's audible end cue: a short tone bundled with the app and played as
/// a system sound, so it follows the ringer switch as before. Apple doesn't
/// publish the built-in system sound IDs, so the app no longer borrows one.
@MainActor enum HoldTone {
  static let fileName = "hold-tone"

  private static let sound: SystemSoundID? = {
    guard let url = Bundle.main.url(forResource: fileName, withExtension: "caf") else { return nil }
    var id: SystemSoundID = 0
    return AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError ? id : nil
  }()

  static func play() {
    if let sound { AudioServicesPlaySystemSound(sound) }
  }
}

/// What Save & close and Finish were doing when a running hold interrupted.
private enum HoldLeave { case close, finish }

/// Sets have positions within a workout, so an account refresh can invalidate their identity.
struct WorkoutDraftBasis: Equatable {
  let sessionID: String
  let reloadGeneration: UInt64

  func matches(_ workspace: Workspace?, generation: UInt64) -> Bool {
    workspace?.active?.id == sessionID && generation == reloadGeneration
  }
}

/// One set to delete: where it was when asked, and the set itself, which the
/// delete checks is still there (sets have a position, not an identity).
private struct SetDeletion: Equatable {
  let basis: WorkoutDraftBasis
  let entryID: String
  let index: Int
  let set: LoggedSet
  /// How many sets the exercise had: identical planned sets differ only in this.
  let count: Int
}

private func setCount(_ count: Int) -> String { count == 1 ? "1 set" : "\(count) sets" }
private func secondCount(_ count: Int) -> String {
  count == 1 ? "1 second" : "\(count) seconds"
}

struct WorkoutView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.locale) private var locale
  @State private var selectedExercise = 0
  @State private var mapExpanded = false
  @AccessibilityFocusState private var exerciseHeadingFocused: Bool
  /// Set once the screen has moved to where the person left off, and while that
  /// move is in flight so it does not play the exercise-change haptic.
  @State private var restoredPosition = false
  @State private var restoringPosition = false
  @State private var drafts: [String: SetDraft] = [:]
  @State private var draftBasis: WorkoutDraftBasis?
  @State private var draftLabels: [String: (exercise: String, fields: [String])] = [:]
  @State private var clearingRecoveredEdits = false
  @State private var validation: DraftIssue?
  @State private var finishConfirmation = false
  @State private var finishingWorkout = false
  @State private var discardConfirmation = false
  @State private var finishBasis: WorkoutDraftBasis?
  @State private var discardBasis: WorkoutDraftBasis?
  @State private var guide: Exercise?
  @State private var notesPresented = false
  @State private var feedback = 0
  @State private var hold: ActiveHold?
  @State private var holdLog = HoldLogState()
  @State private var holdLengths: [String: Int] = [:]
  @State private var holdMessage: String?
  @State private var interruptedHoldSeconds: Int?
  @State private var holdLeave: HoldLeave?
  @State private var holdDiscardConfirmation = false
  /// The hold paused while the leave question is open, so Cancel can resume it.
  @State private var holdPausedForLeave: UUID?
  /// Sets reopened to correct them. Ticking one again keeps a rest that is
  /// already running instead of restarting it.
  @State private var reopened: Set<String> = []
  /// A rest is counting down, so the screen stays on for it.
  @State private var restCounting = false
  /// A save has run long enough to be worth showing. Every action saves first,
  /// and most saves finish within a frame or two; showing each of them (the
  /// buttons dimming, "Saving on this iPhone…") made the whole screen blink on
  /// every tick of a set. Controls dim and the status changes only once a save
  /// has taken `busyDelay`. A tap before then is not dropped: saves run one at
  /// a time, so it waits for the one in flight and then runs (`savesSettled`,
  /// and the queued commits of a tick, a delete or the rest controls, each of
  /// which names the state the person saw so a repeat changes nothing).
  @State private var showsBusy = false
  private static let busyDelay: Duration = .milliseconds(400)
  /// A completed set waiting for its delete to be confirmed.
  @State private var setDeletion: SetDeletion?
  /// Bumped by each set delete, so the rows (drawn by position) take a new
  /// identity rather than animating the state of the set that moved in.
  @State private var setLayoutGeneration = 0
  @FocusState private var focusedField: String?

  var body: some View {
    if !drafts.isEmpty, !matchesCurrentWorkout(draftBasis) {
      draftRecovery
    } else if let session = model.workspace?.active {
      let basis = WorkoutDraftBasis(
        sessionID: session.id, reloadGeneration: model.workoutReloadGeneration)
      ScrollViewReader { reader in
        workoutLifecycle(
          workoutDialogs(
            ScrollView {
              workoutContent(session, basis: basis, reader: reader)
                .disabled(finishingWorkout)
            }
            .scrollDismissesKeyboard(.interactively)
            .formaBottomBar {
              VStack(spacing: 0) {
                SaveFailureBanner()
                RestDock(compact: focusedField != nil, showsBusy: showsBusy)
              }
            }
            .background(FormaTheme.canvas)
            .navigationTitle("Training")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(
              WorkoutToolbar(
                busy: showsBusy || finishingWorkout,
                close: requestClose,
                discard: {
                  discardBasis = basis
                  discardConfirmation = true
                },
                finish: { requestFinish(basis) },
                saveDrafts: { Task { if await saveDrafts() { focusedField = nil } } },
                previousField: focusStep(-1, in: session),
                nextField: focusStep(1, in: session),
                fillSets: fillSetsBinding)),
            session: session),
          session: session, basis: basis, reader: reader)
      }
    } else {
      ContentUnavailableView {
        Label("This workout is no longer open", systemImage: "figure.strengthtraining.traditional")
      } description: {
        interruptedHoldMessage
      }
      .navigationTitle("Training")
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Close") { model.workoutPresented = false }
        }
      }
    }
  }

  private func matchesCurrentWorkout(_ basis: WorkoutDraftBasis?) -> Bool {
    basis?.matches(model.workspace, generation: model.workoutReloadGeneration) == true
  }

  private var draftRecovery: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Text(
          "Your workout changed while these edits were unsaved. Copy any values you want to keep, then clear these edits. Enter them in the correct set if it still exists."
        )
        interruptedHoldMessage
        ForEach(drafts.keys.sorted(), id: \.self) { key in
          if let draft = drafts[key] {
            let label = draftLabels[key]
            let index = key.split(separator: "-").last.flatMap { Int($0) } ?? 0
            VStack(alignment: .leading, spacing: 4) {
              Text("\(label?.exercise ?? "Exercise"), set \(index + 1)").font(.headline)
              Text(Self.recoveryValues(draft, fields: label?.fields ?? SetDraft.fieldNames))
                .textSelection(.enabled)
            }
          }
        }
        Button("Clear recovered edits", role: .destructive) { clearingRecoveredEdits = true }
      }
      .padding()
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .navigationTitle("Unsaved edits")
    .confirmationDialog("Clear these unsaved edits?", isPresented: $clearingRecoveredEdits) {
      Button("Clear recovered edits", role: .destructive) {
        drafts.removeAll()
        draftLabels.removeAll()
        draftBasis = nil
        validation = nil
        selectedExercise = 0
      }
    } message: {
      Text("Make sure you’ve copied the values you want to keep.")
    }
  }

  nonisolated static func recoveryValues(_ draft: SetDraft, fields: [String]) -> String {
    let labels = [
      "weight": "Weight (kg)", "reps": "Reps", "left": "Left reps", "right": "Right reps",
      "seconds": "Seconds", "distance": "Distance (m)",
    ]
    return fields.compactMap { field -> String? in
      guard let label = labels[field], let text = draft.text(for: field) else { return nil }
      return "\(label): \(text.isEmpty ? "Blank" : text)"
    }.joined(separator: "\n")
  }

  // The body is split so the compiler type-checks each part on its own; one
  // long chain took too long for the CI toolchain.
  @ViewBuilder private func workoutContent(
    _ session: WorkoutSession, basis: WorkoutDraftBasis, reader: ScrollViewProxy
  ) -> some View {
    VStack(alignment: .leading, spacing: FormaSpacing.lg) {
      if model.widgetRoute != nil {
        // The close control is a bare chevron on iOS 26, so the notice names
        // what to do and offers it here rather than pointing at a label that
        // isn't on screen.
        VStack(alignment: .leading, spacing: 4) {
          Text("A widget link is waiting. Close the workout to open it; you can resume it later.")
            .font(.footnote).foregroundStyle(FormaTheme.secondary)
            .fixedSize(horizontal: false, vertical: true)
          Button(action: requestClose) {
            Text("Close and open link").frame(minHeight: 44).contentShape(Rectangle())
          }
          .font(.footnote.weight(.semibold)).disabled(showsBusy)
          .accessibilityIdentifier("widget-link-close")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("widget-link-queued")
      }
      interruptedHoldMessage
      WatchRecordingStrip(finish: { requestFinish(basis) })
      VStack(alignment: .leading, spacing: FormaSpacing.xs) {
        exerciseSelector(session, basis: basis, reader: reader)
        saveStatus
      }

      if session.exercises.indices.contains(selectedExercise) {
        let entry = session.exercises[selectedExercise]
        let exercise = model.exercise(entry.exerciseId)
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          HStack(spacing: FormaSpacing.xs) {
            VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
              Text("Exercise \(selectedExercise + 1) of \(session.exercises.count)")
                .font(FormaFont.numeral(.caption, weight: .bold))
                .tracking(1).textCase(.uppercase).foregroundStyle(FormaTheme.accent)
              Text(exercise?.name ?? entry.exerciseId)
                .font(FormaDisplayFont.font(size: 42, relativeTo: .largeTitle))
                .tracking(-0.4).foregroundStyle(FormaTheme.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($exerciseHeadingFocused)
            }
            Spacer(minLength: 0)
            if let exercise {
              Button {
                guide = exercise
              } label: {
                Image(systemName: "info.circle").font(.title2)
                  .foregroundStyle(FormaTheme.accent).frame(width: 44, height: 44)
                  .contentShape(Rectangle())
              }.accessibilityLabel("Read \(exercise.name) instructions and source")
            }
          }
          LastSetLabel(exerciseID: entry.exerciseId, sessionID: session.id)
          if let note = entry.note, !note.isEmpty {
            Text(note).font(.subheadline).foregroundStyle(FormaTheme.secondary)
          }
          if entry.groupId != nil {
            Label("Superset · rest after the final movement", systemImage: "link")
              .font(.caption).foregroundStyle(FormaTheme.accent)
          }
          if exercise?.id == "plank" {
            Text(
              "This original plank logs 10 seconds per rep. For a 30-second plank, enter 3 reps or run the timer for 30 seconds."
            )
            .font(.caption).foregroundStyle(FormaTheme.secondary)
          }
        }
        if let exercise, HoldTimer.isAvailable(for: exercise, entry: entry) {
          holdTimer(basis: basis, entry: entry, exercise: exercise)
        }
        if let holdMessage {
          Label(holdMessage, systemImage: "checkmark.circle")
            .font(.subheadline).foregroundStyle(FormaTheme.accent)
            .accessibilityIdentifier("hold-logged")
        }
        VStack(spacing: FormaSpacing.xs) {
          ForEach(Array(entry.sets.enumerated()), id: \.offset) { index, set in
            let key = draftKey(entry: entry, set: index)
            SetRow(
              index: index,
              entryIndex: selectedExercise,
              exercise: exercise,
              perSide: entry.perSide,
              set: set,
              draft: Binding(
                get: { drafts[key] ?? SetDraft(set, locale: locale, metric: exercise?.metric) },
                set: { editDraft($0, set: index, of: entry, basis: basis) }),
              pendingChanges: drafts[key] != nil,
              busy: showsBusy,
              focusedField: $focusedField,
              key: key,
              issue: validation?.rowKey == key ? validation : nil,
              complete: {
                Task { await complete(basis: basis, entry: entry, set: index) }
              },
              delete: WorkoutEngine.canRemoveSet(entry)
                ? { requestDelete(basis: basis, entry: entry, set: index) } : nil
            )
            .id(rowID(key, reloadGeneration: basis.reloadGeneration))
          }
        }
        if let validation, validation.rowKey == nil {
          Label(validation.message, systemImage: "exclamationmark.circle")
            .font(.subheadline).foregroundStyle(FormaTheme.error).accessibilityAddTraits(
              .isStaticText
            )
            .accessibilityIdentifier("workout-validation")
        }
        // Add, remove and notes share a row while they fit; at large text they
        // stack, so "Remove set" never squeezes the others into truncation.
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 16) {
            setActions(basis: basis, entry: entry)
            Spacer(minLength: 8)
            notesButton
          }
          VStack(alignment: .leading, spacing: 4) {
            setActions(basis: basis, entry: entry)
            notesButton
          }
        }.font(.subheadline.weight(.semibold))
        VStack(spacing: 12) {
          if selectedExercise + 1 < session.exercises.count {
            let next = session.exercises[selectedExercise + 1].id
            Button {
              showExercise(next, basis: basis, reader: reader)
            } label: {
              HStack {
                Text("Next exercise")
                Spacer()
                Image(systemName: "arrow.right")
              }
            }.buttonStyle(PrimaryButtonStyle()).disabled(showsBusy)
          } else {
            Button {
              requestFinish(basis)
            } label: {
              HStack {
                Text("Finish workout")
                Spacer()
                Image(systemName: "flag.checkered")
              }
            }
            .buttonStyle(PrimaryButtonStyle()).disabled(showsBusy)
            .accessibilityIdentifier("finish-workout-bottom")
          }
          if selectedExercise > 0 {
            let previous = session.exercises[selectedExercise - 1].id
            Button {
              showExercise(previous, basis: basis, reader: reader)
            } label: {
              Label("Previous exercise", systemImage: "arrow.left")
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.bordered).disabled(showsBusy)
            .accessibilityIdentifier("previous-exercise")
          }
        }
      }
    }
    .padding(.horizontal, FormaSpacing.lg)
    .padding(.top, FormaSpacing.sm)
    .padding(.bottom, FormaSpacing.xl)
  }

  @ViewBuilder private func setActions(basis: WorkoutDraftBasis, entry: SessionEntry) -> some View {
    Button {
      Task { await addSet(basis: basis, entryID: entry.id) }
    } label: {
      Label("Add set", systemImage: "plus")
        .frame(minHeight: 44).contentShape(Rectangle())
    }
    .disabled(showsBusy || entry.sets.count >= 100)
    // The web's "Remove set": the last set, while it is open and not the only
    // one. Any other set is deleted from its own menu (touch and hold the set).
    if let last = WorkoutEngine.removableLastSet(entry) {
      Button {
        requestDelete(basis: basis, entry: entry, set: last)
      } label: {
        Label("Remove set", systemImage: "minus")
          .frame(minHeight: 44).contentShape(Rectangle())
      }
      .disabled(showsBusy)
      .accessibilityLabel("Remove set \(last + 1)")
      .accessibilityIdentifier("remove-set")
    }
  }

  private var notesButton: some View {
    Button {
      notesPresented = true
    } label: {
      Label("Notes", systemImage: "square.and.pencil")
        .frame(minHeight: 44).contentShape(Rectangle())
    }
    .disabled(showsBusy)
    .accessibilityIdentifier("session-notes")
  }

  private func workoutDialogs(_ content: some View, session: WorkoutSession) -> some View {
    content
      // HIG Workouts: a session with nothing logged is offered for discarding
      // rather than saved as a workout without asking.
      .alert(
        WorkoutEngine.completedSets(session) == 0
          ? "Save a workout with no sets?" : "Finish this workout?",
        isPresented: $finishConfirmation,
        presenting: finishBasis
      ) { basis in
        Button("Cancel", role: .cancel) {}
        if WorkoutEngine.completedSets(session) == 0 {
          Button("Discard workout", role: .destructive) { Task { await discardWorkout(basis) } }
            .accessibilityIdentifier("finish-discard-empty")
        }
        Button(WorkoutEngine.completedSets(session) == 0 ? "Save anyway" : "Finish workout") {
          Task { await finishWorkout(basis) }
        }.accessibilityIdentifier("finish-confirm")
      } message: { _ in
        Text(finishMessage(session))
      }
      .alert("Discard this workout?", isPresented: $discardConfirmation, presenting: discardBasis) {
        basis in
        Button("Cancel", role: .cancel) {}
        Button("Discard workout", role: .destructive) { Task { await discardWorkout(basis) } }
      } message: { _ in
        Text(discardMessage(session))
      }
      .confirmationDialog(
        "Your timer is still running", isPresented: holdLeaveBinding, titleVisibility: .visible,
        presenting: holdLeave
      ) { leave in
        holdLeaveActions(leave, session: session)
      } message: { _ in
        Text("\(secondCount(heldSeconds)) held so far. Choose what happens to them.")
      }
      .confirmationDialog(
        "Discard this timer?", isPresented: $holdDiscardConfirmation, titleVisibility: .visible
      ) {
        Button("Discard timer", role: .destructive) { discardHold() }
        Button("Keep timing", role: .cancel) {}
      } message: {
        Text("The \(secondCount(heldSeconds)) held won't be logged.")
      }
      .confirmationDialog(
        setDeletion.map { "Delete set \($0.index + 1)?" } ?? "Delete set?",
        isPresented: setDeletionBinding, titleVisibility: .visible, presenting: setDeletion
      ) { deletion in
        Button("Delete set", role: .destructive) { Task { await deleteSet(deletion) } }
          .accessibilityIdentifier("delete-set-confirm")
        Button("Keep set", role: .cancel) {}
      } message: { _ in
        Text("This set is completed. Its logged values leave this workout.")
      }
      .sheet(item: $guide) { exercise in GuideSheet(exercise: exercise).protectWidgetNavigation()
      }
      .sheet(isPresented: $notesPresented) { SessionNotesView().protectWidgetNavigation() }
  }

  private func workoutLifecycle(
    _ content: some View, session: WorkoutSession, basis: WorkoutDraftBasis,
    reader: ScrollViewProxy
  ) -> some View {
    let watchEndID = model.watchEndedRequest?.id
    return
      content
      // A set was logged: a light, crisp tap. The success pattern is kept for
      // finishing the workout (CompletionSeal), so each pattern means one thing.
      .sensoryFeedback(.impact(weight: .light), trigger: feedback) { _, _ in
        model.hapticsEnabled
      }
      // The person ended the recording on the Apple Watch: this workout is
      // over. What is typed is saved first; a running timer or a value that
      // can't be saved leaves the workout open, where "Finish workout" under
      // the Watch's strip finishes it once that is sorted out.
      .task(id: watchEndID) {
        guard let watchEndID, !holdIsLive else { return }
        await finishWorkout(basis, watchEndID: watchEndID)
      }
      .task(id: model.busy) {
        guard model.busy else {
          showsBusy = false
          return
        }
        try? await Task.sleep(for: Self.busyDelay)
        if !Task.isCancelled, model.busy { showsBusy = true }
      }
      .onChange(of: scenePhase) { _, phase in
        // Canonical sets are already committed. Best effort for valid in-progress edits;
        // OS suspension is never treated as a successful save acknowledgement.
        if phase == .inactive { Task { _ = await saveDrafts() } }
        Task { await syncRestReminder(active: phase == .active) }
      }
      // The countdown is a deadline, so a hold that ends while the app is
      // suspended logs as soon as the app runs again.
      .task(id: hold?.endsAt) {
        guard let current = hold, let endsAt = current.endsAt else { return }
        let wait = endsAt.timeIntervalSinceNow
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled, hold == current else { return }
        await logHold(current, seconds: current.length)
      }
      // Open where the person left off, not at the first exercise. Done once,
      // before any tap, so a later choice is never undone.
      .onAppear {
        guard !restoredPosition else { return }
        restoredPosition = true
        let target = WorkoutEngine.resumeIndex(session)
        if target != selectedExercise {
          restoringPosition = true
          selectedExercise = target
        }
      }
      // Only a deliberate jump plays the selection haptic.
      .onChange(of: selectedExercise) { _, _ in
        holdMessage = nil
        if restoringPosition {
          restoringPosition = false
        } else {
          model.haptic(.selected)
        }
      }
      // A refused action names its reason beside the set; the warning and the
      // announcement point to it, and the set scrolls into view.
      .onChange(of: validation) { old, new in
        guard let new, new != old else { return }
        model.haptic(.warning)
        AccessibilityNotification.Announcement(new.message).post()
        if let row = new.rowKey { reader.scrollTo(rowID(row), anchor: .center) }
      }
      // A rest is a deadline: keep the screen on while one counts down, so the
      // dock stays readable between sets, and let it sleep again when the rest
      // ends, is paused or skipped.
      .task(id: session.restEnd) {
        guard let end = session.restEnd else {
          restCounting = false
          return
        }
        let wait = end / 1_000 - Date.now.timeIntervalSince1970
        restCounting = wait > 0
        guard wait > 0 else { return }
        try? await Task.sleep(for: .seconds(wait))
        if !Task.isCancelled { restCounting = false }
      }
      // Also keep it on while a hold counts down, as the web does.
      .onChange(of: hold?.endsAt != nil || restCounting) { _, awake in
        UIApplication.shared.isIdleTimerDisabled = awake
      }
      .onChange(of: session.restEnd) { old, new in
        // The first rest is the moment to ask: the reason is on screen.
        if new != nil, new != old {
          Task { await RestReminder.shared.requestAuthorizationIfNeeded() }
        }
        // Skipped, paused or extended while in front: nothing pending.
        Task { await syncRestReminder(active: scenePhase == .active) }
      }
      .onChange(of: model.workoutReloadGeneration) { _, _ in
        stopReplacedHold()
        focusedField = nil
        mapExpanded = false
        if !session.exercises.indices.contains(selectedExercise) {
          let target = WorkoutEngine.resumeIndex(session)
          if target != selectedExercise {
            restoringPosition = true
            selectedExercise = target
          }
        }
      }
      .onDisappear {
        stopReplacedHold()
        hold = nil
        holdLog = HoldLogState()
        UIApplication.shared.isIdleTimerDisabled = false
        RestReminder.shared.cancel()
      }
      .accessibilityIdentifier("workout-screen")
  }

  private func syncRestReminder(active: Bool) async {
    await RestReminder.shared.sync(
      restEnd: model.workspace?.active?.restEnd,
      muted: model.workspace?.profile.muted ?? false, appActive: active)
  }

  /// Edits not yet saved get a visible way to save them, so the status never
  /// points at a control that is off screen.
  @ViewBuilder private var saveStatus: some View {
    if drafts.isEmpty {
      LocalSaveStatus(saving: showsBusy)
    } else {
      HStack(spacing: 12) {
        Label("Unsaved edits", systemImage: "pencil.circle")
          .font(.footnote).foregroundStyle(FormaTheme.secondary)
          .accessibilityIdentifier("local-save-status")
        Spacer(minLength: 8)
        Button {
          Task { if await saveDrafts() { focusedField = nil } }
        } label: {
          Text("Save edits").frame(minHeight: 44).contentShape(Rectangle())
        }
        .font(.footnote.weight(.semibold)).disabled(showsBusy)
        .accessibilityIdentifier("save-workout-drafts-inline")
      }
    }
  }

  /// Expand in place. The workout, including its live hold and rest dock,
  /// stays mounted and the same scroll anchor works for every movement.
  private func exerciseSelector(
    _ session: WorkoutSession, basis: WorkoutDraftBasis, reader: ScrollViewProxy
  ) -> some View {
    VStack(spacing: 0) {
      WorkoutMapPanel(session: session, expanded: mapExpanded) {
        mapExpanded.toggle()
        if mapExpanded { reader.scrollTo("exercise-selector", anchor: .top) }
      }
      if mapExpanded {
        VStack(spacing: 0) {
          ForEach(Array(session.exercises.enumerated()), id: \.element.id) { index, entry in
            if index > 0 { Divider() }
            WorkoutNavigationRow(
              index: index, entry: entry,
              name: model.exercise(entry.exerciseId)?.name ?? entry.exerciseId,
              current: index == selectedExercise, hasHold: hold?.entryID == entry.id
            ) {
              showExercise(entry.id, basis: basis, reader: reader)
            }
          }
        }
        .padding(.horizontal, FormaSpacing.md).padding(.vertical, FormaSpacing.xs)
      }
    }
    .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
    .id("exercise-selector")
    .disabled(showsBusy)
  }

  private func showExercise(_ entryID: String, basis: WorkoutDraftBasis, reader: ScrollViewProxy) {
    let target = WorkoutNavigation.Destination(basis: basis, entryID: entryID)
    Task {
      // Even with no drafts, saving can wait for a Watch update or an
      // account reload. A stale tap must never move the replacement workout.
      guard !finishingWorkout, model.workoutPresented,
        target.index(in: model.workspace, generation: model.workoutReloadGeneration) != nil,
        await saveDrafts(),
        drafts.isEmpty, !finishingWorkout, model.workoutPresented,
        let index = target.index(in: model.workspace, generation: model.workoutReloadGeneration)
      else { return }
      focusedField = nil
      selectedExercise = index
      validation = nil
      mapExpanded = false
      reader.scrollTo("exercise-selector", anchor: .top)
      exerciseHeadingFocused = true
    }
  }

  private func draftKey(entry: SessionEntry, set: Int) -> String { "\(entry.id)-\(set)" }

  /// A set row's view identity and scroll target.
  private func rowID(_ key: String, reloadGeneration: UInt64? = nil) -> String {
    "\(key)#\(setLayoutGeneration)#\(reloadGeneration ?? model.workoutReloadGeneration)"
  }

  /// The keyboard's previous/next action from the focused field, or nil at
  /// either end. Locked (completed, unedited) sets are skipped: their fields
  /// can't take focus.
  private func focusStep(_ step: Int, in session: WorkoutSession) -> (() -> Void)? {
    guard let current = focusedField, session.exercises.indices.contains(selectedExercise)
    else { return nil }
    let entry = session.exercises[selectedExercise]
    let exercise = model.exercise(entry.exerciseId)
    let order = entry.sets.indices.flatMap { index -> [String] in
      let key = draftKey(entry: entry, set: index)
      let set = entry.sets[index]
      guard !set.done || drafts[key] != nil else { return [] }
      return SetRow.fieldNames(exercise: exercise, perSide: entry.perSide, set: set)
        .map { "\(key)-\($0)" }
    }
    guard let position = order.firstIndex(of: current), order.indices.contains(position + step)
    else { return nil }
    let target = order[position + step]
    return { focusedField = target }
  }

  /// A timer that is counting or paused, not yet saving or waiting on a retry.
  private var holdIsLive: Bool { hold != nil && !holdLog.isSaving && !holdLog.needsRetry }

  /// Whole seconds the current timer has run, or the duration a failed save
  /// is holding for its retry.
  private var heldSeconds: Int {
    if let attempt = holdLog.attempt { return attempt.seconds }
    guard let hold else { return 0 }
    return max(0, hold.length - hold.remaining(at: .now))
  }

  @ViewBuilder private var interruptedHoldMessage: some View {
    if let seconds = interruptedHoldSeconds {
      Text(
        "The workout changed and the timer stopped after \(secondCount(seconds)). Check your sets before logging that time manually."
      )
      .font(.subheadline)
    }
  }

  private func stopReplacedHold() {
    guard let hold, !matchesCurrentWorkout(hold.basis) else { return }
    interruptedHoldSeconds = heldSeconds
    self.hold = nil
    holdLog = HoldLogState()
    holdLeave = nil
  }

  private var holdLeaveBinding: Binding<Bool> {
    Binding(get: { holdLeave != nil }, set: { if !$0 { holdLeave = nil } })
  }

  @ViewBuilder
  private func holdLeaveActions(_ leave: HoldLeave, session: WorkoutSession) -> some View {
    let exercise = hold.flatMap { model.exercise($0.exerciseID) }
    let unit = exercise?.holdUnit
    let units = unit.map { HoldTimer.loggedCount(seconds: heldSeconds, unit: $0) } ?? 0
    let verb = leave == .close ? "close" : "finish"
    if let unit, units >= 1, let timer = hold {
      Button("Log \(HoldTimer.loggedText(count: units, unit: unit)) and \(verb)") {
        Task {
          await logHold(timer, seconds: heldSeconds)
          // A failed save keeps the timer for its retry; stay on the screen.
          if hold == nil { await continueLeaving(leave) }
        }
      }
    }
    Button("Discard timer and \(verb)", role: .destructive) {
      discardHold()
      Task { await continueLeaving(leave) }
    }
    Button("Cancel", role: .cancel) { resumeHoldAfterLeave() }
  }

  private func continueLeaving(_ leave: HoldLeave) async {
    switch leave {
    case .close: await closeWorkout()
    case .finish:
      guard matchesCurrentWorkout(finishBasis) else { return }
      finishConfirmation = true
    }
  }

  private func requestFinish(_ basis: WorkoutDraftBasis) {
    guard matchesCurrentWorkout(basis) else { return }
    finishBasis = basis
    if holdIsLive { askAboutHold(.finish) } else { finishConfirmation = true }
  }

  private func requestClose() {
    if holdIsLive { askAboutHold(.close) } else { Task { await closeWorkout() } }
  }

  /// The question about a running hold is asked with the hold paused, so the
  /// seconds it quotes are the seconds that get logged. Cancel picks it up
  /// again; any other answer logs or discards it.
  private func askAboutHold(_ leave: HoldLeave) {
    if var timer = hold, timer.endsAt != nil {
      timer.left = timer.remaining(at: .now)
      timer.endsAt = nil
      hold = timer
      holdPausedForLeave = timer.id
    }
    holdLeave = leave
  }

  private func resumeHoldAfterLeave() {
    defer { holdPausedForLeave = nil }
    guard let paused = holdPausedForLeave, var timer = hold, timer.id == paused,
      timer.endsAt == nil, !holdLog.isSaving, !holdLog.needsRetry
    else { return }
    timer.endsAt = .now.addingTimeInterval(Double(timer.left))
    hold = timer
  }

  private func discardWorkout(_ basis: WorkoutDraftBasis) async {
    guard !finishingWorkout, matchesCurrentWorkout(basis),
      drafts.isEmpty || matchesCurrentWorkout(draftBasis)
    else {
      return
    }
    if await model.discardActive(expecting: basis) { model.workoutPresented = false }
  }

  private func finishWorkout(_ basis: WorkoutDraftBasis, watchEndID: UUID? = nil) async {
    guard !finishingWorkout, matchesCurrentWorkout(basis), canLeaveTimedSet() else { return }
    finishingWorkout = true
    focusedField = nil
    defer { finishingWorkout = false }
    guard await saveDrafts(), drafts.isEmpty, matchesCurrentWorkout(basis) else { return }
    if let watchEndID {
      await model.finishAfterWatchEnd(expecting: basis, requestID: watchEndID) { drafts.isEmpty }
    } else {
      await model.finish(expecting: basis) { drafts.isEmpty }
    }
  }

  private func closeWorkout() async {
    guard !finishingWorkout, canLeaveTimedSet() else { return }
    if await saveDrafts(), !finishingWorkout, drafts.isEmpty {
      // Any earlier failure was already shown inline here; don't
      // replay it as an alert once the workout screen closes.
      model.errorMessage = nil
      model.workoutPresented = false
    }
  }

  private func discardHold() {
    if let timer = hold { holdLog.cancel(timer.id) }
    hold = nil
    model.haptic(.stopped)
  }

  private func finishMessage(_ session: WorkoutSession) -> String {
    WorkoutView.finishMessage(
      completed: WorkoutEngine.completedSets(session), total: WorkoutEngine.totalSets(session),
      watchRecording: model.willRequestWatchEnd(for: session))
  }

  /// Short enough not to scroll at large text (HIG Alerts): the counts and the
  /// one consequence. The Health result belongs on the receipt, once it's known.
  nonisolated static func finishMessage(completed: Int, total: Int, watchRecording: Bool) -> String
  {
    var text =
      completed == 0
      ? "No sets are done yet."
      : "\(completed) of \(setCount(total)) done."
    let unfinished = total - completed
    if completed > 0, unfinished > 0 {
      text += unfinished == 1 ? " The unfinished set won't count." : " Unfinished sets won't count."
    }
    if watchRecording { text += " FORMA asks your Apple Watch to end its recording." }
    return text
  }

  private func discardMessage(_ session: WorkoutSession) -> String {
    let done = WorkoutEngine.completedSets(session)
    var text =
      done == 0
      ? "This deletes the workout."
      : "This deletes the workout and its \(setCount(done)) completed."
    if model.willRequestWatchEnd(for: session) {
      text += " FORMA asks your Apple Watch to discard its recording."
    }
    return text + " Your routines and finished workouts stay saved."
  }

  /// Closing the view would discard its stopwatch state. A failed timed-set
  /// save needs an explicit retry or cancellation before that can happen.
  private func canLeaveTimedSet() -> Bool {
    guard !holdLog.needsRetry, !holdLog.isSaving else {
      flag("Your timed set is not saved. Retry or cancel it before closing or finishing.")
      return false
    }
    return true
  }

  /// Shows why something was refused. A failure in one set marks that set and
  /// puts the keyboard on the field to fix.
  private func flag(_ message: String, in failure: SetDraftFailure? = nil) {
    guard let failure else {
      validation = DraftIssue(message: message)
      return
    }
    validation = DraftIssue(rowKey: failure.rowKey, field: failure.field, message: message)
    if let field = failure.field { focusedField = "\(failure.rowKey)-\(field)" }
  }

  private func flag(_ error: Error) {
    flag(error.localizedDescription, in: error as? SetDraftFailure)
  }

  private func applyDrafts(
    _ submitted: [String: SetDraft], basis: WorkoutDraftBasis?,
    typedAgainst layout: [String: Int], to value: inout Workspace
  ) throws {
    try Self.applyDrafts(
      submitted, basis: basis, generation: model.workoutReloadGeneration,
      typedAgainst: layout, locale: locale, to: &value)
  }

  private func acknowledgeDrafts(_ submitted: [String: SetDraft], basis: WorkoutDraftBasis?) {
    guard draftBasis == basis else { return }
    drafts = retainingUnacknowledgedDrafts(drafts, acknowledged: submitted)
    draftLabels = draftLabels.filter { drafts[$0.key] != nil }
    if drafts.isEmpty { draftBasis = nil }
  }

  /// How many sets each exercise of the active workout has. Drafts are keyed
  /// by set position. Checking the count also fences a queued local delete.
  nonisolated static func setLayout(_ workspace: Workspace?) -> [String: Int] {
    Dictionary(
      (workspace?.active?.exercises ?? []).map { ($0.id, $0.sets.count) },
      uniquingKeysWith: { first, _ in first })
  }

  /// Writes the captured drafts onto `value`'s active workout, set by position.
  ///
  /// A save can wait behind another one, and deleting a set moves every set
  /// after it up one. Drafts captured before that delete would then land on
  /// the set that moved into their slot (a completed set's logged weight
  /// silently replaced), so drafts typed against another layout are refused
  /// and stay pending; the delete renumbers them, and the next save applies
  /// them where they belong.
  nonisolated static func applyDrafts(
    _ submitted: [String: SetDraft], basis: WorkoutDraftBasis?, generation: UInt64,
    typedAgainst layout: [String: Int], locale: Locale, to value: inout Workspace
  ) throws {
    guard !submitted.isEmpty else { return }
    guard var session = value.active else { throw FormaError.noActiveWorkout }
    guard basis?.matches(value, generation: generation) == true, setLayout(value) == layout else {
      throw AppFailure(
        "Your sets changed while this was saving, so your typed values were kept for you to check. Save again to keep them."
      )
    }
    var unapplied = submitted
    for entry in session.exercises.indices {
      for set in session.exercises[entry].sets.indices {
        let key = "\(session.exercises[entry].id)-\(set)"
        // A text event started before a completion can arrive while SQLite is
        // saving. Its explicit pending draft must remain saveable afterwards;
        // value(from:) preserves the canonical completion flag.
        if let draft = unapplied.removeValue(forKey: key) {
          let original = session.exercises[entry].sets[set]
          do {
            session.exercises[entry].sets[set] = try draft.value(
              from: original, retainingSavedBlanks: true)
          } catch {
            throw SetDraftFailure(
              rowKey: key,
              field: draft.invalidField(for: original, locale: locale, retainingSavedBlanks: true),
              setNumber: set + 1, reason: error.localizedDescription)
          }
        }
      }
    }
    guard unapplied.isEmpty else {
      throw AppFailure("Some sets no longer exist. Your typed values are still unsaved.")
    }
    value.active = session
  }

  @discardableResult
  private func saveDrafts() async -> Bool {
    if drafts.isEmpty, !(await savesSettled()) { return false }
    guard !drafts.isEmpty else { return true }
    let submitted = drafts
    let basis = draftBasis
    let layout = Self.setLayout(model.workspace)
    do {
      guard let basis, var candidate = model.workspace else {
        return false
      }
      try applyDrafts(submitted, basis: basis, typedAgainst: layout, to: &candidate)
      // Even equal values must pass SQLite's revision check before the editor
      // acknowledges them. A remote write can arrive before the model reloads.
      if await model.commit(
        forActiveSession: basis.sessionID,
        { try applyDrafts(submitted, basis: basis, typedAgainst: layout, to: &$0) })
      {
        acknowledgeDrafts(submitted, basis: basis)
        validation = drafts.isEmpty ? nil : newerEditsIssue
        // Programmatic dismissal is allowed even with interactive dismissal
        // disabled, so callers must not close or finish over newer text.
        return drafts.isEmpty
      }
    } catch { flag(error) }
    return false
  }

  /// Waits for the saves in flight, so an action tapped during one (most
  /// last a frame or two, and nothing looks busy for the first 400 ms) runs
  /// right after it instead of being dropped without a word. Saves run one at
  /// a time, so waiting is the same order the store would use. Gives up after
  /// a few seconds; by then the screen has long shown that it is saving.
  private func savesSettled() async -> Bool {
    let deadline = ContinuousClock.now + .seconds(3)
    while model.busy, ContinuousClock.now < deadline {
      do { try await Task.sleep(for: .milliseconds(25)) } catch { return false }
    }
    return !model.busy
  }

  private var newerEditsIssue: DraftIssue {
    DraftIssue(message: "Newer edits are still unsaved. Choose Save edits to keep them.")
  }

  private func complete(basis: WorkoutDraftBasis, entry renderedEntry: SessionEntry, set: Int) async
  {
    // A tap during another save is queued behind it, not ignored: the target is
    // the state the person saw, so a second tap on the same set (or a Lock
    // Screen completion that landed first) finds it already there and changes
    // nothing.
    let submitted = drafts
    let submittedBasis = draftBasis
    let entryID = renderedEntry.id
    let layout = Self.setLayout(model.workspace)
    var changed = false
    do {
      guard var candidate = model.workspace, let session = candidate.active,
        matchesCurrentWorkout(basis), layout[entryID] == renderedEntry.sets.count,
        let entry = session.exercises.firstIndex(where: { $0.id == entryID }),
        session.exercises[entry].sets.indices.contains(set)
      else { return }
      try applyDrafts(submitted, basis: submittedBasis, typedAgainst: layout, to: &candidate)
      let wasDone = renderedEntry.sets[set].done
      let rowKey = draftKey(entry: session.exercises[entry], set: set)
      if !wasDone, let row = candidate.active?.exercises[entry].sets[set] {
        let exercise = model.exercise(session.exercises[entry].exerciseId)
        if row.hasBlankRequiredMeasurements(metric: exercise?.metric) {
          throw SetDraftFailure(
            rowKey: rowKey, field: SetRow.firstBlankField(row, metric: exercise?.metric),
            setNumber: set + 1, reason: "Enter the missing measurements to complete this set.")
        }
      }
      // A set reopened to fix a value keeps the rest already running.
      let rest: WorkoutEngine.RestTrigger = reopened.contains(rowKey) ? .onlyIfIdle : .always
      let saved = await model.commit(forActiveSession: session.id) { value in
        try model.requireWorkoutBasis(basis, in: value)
        guard let currentEntry = value.active?.exercises.firstIndex(where: { $0.id == entryID })
        else { throw AppFailure("This exercise has changed. Reopen it before editing its sets.") }
        // The tap names a set by position; a delete that landed first moved it.
        guard Self.setLayout(value)[entryID] == layout[entryID] else {
          throw AppFailure("The sets moved before this one could be ticked. Tick it again.")
        }
        try applyDrafts(submitted, basis: submittedBasis, typedAgainst: layout, to: &value)
        // The state the person saw decides the target. A Live Activity or Dynamic Island
        // "Complete set" that landed first leaves the set done; this tap never undoes it.
        let before = value.active?.exercises[currentEntry].sets[set].done
        value = try WorkoutEngine.setCompletion(
          in: value, entryIndex: currentEntry, setIndex: set, done: !wasDone, now: AppModel.now,
          catalog: model.catalog, rest: rest)
        changed = before != value.active?.exercises[currentEntry].sets[set].done
      }
      if saved {
        acknowledgeDrafts(submitted, basis: submittedBasis)
        // The completed row is now locked, so its field must give up focus. A
        // field the user moved on to while the commit was in flight keeps its
        // keyboard: fields are no longer disabled by `busy`.
        if drafts.isEmpty, focusedField?.hasPrefix(rowKey + "-") == true { focusedField = nil }
        validation = drafts.isEmpty ? nil : newerEditsIssue
        // A queued second tap that found the set already as wanted plays nothing.
        if changed, wasDone {
          reopened.insert(rowKey)
          model.haptic(.undone)
        } else if changed {
          reopened.remove(rowKey)
          feedback += 1
          announceRestStarted(set: set)
        }
      }
    } catch { flag(error) }
  }

  /// VoiceOver gets what the dock shows: a rest began, and for how long.
  private func announceRestStarted(set: Int) {
    guard let session = model.workspace?.active,
      WorkoutEngine.isResting(session, now: AppModel.now)
    else { return }
    let seconds = Int(WorkoutEngine.remainingRest(session, now: AppModel.now))
    AccessibilityNotification.Announcement(
      "Set \(set + 1) done. Rest \(WorkoutClock.spoken(seconds, locale: locale))."
    ).post()
  }

  private func addSet(basis: WorkoutDraftBasis, entryID: String) async {
    guard matchesCurrentWorkout(basis) else { return }
    guard await saveDrafts() else { return }
    let added = await model.commit(forActiveSession: basis.sessionID) { value in
      try model.requireWorkoutBasis(basis, in: value)
      guard let index = value.active?.exercises.firstIndex(where: { $0.id == entryID }),
        let last = value.active?.exercises[index].sets.last
      else { throw AppFailure("This exercise has changed. Reopen it before adding a set.") }
      var next = last
      next.done = false
      value.active?.exercises[index].sets.append(next)
    }
    if added { model.haptic(.added) }
  }

  // MARK: Filling and deleting sets

  /// The web's "Fill the remaining sets with what I type", stored on the
  /// profile and on unless turned off (`fillSets` in `src/storage.js`).
  private var fillSetsBinding: Binding<Bool> {
    Binding(
      get: { model.workspace?.profile.fillSets ?? true },
      set: { fill in
        Task {
          let saved = await model.commit { $0.profile.fillSets = fill }
          if saved { model.haptic(.selected) }
        }
      })
  }

  /// One keystroke in one set. With fill on, the later open sets that still
  /// show what this set showed follow it on screen (`SetFill.changes`, the
  /// web's `updateSetValue`); they save with the next save, as any draft does.
  private func editDraft(
    _ draft: SetDraft, set index: Int, of entry: SessionEntry, basis: WorkoutDraftBasis
  ) {
    // A late text event can still belong to the pre-refresh rows. Retain it
    // under that basis, without mixing it with a different workout's text.
    guard drafts.isEmpty || draftBasis == basis else { return }
    draftBasis = basis
    let keys = entry.sets.indices.map { draftKey(entry: entry, set: $0) }
    let exercise = model.exercise(entry.exerciseId)
    let metric = exercise?.metric
    let rows = entry.sets.indices.map {
      drafts[keys[$0]] ?? SetDraft(entry.sets[$0], locale: locale, metric: metric)
    }
    let changes = SetFill.changes(
      rows: rows, done: entry.sets.map(\.done), editing: index, to: draft,
      fill: model.workspace?.profile.fillSets ?? true, locale: locale)
    // The edited row is always written: a late keystroke on a set that was
    // completed meanwhile must stay pending, never be dropped.
    for (position, row) in changes {
      let key = keys[position]
      drafts[key] = row
      draftLabels[key] = (
        exercise?.name ?? entry.exerciseId,
        SetRow.fieldNames(exercise: exercise, perSide: entry.perSide, set: entry.sets[position])
      )
    }
  }

  private var setDeletionBinding: Binding<Bool> {
    Binding(get: { setDeletion != nil }, set: { if !$0 { setDeletion = nil } })
  }

  /// A completed set is confirmed before it goes; an open one goes at once.
  private func requestDelete(basis: WorkoutDraftBasis, entry: SessionEntry, set index: Int) {
    guard WorkoutEngine.canRemoveSet(entry), entry.sets.indices.contains(index) else { return }
    // The timer logs into a set by position; moving the sets under it would
    // log the hold into the wrong one.
    if let hold, hold.sessionID == basis.sessionID, hold.entryID == entry.id {
      flag("Log or cancel the timer before deleting a set of this exercise.")
      return
    }
    let deletion = SetDeletion(
      basis: basis, entryID: entry.id, index: index, set: entry.sets[index],
      count: entry.sets.count)
    if entry.sets[index].done {
      setDeletion = deletion
    } else {
      Task { await deleteSet(deletion) }
    }
  }

  /// Deletes the set, saving the drafts typed in the other sets with it. The
  /// deleted set's own unsaved text goes with the set. A delete asked for
  /// during another save waits behind it; it names the set it saw
  /// (`expecting`), so a second tap, or a set that moved meanwhile, deletes
  /// nothing and says so.
  private func deleteSet(_ deletion: SetDeletion) async {
    let rowKey = "\(deletion.entryID)-\(deletion.index)"
    guard matchesCurrentWorkout(deletion.basis) else { return }
    var submitted = drafts
    submitted[rowKey] = nil
    let submittedBasis = draftBasis
    guard drafts.isEmpty || matchesCurrentWorkout(submittedBasis) else { return }
    let layout = Self.setLayout(model.workspace)
    do {
      guard var candidate = model.workspace else {
        return
      }
      try applyDrafts(submitted, basis: submittedBasis, typedAgainst: layout, to: &candidate)
    } catch {
      flag(error)
      return
    }
    var refusal: Error?
    var alreadyGone = false
    let saved = await model.commit(
      forActiveSession: deletion.basis.sessionID, reportingFailure: false
    ) {
      value in
      // A second delete queued behind the first (a double tap on "Remove
      // set", say) finds the exercise's sets already changed: there is
      // nothing left to do, and nothing worth saying.
      if !deletion.basis.matches(value, generation: model.workoutReloadGeneration)
        || !WorkoutEngine.deletionStillApplies(
          in: value, entryID: deletion.entryID, setIndex: deletion.index, setCount: deletion.count)
      {
        alreadyGone = true
        throw CancellationError()
      }
      do {
        try applyDrafts(submitted, basis: submittedBasis, typedAgainst: layout, to: &value)
        value = try WorkoutEngine.removeSet(
          in: value, entryID: deletion.entryID, setIndex: deletion.index, expecting: deletion.set,
          catalog: model.catalog)
      } catch {
        refusal = error
        throw error
      }
    }
    guard saved else {
      // A refused delete is explained beside the sets; a failed save keeps
      // the screen's usual banner.
      if alreadyGone {
        return
      } else if let refusal {
        flag(refusal)
      } else if model.errorMessage == nil {
        model.errorMessage = "This set was not deleted. Your last saved workout is intact."
        model.haptic(.failed)
      }
      return
    }
    acknowledgeDrafts(submitted, basis: submittedBasis)
    if draftBasis == deletion.basis {
      drafts = Self.renumbered(drafts, entryID: deletion.entryID, deleting: deletion.index)
      draftLabels = Self.renumbered(
        draftLabels, entryID: deletion.entryID, deleting: deletion.index)
      if drafts.isEmpty { draftBasis = nil }
    }
    reopened = Set(
      reopened.compactMap {
        Self.renumberedKey($0, entryID: deletion.entryID, deleting: deletion.index)
      })
    // The fields of the deleted set and the ones after it have new keys.
    if let focused = focusedField,
      let row = Self.rowIndex(of: focused, entryID: deletion.entryID), row >= deletion.index
    {
      focusedField = nil
    }
    // The rows are drawn by position. Without a new identity, every row whose
    // set moved in with a different state would replay the tick animation.
    setLayoutGeneration += 1
    validation = drafts.isEmpty ? nil : newerEditsIssue
    model.haptic(.decreased)
    AccessibilityNotification.Announcement("Set \(deletion.index + 1) deleted.").post()
  }

  /// The set a row or field key ("<entry>-<set>" or "<entry>-<set>-<field>")
  /// names under `entryID`. Used only to let go of the keyboard, so reading a
  /// longer entry ID that starts with this one as a match costs nothing.
  nonisolated static func rowIndex(of key: String, entryID: String) -> Int? {
    let prefix = entryID + "-"
    guard key.hasPrefix(prefix) else { return nil }
    return Int(key.dropFirst(prefix.count).prefix { $0 != "-" })
  }

  /// Keys by set after set `index` of `entryID` is deleted: that set's entry
  /// goes, later sets move up one, and other exercises are untouched. Only
  /// "<entry>-<set>" keys are renumbered; an entry ID may itself contain dashes.
  nonisolated static func renumbered<Value>(
    _ values: [String: Value], entryID: String, deleting index: Int
  ) -> [String: Value] {
    var result: [String: Value] = [:]
    for (key, value) in values {
      if let moved = renumberedKey(key, entryID: entryID, deleting: index) { result[moved] = value }
    }
    return result
  }

  /// One key after the delete, or nil for the deleted set's own key.
  nonisolated static func renumberedKey(_ key: String, entryID: String, deleting index: Int)
    -> String?
  {
    let prefix = entryID + "-"
    guard key.hasPrefix(prefix), let set = Int(key.dropFirst(prefix.count)) else { return key }
    if set == index { return nil }
    return set > index ? "\(prefix)\(set - 1)" : key
  }

  private func holdTimer(basis: WorkoutDraftBasis, entry: SessionEntry, exercise: Exercise)
    -> some View
  {
    let unit = exercise.holdUnit
    let current = hold.flatMap {
      $0.sessionID == basis.sessionID && $0.entryID == entry.id ? $0 : nil
    }
    let openSet = entry.sets.firstIndex { !$0.done }
    let length =
      current?.length
      ?? HoldTimer.clamp(
        holdLengths[entry.id] ?? HoldTimer.defaultLength(for: entry, unit: unit), unit: unit)
    return HoldTimerCard(
      name: exercise.name,
      setNumber: (current?.setIndex ?? openSet).map { $0 + 1 },
      length: length, hold: current, unit: unit,
      otherHoldRunning: hold != nil && current == nil,
      saving: current != nil && holdLog.isSaving,
      pendingSeconds: current != nil ? holdLog.attempt?.seconds : nil,
      needsRetry: current != nil && holdLog.needsRetry,
      adjust: { delta in
        holdLengths[entry.id] = HoldTimer.clamp(length + delta, unit: unit)
        model.haptic(delta > 0 ? .increased : .decreased)
      },
      start: {
        guard matchesCurrentWorkout(basis), hold == nil, let openSet else { return }
        holdMessage = nil
        interruptedHoldSeconds = nil
        let timer = ActiveHold(
          basis: basis, entryID: entry.id, exerciseID: entry.exerciseId,
          setIndex: openSet, length: length, endsAt: .now.addingTimeInterval(Double(length)),
          left: length)
        guard holdLog.begin(timer.id) else { return }
        hold = timer
        model.haptic(.started)
      },
      pause: {
        guard !holdLog.isSaving, !holdLog.needsRetry,
          var timer = hold, timer.endsAt != nil
        else { return }
        timer.left = timer.remaining(at: .now)
        timer.endsAt = nil
        hold = timer
        model.haptic(.stopped)
      },
      resume: {
        guard !holdLog.isSaving, !holdLog.needsRetry,
          var timer = hold, timer.endsAt == nil
        else { return }
        timer.endsAt = .now.addingTimeInterval(Double(timer.left))
        hold = timer
        model.haptic(.started)
      },
      end: {
        guard !holdLog.isSaving, !holdLog.needsRetry, let timer = hold else { return }
        let held = timer.length - timer.remaining(at: .now)
        guard held >= unit.seconds else { return }
        Task { await logHold(timer, seconds: held) }
      },
      cancel: {
        guard !holdLog.isSaving else { return }
        // Effort worth keeping is confirmed first; a mis-tap seconds in is not.
        if holdLog.needsRetry || heldSeconds > 10 {
          holdDiscardConfirmation = true
        } else {
          discardHold()
        }
      },
      retry: {
        guard let timer = hold, let attempt = holdLog.attempt else { return }
        Task { await logHold(timer, seconds: attempt.seconds) }
      })
  }

  /// Logs the timed set (the first unfinished one if it was ticked meanwhile)
  /// and starts the programmed rest, exactly as ticking it would.
  private func logHold(_ timer: ActiveHold, seconds: Int) async {
    guard hold == timer,
      let attempt = holdLog.claim(holdID: timer.id, seconds: seconds)
    else { return }
    let submitted = drafts
    let submittedBasis = draftBasis
    let layout = Self.setLayout(model.workspace)
    var logged: (index: Int, count: Int)?
    let saved = await model.commit(forActiveSession: timer.sessionID) { value in
      try model.requireWorkoutBasis(timer.basis, in: value)
      try applyDrafts(submitted, basis: submittedBasis, typedAgainst: layout, to: &value)
      let result = try WorkoutEngine.logHold(
        in: value, entryID: timer.entryID, startedOn: timer.setIndex, seconds: attempt.seconds,
        now: AppModel.now, catalog: model.catalog)
      value = result.workspace
      logged = (result.setIndex, result.count)
    }
    guard saved, let logged else {
      // A finished hold must remain retryable when validation or storage fails.
      // Freeze its duration; correcting a draft must not add time to the effort.
      if holdLog.failed(attempt), var current = hold, current.id == timer.id {
        current.endsAt = nil
        current.left = max(0, current.length - attempt.seconds)
        hold = current
      }
      return
    }
    guard holdLog.acknowledged(attempt) else { return }
    if hold?.id == timer.id { hold = nil }
    acknowledgeDrafts(submitted, basis: submittedBasis)
    validation = drafts.isEmpty ? nil : newerEditsIssue
    feedback += 1
    // The web's audible cue: a short tone unless training sounds are muted.
    if model.workspace?.profile.muted == false { HoldTone.play() }
    let exercise = model.exercise(timer.exerciseID)
    let name = exercise?.name ?? timer.exerciseID
    let detail =
      exercise.map { HoldTimer.loggedText(count: logged.count, unit: $0.holdUnit) }
      ?? secondCount(attempt.seconds)
    let message = "\(name) set \(logged.index + 1) logged: \(detail)."
    holdMessage = message
    AccessibilityNotification.Announcement(message).post()
  }
}

/// The "Last time" line scans the whole journal. Keeping that scan in its own
/// view means a keystroke in a set field (which re-runs `WorkoutView.body`)
/// does not repeat it: this body re-runs only when the exercise, the session
/// or the journal itself changes.
private struct LastSetLabel: View {
  @Environment(AppModel.self) private var model
  let exerciseID: String
  let sessionID: String

  var body: some View {
    if let previous = WorkoutEngine.lastCompletedSet(
      for: exerciseID, in: model.history, excluding: sessionID)
    {
      Label(
        "Last time · \(measurementText(previous, exercise: model.exercise(exerciseID)))",
        systemImage: "clock.arrow.circlepath"
      )
      .font(.subheadline).foregroundStyle(FormaTheme.secondary)
    }
  }
}

private struct HoldTimerCard: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.locale) private var locale
  let name: String
  let setNumber: Int?
  let length: Int
  let hold: ActiveHold?
  let unit: HoldUnit
  let otherHoldRunning: Bool
  let saving: Bool
  let pendingSeconds: Int?
  let needsRetry: Bool
  let adjust: (Int) -> Void
  let start: () -> Void
  let pause: () -> Void
  let resume: () -> Void
  let end: () -> Void
  let cancel: () -> Void
  let retry: () -> Void

  var body: some View {
    Group {
      // One entry per second, ending exactly at the persisted deadline, so the
      // digits change once a second and land on 00:00 when the hold is up. The
      // smooth progress is drawn by its own timeline (HoldProgressBar).
      if let endsAt = hold?.endsAt, scenePhase == .active {
        TimelineView(CountdownSchedule(end: endsAt)) { context in panel(at: context.date) }
          .id(endsAt)
      } else {
        panel(at: .now)
      }
    }
    .padding(16)
    .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Hold timer for \(name)")
    .accessibilityIdentifier("hold-timer")
  }

  private func panel(at date: Date) -> some View {
    let remaining = pendingSeconds.map { max(0, length - $0) } ?? hold?.remaining(at: date)
    let shown = remaining ?? length
    let held = length - (remaining ?? length)
    let units = HoldTimer.loggedCount(seconds: held, unit: unit)
    let step = HoldTimer.step(unit)
    return VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline) {
        Label("Hold timer", systemImage: "timer")
          .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
        Spacer(minLength: 8)
        Text(WorkoutClock.text(shown, locale: locale))
          .font(.title.bold().monospacedDigit()).foregroundStyle(FormaTheme.primary)
          .modifier(NumericChange(value: shown, countsDown: true, perSecond: true))
          // A stable name, the time as the value, and the trait VoiceOver
          // polls a stopwatch readout by.
          .accessibilityLabel(hold == nil ? "Hold length" : "Hold remaining")
          .accessibilityValue(WorkoutClock.spoken(shown, locale: locale))
          .accessibilityAddTraits(.updatesFrequently)
          .accessibilityIdentifier("hold-remaining")
      }
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 10) { controls(step: step, units: units) }
        VStack(alignment: .leading, spacing: 10) { controls(step: step, units: units) }
      }
      .font(.subheadline.weight(.semibold))
      HoldProgressBar(
        hold: pendingSeconds == nil ? hold : nil,
        stepped: hold == nil ? 0 : min(1, Double(held) / Double(max(1, length))))
      Text(note).font(.footnote).foregroundStyle(FormaTheme.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  @ViewBuilder
  private func controls(step: Int, units: Int) -> some View {
    if saving {
      ProgressView("Saving timed set…")
        .frame(minHeight: 44)
        .accessibilityIdentifier("hold-saving")
    } else if needsRetry {
      Button(action: retry) {
        Text("Retry save").frame(minHeight: 44).contentShape(Rectangle())
      }
      .buttonStyle(.formaPrimaryCompact)
      .accessibilityIdentifier("hold-retry")
      Button(action: cancel) {
        Text("Cancel timed set").frame(minHeight: 44).contentShape(Rectangle())
      }
      .buttonStyle(.bordered)
      .accessibilityIdentifier("hold-cancel")
    } else if let hold {
      let running = hold.endsAt != nil
      Button(action: running ? pause : resume) {
        Label(running ? "Pause" : "Resume", systemImage: running ? "pause.fill" : "play.fill")
          .frame(minHeight: 44)
      }
      .buttonStyle(.bordered)
      .accessibilityLabel(running ? "Pause hold timer" : "Resume hold timer")
      .accessibilityIdentifier("hold-toggle")
      Button(action: end) {
        Label("End set", systemImage: "stop.fill").frame(minHeight: 44)
      }
      .buttonStyle(.bordered)
      .disabled(units < 1)
      .accessibilityLabel(
        "End set \(hold.setIndex + 1) now and log \(HoldTimer.loggedText(count: units, unit: unit))"
      )
      .accessibilityIdentifier("hold-end")
      Button(action: cancel) {
        Image(systemName: "xmark").frame(minWidth: 44, minHeight: 44)
      }
      .accessibilityLabel("Cancel hold timer without logging")
      .accessibilityIdentifier("hold-cancel")
    } else {
      Button {
        adjust(-step)
      } label: {
        Text("−\(step)").frame(minWidth: 44, minHeight: 44)
      }
      .buttonStyle(.bordered)
      .disabled(length <= HoldTimer.minimum(unit))
      .accessibilityLabel(
        "Shorter hold, \(max(HoldTimer.minimum(unit), length - step)) seconds"
      )
      // Voice Control: the visible "−5" as well as the name.
      .accessibilityInputLabels(["Minus \(step)", "Shorter hold"])
      Button {
        adjust(step)
      } label: {
        Text("+\(step)").frame(minWidth: 44, minHeight: 44)
      }
      .buttonStyle(.bordered)
      .disabled(length >= HoldTimer.maximum(unit))
      .accessibilityLabel("Longer hold, \(min(HoldTimer.maximum(unit), length + step)) seconds")
      .accessibilityInputLabels(["Plus \(step)", "Longer hold"])
      Button(action: start) {
        Label("Start", systemImage: "play.fill").frame(minHeight: 44)
      }
      .buttonStyle(.formaPrimaryCompact)
      .disabled(setNumber == nil || otherHoldRunning)
      .accessibilityLabel(
        setNumber.map { "Start \(length)-second hold for \(name) set \($0)" }
          ?? "All \(name) sets are logged"
      )
      .accessibilityIdentifier("hold-start")
    }
  }

  private var note: String {
    if saving { return "Your timed set is being saved. Completion appears after it is saved." }
    if needsRetry, let pendingSeconds {
      return
        "\(secondCount(pendingSeconds)) held, not saved. Correct any invalid fields, then retry."
    }
    guard let setNumber else { return "Every set is logged." }
    if hold != nil { return "Set \(setNumber) logs itself when time is up." }
    if otherHoldRunning { return "Another hold timer is running. End or cancel it first." }
    return unit.seconds == 1
      ? "Set \(setNumber): logs the time and starts your rest when it ends."
      : "Set \(setNumber): logs a rep for every \(unit.seconds) seconds and starts your rest when it ends."
  }
}

/// The hold's progress. At full motion it draws from the persisted deadline on
/// its own ~30 fps timeline, which runs only while the hold is counting down
/// and the app is active; otherwise (paused, minimal, off) it shows the
/// whole-second value the card already computed, with no easing.
private struct HoldProgressBar: View {
  @Environment(\.formaMotion) private var motion
  @Environment(\.scenePhase) private var scenePhase
  let hold: ActiveHold?
  let stepped: Double

  var body: some View {
    Group {
      if let hold, let endsAt = hold.endsAt, motion.allowsSpatialMotion {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: scenePhase != .active)) {
          context in
          let length = Double(max(1, hold.length))
          bar(min(1, max(0, 1 - endsAt.timeIntervalSince(context.date) / length)))
        }
      } else {
        bar(stepped)
      }
    }
    .accessibilityHidden(true)
  }

  private func bar(_ value: Double) -> some View {
    ProgressView(value: value).tint(FormaTheme.accent)
  }
}

private struct GuideSheet: View {
  @Environment(\.dismiss) private var dismiss
  let exercise: Exercise

  var body: some View {
    NavigationStack {
      GuideView(exercise: exercise)
        // A read-only guide has nothing to confirm: the standard close on the
        // leading edge (HIG Sheets), not a Done there.
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            if #available(iOS 26.0, *) {
              Button(role: .close) { dismiss() }
            } else {
              Button("Close") { dismiss() }
            }
          }
        }
    }
  }
}

typealias SetDraft = MeasurementDraft

/// The active workout's toolbar. On iOS 26 it is three Liquid Glass circles of
/// one size: close on the left, and on the right the actions menu set apart
/// from Finish. Finish is the screen's one key action, so it is the prominent
/// one: HIG Color asks for colour on the glass behind a primary action, never on
/// its label, so lime fills the circle and the flag (the bottom Finish
/// button's symbol) stays ink. Being a symbol rather than a text capsule keeps
/// it the same size as the others, which is why the owner dropped the earlier
/// prominent "Finish" text. Earlier systems keep the text buttons, at one size.
/// "Save & close" stays the close button's name, so VoiceOver says what it does.
private struct WorkoutToolbar: ViewModifier {
  let busy: Bool
  let close: () -> Void
  let discard: () -> Void
  let finish: () -> Void
  let saveDrafts: () -> Void
  /// Move the keyboard to the field before or after this one, nil at either end.
  let previousField: (() -> Void)?
  let nextField: (() -> Void)?
  /// The web's fill preference, saved on the profile.
  let fillSets: Binding<Bool>

  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content.toolbar {
        ToolbarItem(placement: .topBarLeading) {
          // The system weight, matching the ellipsis beside it.
          Button(action: close) {
            Image(systemName: "chevron.down")
          }
          .disabled(busy)
          .accessibilityLabel("Save & close")
          .accessibilityInputLabels(["Save and close", "Close"])
          .accessibilityHint("Keeps this workout open to resume later.")
        }
        ToolbarItem(placement: .topBarTrailing) { actions(symbol: "ellipsis") }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
          // A Label, not a bare Text, so the disabled state still draws.
          Button(action: finish) {
            Label("Finish workout", systemImage: "flag.checkered")
              .labelStyle(.iconOnly)
              .foregroundStyle(FormaTheme.ink)
          }
          .buttonStyle(.glassProminent)
          .tint(FormaTheme.lime)
          .accessibilityInputLabels(["Finish", "Finish workout"])
          .modifier(FinishIdentity(busy: busy))
        }
        keyboard
      }
    } else {
      content.toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Save & close", action: close).disabled(busy)
        }
        ToolbarItem(placement: .topBarTrailing) { actions(symbol: "ellipsis.circle") }
        ToolbarItem(placement: .topBarTrailing) {
          Button("Finish", action: finish).modifier(FinishIdentity(busy: busy))
        }
        keyboard
      }
    }
  }

  private func actions(symbol: String) -> some View {
    Menu {
      Toggle(isOn: fillSets) {
        Label("Fill the remaining sets with what I type", systemImage: "arrow.down.to.line")
      }
      .accessibilityIdentifier("fill-sets")
      Button("Discard workout", systemImage: "trash", role: .destructive, action: discard)
    } label: {
      Image(systemName: symbol)
    }
    .accessibilityLabel("Workout actions")
    .accessibilityIdentifier("workout-actions")
  }

  /// Previous and next walk the open sets' fields in reading order, so a set is
  /// logged without reaching back up the screen; Done saves.
  private var keyboard: some ToolbarContent {
    ToolbarItemGroup(placement: .keyboard) {
      Button {
        previousField?()
      } label: {
        Label("Previous field", systemImage: "chevron.up")
      }
      .disabled(previousField == nil)
      .accessibilityIdentifier("previous-field")
      Button {
        nextField?()
      } label: {
        Label("Next field", systemImage: "chevron.down")
      }
      .disabled(nextField == nil)
      .accessibilityIdentifier("next-field")
      Spacer()
      Button("Done", action: saveDrafts)
        .disabled(busy)
        .accessibilityIdentifier("save-workout-drafts")
    }
  }
}

private struct FinishIdentity: ViewModifier {
  let busy: Bool

  func body(content: Content) -> some View {
    content
      .accessibilityIdentifier("finish-workout")
      .accessibilityLabel("Finish workout")
      .disabled(busy)
  }
}

/// A single stroke lets the tick draw from its short arm to its tip within
/// the same transaction as the button fill. Restored sets start fully drawn.
private struct LoggedSetCheck: Shape {
  func path(in rect: CGRect) -> Path {
    Path { line in
      line.move(to: CGPoint(x: rect.minX + 0.08 * rect.width, y: rect.midY))
      line.addLine(to: CGPoint(x: rect.minX + 0.37 * rect.width, y: rect.minY + 0.8 * rect.height))
      line.addLine(to: CGPoint(x: rect.minX + 0.92 * rect.width, y: rect.minY + 0.18 * rect.height))
    }
  }
}

struct SetRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.formaMotion) private var motion
  @ScaledMetric(relativeTo: .body) private var minimumColumnWidth = 64.0
  @ScaledMetric(relativeTo: .title3) private var checkSize: CGFloat = 22
  let index: Int
  let entryIndex: Int
  let exercise: Exercise?
  let perSide: Bool
  let set: LoggedSet
  @Binding var draft: SetDraft
  let pendingChanges: Bool
  let busy: Bool
  let focusedField: FocusState<String?>.Binding
  let key: String
  /// Why this set can't be saved, shown under it with the field marked.
  var issue: DraftIssue?
  let complete: () -> Void
  /// Deletes this set; nil while it is the exercise's only one.
  var delete: (() -> Void)? = nil

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Group {
        if typeSize.isAccessibilitySize {
          stackedRow
        } else {
          // Every column is a caption over a 48 pt box, bottom-aligned, so the
          // set number, the fields and the complete button share one baseline
          // and one height. The row fills the card; ViewThatFits only checks
          // that it fits at its ideal width before choosing it.
          ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: 10) {
              setColumn
              measurementFields
              completionColumn
            }
            stackedRow
          }
        }
      }
      if let issue {
        Label(issue.message, systemImage: "exclamationmark.circle")
          .font(.footnote.weight(.medium)).foregroundStyle(FormaTheme.error)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("workout-validation")
      }
    }
    .padding(FormaSpacing.sm)
    .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
    .overlay {
      RoundedRectangle(cornerRadius: FormaRadius.card).strokeBorder(FormaTheme.line)
    }
    // The one animation of a set turning complete (or open again): the fill,
    // the check's colour, the outline and the set number change together in
    // one transaction, keyed to the committed value, so nothing runs ahead of
    // the save or lands a beat after the rest. Same frames in both states, so
    // the row never moves. Off at "Off", a fade at minimal.
    .formaAnimation(FormaMotion.state, value: set.done)
    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: FormaRadius.card))
    // Touch and hold a set to delete it. The workout screen is a scroll view,
    // not a List, so there is no system swipe; the visible "Remove set" under
    // the sets and VoiceOver's action cover the same ground.
    .contextMenu {
      if let delete {
        Button("Delete set \(index + 1)", systemImage: "trash", role: .destructive, action: delete)
          .accessibilityIdentifier("delete-set-\(entryIndex)-\(index)")
      }
    }
    // One summary per set, then its fields and the complete control inside it.
    .accessibilityElement(children: .contain)
    .accessibilityLabel(
      "Set \(index + 1), \(MeasurementText.spokenSummary(set, exercise: exercise)), "
        + (set.done ? "done" : "not done"))
  }

  /// VoiceOver reaches the row through its fields and its complete button, so
  /// each carries the delete action; the container itself takes no focus.
  private struct DeleteAction: ViewModifier {
    let number: Int
    let delete: (() -> Void)?

    func body(content: Content) -> some View {
      if let delete {
        content.accessibilityAction(named: "Delete set \(number)", delete)
      } else {
        content
      }
    }
  }

  private var stackedRow: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        setNumber
        Spacer()
        completionButton
      }
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 14) { measurementFields }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .top, spacing: 10) { measurementFields }
            .fixedSize(horizontal: true, vertical: false)
          VStack(alignment: .leading, spacing: 14) { measurementFields }
        }
      }
    }
  }

  private var setNumber: some View {
    Text("Set \(index + 1)").font(.subheadline.weight(.semibold).monospacedDigit())
      .foregroundStyle(FormaTheme.secondary).fixedSize()
  }

  /// The set number as a column: a "Set" caption over the number, centred in
  /// the same 48 pt band as the fields beside it.
  private var setColumn: some View {
    VStack(spacing: 6) {
      Text("Set").font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
      Text("\(index + 1)").font(.title3.weight(.bold).monospacedDigit())
        .foregroundStyle(set.done ? FormaTheme.accent : FormaTheme.primary)
        .frame(minWidth: 28, minHeight: Self.boxHeight)
    }
    .fixedSize()
    .accessibilityHidden(true)
  }

  /// The complete button under a "Done" caption, matching the field columns.
  private var completionColumn: some View {
    VStack(spacing: 6) {
      Text("Done").font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
        .accessibilityHidden(true)
      completionButton
    }
    .fixedSize()
  }

  /// The height of every input box in the row: fields and the complete button.
  static let boxHeight: CGFloat = 48
  /// The corner radius every box in the row shares.
  static let boxRadius: CGFloat = FormaRadius.field

  @ViewBuilder private var measurementFields: some View {
    ForEach(Self.fieldNames(exercise: exercise, perSide: perSide, set: set), id: \.self) {
      name in field(fieldLabel(name), value: fieldValue(name), name: name)
    }
  }

  /// The set's fields in reading order. The keyboard's previous/next buttons
  /// walk the same list, so the two never disagree.
  static func fieldNames(exercise: Exercise?, perSide: Bool, set: LoggedSet) -> [String] {
    let metric = exercise?.metric ?? ""
    let hasLoad = exercise?.loadType != "none" || set.weight > 0
    var names: [String] = []
    if exercise?.metric == "load_reps" || exercise == nil {
      names = (hasLoad ? ["weight"] : []) + (perSide ? ["left", "right"] : ["reps"])
    } else {
      let timed = ["duration", "duration_distance"].contains(metric)
      if timed { names.append("seconds") }
      if metric == "load_distance" || (timed && hasLoad) { names.append("weight") }
      if ["duration_distance", "load_distance"].contains(metric) { names.append("distance") }
    }
    // Web data can leave a field empty that native normally fills or hides.
    for (field, name) in blankFieldNames
    where set.isBlank(field) && (field != .reps || set.sides == nil) && !names.contains(name) {
      names.append(name)
    }
    return names
  }

  private static let blankFieldNames: [(SetField, String)] = [
    (.weight, "weight"), (.left, "left"), (.right, "right"), (.reps, "reps"),
    (.durationSeconds, "seconds"), (.distanceMeters, "distance"),
  ]

  static func firstBlankField(_ set: LoggedSet, metric: String? = nil) -> String? {
    if let (field, name) = blankFieldNames.first(where: { set.isBlank($0.0) }) {
      return field == .reps && set.sides != nil ? "left" : name
    }
    if metric == "duration" || metric == "duration_distance", set.durationSeconds == nil {
      return "seconds"
    }
    if metric == "load_distance" || metric == "duration_distance", set.distanceMeters == nil {
      return "distance"
    }
    return nil
  }

  private func fieldLabel(_ name: String, spoken: Bool = false) -> String {
    switch name {
    case "weight":
      let added = exercise?.loadType == "added"
      if spoken { return added ? "Added weight in kilograms" : "Weight in kilograms" }
      return added ? "Added kg" : "kg"
    case "left": return spoken ? "Left repetitions" : "Left reps"
    case "right": return spoken ? "Right repetitions" : "Right reps"
    case "seconds": return "Seconds"
    case "distance": return "Metres"
    default: return spoken ? "Repetitions" : "Reps"
    }
  }

  private func fieldValue(_ name: String) -> Binding<String> {
    switch name {
    case "weight": $draft.weight
    case "left": $draft.left
    case "right": $draft.right
    case "seconds": $draft.seconds
    case "distance": $draft.distance
    default: $draft.reps
    }
  }

  /// The mark follows the saved value, including updates from the Watch.
  /// Minimal motion cross-fades the whole mark. Off swaps it instantly.
  private var completionButton: some View {
    let size = min(checkSize, 32)
    return Button(action: complete) {
      ZStack {
        RoundedRectangle(cornerRadius: 4).strokeBorder(FormaTheme.accent, lineWidth: 1.5)
          .frame(width: 18, height: 18)
          .opacity(set.done ? 0 : 1)
        LoggedSetCheck()
          .trim(from: 0, to: set.done || !motion.allowsSpatialMotion ? 1 : 0)
          .stroke(
            FormaTheme.ink,
            style: StrokeStyle(lineWidth: size * 0.14, lineCap: .round, lineJoin: .round)
          )
          .frame(width: size, height: size)
          .opacity(set.done ? 1 : 0)
      }
      .frame(width: 56, height: Self.boxHeight)
      .contentShape(Rectangle())
      .background(
        set.done ? FormaTheme.lime : FormaTheme.canvas,
        in: RoundedRectangle(cornerRadius: Self.boxRadius)
      )
      .overlay {
        RoundedRectangle(cornerRadius: Self.boxRadius)
          .strokeBorder(set.done ? FormaTheme.accent : FormaTheme.fieldBorder)
      }
    }
    .buttonStyle(.plain).disabled(busy)
    .modifier(DeleteAction(number: index + 1, delete: delete))
    .accessibilityLabel("\(set.done ? "Undo" : "Complete") set \(index + 1)")
    .accessibilityValue(set.done ? "Completed" : "Not completed")
    .accessibilityHint(
      set.done ? "Makes this set editable again." : "Saves and completes this set on your iPhone."
    )
    .accessibilityIdentifier("complete-set-\(entryIndex)-\(index)")
  }

  private func field(_ label: String, value: Binding<String>, name: String) -> some View {
    let fieldID = "\(key)-\(name)"
    let isFocused = focusedField.wrappedValue == fieldID
    let hasIssue = issue?.field == name
    let locked = set.done && !pendingChanges
    let showField = !locked || isFocused || hasIssue
    return VStack(alignment: .leading, spacing: 6) {
      Text(label).font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
      TextField(label, text: value)
        .font(FormaFont.numeral(.title3, weight: .semibold))
        .foregroundStyle(FormaTheme.primary)
        .keyboardType(["reps", "left", "right"].contains(name) ? .numberPad : .decimalPad)
        .multilineTextAlignment(.center).frame(minHeight: Self.boxHeight)
        // Keep the text field mounted and its frame unchanged. Only its
        // surface recedes once the set is safely locked.
        .background(
          showField ? FormaTheme.canvas : FormaTheme.surface,
          in: RoundedRectangle(cornerRadius: Self.boxRadius)
        )
        .overlay {
          RoundedRectangle(cornerRadius: Self.boxRadius).stroke(
            hasIssue ? FormaTheme.error : isFocused ? FormaTheme.accent : FormaTheme.fieldBorder,
            lineWidth: isFocused || hasIssue ? 2 : 1
          )
          .opacity(showField ? 1 : 0)
        }
        .focused(focusedField, equals: fieldID)
        // Ordinary completed rows are locked. A late pre-completion text event
        // remains editable until it can be validated and acknowledged. Fields
        // are not disabled while a commit is in flight: a commit applies only
        // the drafts captured when it began, and edits typed meanwhile stay
        // pending (see `retainingUnacknowledgedDrafts`), so keeping the keyboard
        // up cannot lose or double a write. Only the completion button gates.
        .disabled(locked)
        .accessibilityLabel("Set \(index + 1), \(fieldLabel(name, spoken: true))")
        .modifier(DeleteAction(number: index + 1, delete: delete))
        .accessibilityIdentifier("set-value-\(entryIndex)-\(index)-\(name)")
    }.frame(minWidth: minimumColumnWidth, maxWidth: .infinity)
  }
}

struct ElapsedTime: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.locale) private var locale
  let startedAt: Double
  var body: some View {
    if scenePhase == .active {
      TimelineView(.periodic(from: .now, by: 1)) { context in elapsed(at: context.date) }
    } else {
      elapsed(at: .now)
    }
  }

  private func elapsed(at date: Date) -> some View {
    let seconds = max(0, Int(date.timeIntervalSince1970 - startedAt / 1_000))
    return Text(WorkoutClock.text(seconds, locale: locale))
      .font(FormaFont.numeral(.subheadline, weight: .semibold))
      .accessibilityLabel("Elapsed time")
      .accessibilityValue(WorkoutClock.spoken(seconds, locale: locale))
      .accessibilityAddTraits(.updatesFrequently)
  }
}

/// Now, then each whole second before `end` (so the digits turn exactly when a
/// second is used up), `end` itself, and one last entry just past it
/// (`Countdown.nextTick`). That last entry is what lands the display on zero:
/// the final entry used to be `end` itself, so a redraw that read the clock a
/// hair before the deadline showed "0:01" with nothing scheduled after it, and
/// the rest dock stayed there.
private struct CountdownSchedule: TimelineSchedule {
  let end: Date

  struct Entries: Sequence, IteratorProtocol {
    var cursor: Date?
    let end: Date

    mutating func next() -> Date? {
      guard let current = cursor else { return nil }
      cursor = Countdown.nextTick(after: current, end: end)
      return current
    }
  }

  func entries(from startDate: Date, mode: Mode) -> Entries {
    Entries(cursor: startDate, end: end)
  }
}

/// What the dock is showing. Presentation only: the engine still derives every
/// value from the persisted deadline.
private enum RestPhase: Equatable {
  case running, paused, over
}

/// Re-arms the end-of-rest cue when the persisted deadline changes or the app
/// leaves and re-enters the foreground.
private struct RestWatch: Equatable {
  let end: Double?
  let active: Bool
}

/// The rest ring: a track and an arc that shrinks toward the persisted
/// deadline. At full motion each per-second update glides over one linear
/// second to the value due at the next tick; at minimal and off it simply steps
/// once a second. Paused is a still, dimmed arc; over is an empty ring with a
/// check. The phases cross-fade.
private struct RestRing: View {
  @Environment(\.formaMotion) private var motion
  let progress: Double
  let phase: RestPhase

  var body: some View {
    ZStack {
      Circle().strokeBorder(FormaTheme.secondary.opacity(0.25), lineWidth: 3)
      Circle().inset(by: 1.5).trim(from: 0, to: progress)
        .stroke(
          phase == .paused ? FormaTheme.secondary : FormaTheme.accent,
          style: StrokeStyle(lineWidth: 3, lineCap: .round)
        )
        .rotationEffect(.degrees(-90))
        // A round cap would leave a dot at zero length.
        .opacity(progress > 0.001 ? 1 : 0)
        .animation(
          phase == .running && motion.allowsSpatialMotion ? .linear(duration: 1) : nil,
          value: progress)
      if phase == .over {
        Image(systemName: "checkmark").font(.caption2.weight(.bold))
          .foregroundStyle(FormaTheme.accent)
          .transition(motion.transition(.scale(scale: 0.6).combined(with: .opacity)))
      }
    }
    .animation(motion.animation(FormaMotion.state), value: phase)
    .accessibilityHidden(true)
  }
}

/// A save that failed, where the person is looking: above the rest dock, which
/// stays on screen however far the sets have scrolled. It names what happened
/// and is announced; the next successful save clears it.
private struct SaveFailureBanner: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    Group {
      if let failure = model.errorMessage {
        HStack(alignment: .top, spacing: 10) {
          Label(failure, systemImage: "exclamationmark.triangle.fill")
            .font(.footnote.weight(.medium)).foregroundStyle(FormaTheme.error)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
          Button {
            model.errorMessage = nil
          } label: {
            Text("Dismiss").font(.footnote.weight(.semibold))
              .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
          }
          .accessibilityIdentifier("workout-save-failure-dismiss")
        }
        .padding(.leading, 14).padding(.trailing, 4).padding(.vertical, 2)
        .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).stroke(FormaTheme.error, lineWidth: 1) }
        .padding(.horizontal, 16).padding(.top, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("workout-save-failure")
      }
    }
    .task(id: model.errorMessage) {
      if let failure = model.errorMessage { AccessibilityNotification.Announcement(failure).post() }
    }
  }
}

struct RestDock: View {
  @Environment(AppModel.self) private var model
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.locale) private var locale
  @ScaledMetric(relativeTo: .subheadline) private var ringSize = 22.0
  /// Counts rests that ran out while the dock was on screen. It changes exactly
  /// once per rest, so the haptic cannot fire again on a re-render.
  @State private var restCue = 0
  var compact = false
  /// A save has been running long enough to show (`WorkoutView.showsBusy`).
  var showsBusy = false

  var body: some View {
    let workspace = model.workspace
    let session = workspace?.active
    let visible = session.map { $0.restEnd != nil || $0.restPaused != nil } ?? false
    let restEnd = session?.restEnd
    let active = scenePhase == .active
    // The container always exists, so the dock can enter and leave inside it;
    // when empty it is zero-sized, exactly as the bare `if` was.
    VStack(spacing: 0) {
      if let workspace, let session, visible {
        let target = AppModel.RestControlTarget(
          owner: model.storeIdentity, revision: workspace.revision, sessionID: session.id)
        Group {
          // Tick only while a countdown is actually running, and stop at its
          // deadline. A paused or expired rest is static, so it no longer wakes
          // the dock once a second for the rest of the workout.
          if active, let restEnd = session.restEnd {
            TimelineView(CountdownSchedule(end: Date(timeIntervalSince1970: restEnd / 1_000))) {
              context in panel(session, target: target, at: context.date)
            }
            .id(restEnd)
          } else {
            panel(session, target: target, at: .now)
          }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .formaControlSurface()
        .padding(.horizontal, 16).padding(.vertical, 8)
        // Dimmed only for a save slow enough to notice. Disabling it for every
        // save blinked the whole dock on each tick of a set; a tap before then
        // queues behind the save in flight.
        .disabled(showsBusy)
        // A fade in place. The dock appears in the same moment the set fills,
        // often while the keyboard is going down: sliding it up from the bottom
        // edge while the bar itself rode down with the keyboard was a second,
        // opposing movement for one tap.
        .transition(motion.transition(.opacity))
      }
    }
    .animation(motion.animation(FormaMotion.reveal), value: visible)
    // The dock sits in the screen's bottom bar, outside the scroll view, so the
    // screen's identifier would otherwise be stamped onto every control here
    // (Pause read as "workout-screen", not "rest-toggle"). Its own container
    // keeps each control's identifier.
    .accessibilityElement(children: .contain)
    // One cue when a rest that was counting down reaches zero in front of the
    // user: a haptic and a VoiceOver announcement. The deadline is the
    // persisted timestamp. A rest that ended while the app was suspended, or
    // that was skipped, paused or extended, cues nothing here; the reminder
    // notification (RestReminder) covers a rest that ends out of sight.
    .task(id: RestWatch(end: restEnd, active: active)) {
      guard active, let restEnd else { return }
      let wait = restEnd / 1_000 - Date.now.timeIntervalSince1970
      guard wait > 0 else { return }
      try? await Task.sleep(for: .seconds(wait))
      guard !Task.isCancelled, Date.now.timeIntervalSince1970 - restEnd / 1_000 < 2 else {
        return
      }
      restCue += 1
      AccessibilityNotification.Announcement("Rest finished").post()
    }
    // Medium, to tell "go" apart from the light tap of logging a set.
    .sensoryFeedback(.impact(weight: .medium), trigger: restCue) { _, _ in model.hapticsEnabled }
  }

  // MARK: Pieces

  private func status(_ text: String, progress: Double, phase: RestPhase) -> some View {
    Label {
      Text(text).contentTransition(.opacity)
    } icon: {
      RestRing(progress: progress, phase: phase)
        .frame(width: ringSize, height: ringSize)
    }
    .animation(motion.animation(FormaMotion.state), value: phase)
    .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
    .accessibilityLabel(
      phase == .paused ? "Rest paused" : phase == .over ? "Rest finished" : "Rest timer")
  }

  private func timer(_ remaining: Int, font: Font) -> some View {
    ZStack(alignment: .trailing) {
      Text("10:00").hidden().accessibilityHidden(true)
      Text(WorkoutClock.text(remaining, locale: locale))
        .modifier(NumericChange(value: remaining, countsDown: true, perSecond: true))
        .accessibilityLabel("Rest remaining")
        .accessibilityValue(WorkoutClock.spoken(remaining, locale: locale))
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("rest-remaining")
    }
    .font(font).foregroundStyle(FormaTheme.primary)
  }

  private func apply(_ control: AppModel.RestControl, target: AppModel.RestControlTarget) {
    Task { await model.applyRestControl(control, target: target) }
  }

  /// The controls keep a 44 pt target inside the button's own label, so the
  /// whole square answers a tap, not just the glyph.
  private func pauseButton(_ target: AppModel.RestControlTarget, paused: Bool) -> some View {
    Button {
      apply(paused ? .resume : .pause, target: target)
    } label: {
      Image(systemName: paused ? "play.fill" : "pause.fill")
        .contentTransition(motion.allowsSpatialMotion ? .symbolEffect(.replace) : .opacity)
        .animation(motion.animation(FormaMotion.state), value: paused)
        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    .accessibilityLabel(paused ? "Resume rest" : "Pause rest")
    .accessibilityIdentifier("rest-toggle")
  }

  private func addButton(_ target: AppModel.RestControlTarget) -> some View {
    Button {
      apply(.addFifteen, target: target)
    } label: {
      Text("+15").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    .accessibilityLabel("Add 15 seconds to rest")
    .accessibilityInputLabels(["Plus 15", "Add 15 seconds"])
    .accessibilityIdentifier("rest-add")
  }

  private func skipButton(_ target: AppModel.RestControlTarget) -> some View {
    Button {
      apply(.skip, target: target)
    } label: {
      Text("Skip").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    .accessibilityLabel("Skip rest")
    .accessibilityIdentifier("rest-skip")
  }

  private func moreMenu(_ target: AppModel.RestControlTarget, paused: Bool) -> some View {
    Menu {
      Button(
        paused ? "Resume rest" : "Pause rest", systemImage: paused ? "play.fill" : "pause.fill"
      ) { apply(paused ? .resume : .pause, target: target) }
      Button("Add 15 seconds", systemImage: "plus") { apply(.addFifteen, target: target) }
    } label: {
      Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }
    .accessibilityLabel("More rest options")
    .accessibilityIdentifier("rest-more")
  }

  // MARK: Layout

  private func panel(
    _ session: WorkoutSession, target: AppModel.RestControlTarget, at date: Date
  ) -> some View {
    let now = date.timeIntervalSince1970 * 1_000
    let remaining = Int(ceil(WorkoutEngine.remainingRest(session, now: now)))
    let paused = session.restPaused != nil
    let phase: RestPhase = remaining == 0 ? .over : paused ? .paused : .running
    // Ring value, from the persisted timestamps only. Running at full motion it
    // leads by one second so the linear glide lands on each tick; the length is
    // the programmed rest of the exercise that started it (the session's own
    // rest stays the session default), and an extension past it keeps the ring full.
    let exact = session.restEnd.map { max(0, ($0 - now) / 1_000) } ?? session.restPaused ?? 0
    let lead = phase == .running && motion.allowsSpatialMotion ? max(0, exact - 1) : exact
    let progress = min(1, lead / Double(max(1, WorkoutEngine.restLength(session))))
    let label = phase == .paused ? "Rest paused" : "Rest"
    return Group {
      if phase == .over {
        // A finished rest keeps one compact row and one way to clear it.
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 10) {
            status("Rest done", progress: progress, phase: phase)
            Spacer(minLength: 8)
            dismissButton(target)
          }
          VStack(alignment: .leading, spacing: 4) {
            status("Rest done", progress: progress, phase: phase)
            dismissButton(target)
          }
        }
      } else if compact {
        AdaptiveMetricGroup {
          status("Rest", progress: progress, phase: phase)
          timer(remaining, font: .headline.monospacedDigit())
        }
      } else if typeSize.isAccessibilitySize {
        // The timer and the one action that matters stay; the rest go in a menu.
        VStack(alignment: .leading, spacing: 8) {
          status(label, progress: progress, phase: phase)
          timer(remaining, font: .title.bold().monospacedDigit())
          HStack(spacing: 12) {
            skipButton(target)
            moreMenu(target, paused: paused)
          }
        }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) {
            status(label, progress: progress, phase: phase)
            Spacer(minLength: 8)
            timer(remaining, font: .title2.bold().monospacedDigit())
            pauseButton(target, paused: paused)
            addButton(target)
            skipButton(target)
          }
          VStack(alignment: .leading, spacing: 4) {
            HStack {
              status(label, progress: progress, phase: phase)
              Spacer(minLength: 8)
              timer(remaining, font: .title2.bold().monospacedDigit())
            }
            HStack(spacing: 8) {
              pauseButton(target, paused: paused)
              addButton(target)
              skipButton(target)
              Spacer(minLength: 0)
            }
          }
        }
      }
    }
    .font(.subheadline.weight(.semibold)).buttonStyle(.plain)
  }

  private func dismissButton(_ target: AppModel.RestControlTarget) -> some View {
    Button {
      apply(.dismiss, target: target)
    } label: {
      Text("Dismiss").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
    }
    .foregroundStyle(FormaTheme.primary)
    .accessibilityIdentifier("rest-dismiss")
  }
}

struct SessionNotesView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var notes = ""
  @State private var original = ""
  @State private var sessionID: String?
  @State private var discardConfirmation = false
  @State private var failure: String?

  private var changed: Bool { notes != original }
  private var canSave: Bool { !model.busy && notes.utf16.count <= 10_000 && sessionID != nil }

  var body: some View {
    NavigationStack {
      Form {
        Section("Session notes") {
          TextEditor(text: $notes).frame(minHeight: 200)
            .accessibilityLabel("Session notes")
            .accessibilityIdentifier("session-notes-editor")
          Text("\(notes.utf16.count) / 10,000 characters").font(.caption).foregroundStyle(
            FormaTheme.secondary)
        }
        Text("Keep notes about your training. FORMA doesn't provide medical advice.").font(
          .footnote)
        if let failure { Text(failure).foregroundStyle(FormaTheme.error) }
      }
      .navigationTitle("A note to yourself").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            if changed { discardConfirmation = true } else { dismiss() }
          }
          .disabled(model.busy)
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { Task { await save() } }
            .disabled(!canSave)
            .accessibilityIdentifier("session-notes-save")
        }
      }
    }
    .interactiveDismissDisabled(changed || model.busy)
    // HIG Sheets: a swipe over unsaved changes asks, rather than rubber-banding
    // with no word of why.
    .background(
      DismissAttemptObserver {
        if changed, !model.busy { discardConfirmation = true }
      }
      .frame(width: 0, height: 0)
      .accessibilityHidden(true)
    )
    .confirmationDialog(
      "Save your notes?", isPresented: $discardConfirmation, titleVisibility: .visible
    ) {
      if canSave {
        Button("Save notes") { Task { await save() } }
          .accessibilityIdentifier("session-notes-save-confirm")
      }
      Button("Discard changes", role: .destructive) { dismiss() }
    }
    .onAppear {
      sessionID = model.workspace?.active?.id
      original = model.workspace?.active?.notes ?? ""
      notes = original
    }
  }

  private func save() async {
    guard let sessionID else { return }
    let submitted = notes
    failure = nil
    if await model.commit(forActiveSession: sessionID, { $0.active?.notes = submitted }) {
      original = submitted
      if notes == submitted {
        dismiss()
      } else {
        failure = "Newer notes are still unsaved. Tap Save to keep them."
      }
    } else {
      failure = model.errorMessage
      model.errorMessage = nil
    }
  }
}

/// Reports a swipe-to-dismiss that `interactiveDismissDisabled` refused.
/// SwiftUI has no hook for it, so this joins the sheet's presentation
/// controller and forwards every other delegate call to SwiftUI's own
/// delegate, which keeps the sheet's binding and dismiss rules working.
private struct DismissAttemptObserver: UIViewControllerRepresentable {
  let attempted: @MainActor () -> Void

  func makeUIViewController(context: Context) -> Controller { Controller() }

  func updateUIViewController(_ controller: Controller, context: Context) {
    controller.relay.attempted = attempted
  }

  final class Controller: UIViewController {
    let relay = Relay()

    override func viewDidAppear(_ animated: Bool) {
      super.viewDidAppear(animated)
      guard let presentation = presentationController, presentation.delegate !== relay else {
        return
      }
      relay.original = presentation.delegate
      presentation.delegate = relay
    }
  }

  /// Implements only the refused-swipe call and hands every other delegate
  /// selector to SwiftUI's delegate, so nothing else about the sheet changes.
  final class Relay: NSObject, UIAdaptivePresentationControllerDelegate {
    nonisolated(unsafe) weak var original: UIAdaptivePresentationControllerDelegate?
    var attempted: @MainActor () -> Void = {}

    func presentationControllerDidAttemptToDismiss(_ controller: UIPresentationController) {
      original?.presentationControllerDidAttemptToDismiss?(controller)
      attempted()
    }

    nonisolated override func responds(to selector: Selector!) -> Bool {
      super.responds(to: selector) || original?.responds(to: selector) == true
    }

    nonisolated override func forwardingTarget(for selector: Selector!) -> Any? {
      original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }
  }
}

struct WorkoutReceipt: View {
  @Environment(AppModel.self) private var model
  @Environment(TrainingNavigation.self) private var navigation
  /// Set when the Apple Watch didn't get the end request, so it may still be recording.
  @Environment(\.watchEndUnconfirmed) private var watchEndUnconfirmed
  @AccessibilityFocusState private var headlineFocused: Bool
  let session: WorkoutSession

  /// The "may still be recording" notice for the receipt itself: only when there is no Watch
  /// summary card, which shows it otherwise.
  nonisolated static func standaloneWatchNotice(hasSummary: Bool, notice: String?) -> String? {
    hasSummary ? nil : notice
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: FormaSpacing.xl) {
        HStack(spacing: FormaSpacing.lg) {
          // The seal plays the single success haptic after the save.
          CompletionSeal().dynamicTypeSize(...DynamicTypeSize.xxxLarge)
          VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
            Text(TrainingDate.label(TrainingDate.date(session), template: "d MMM yyyy"))
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            Text("Session saved on this iPhone")
              .font(.headline).foregroundStyle(FormaTheme.accent)
          }.fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, FormaSpacing.xs)
        Text(session.name)
          .font(FormaDisplayFont.font(size: 46, relativeTo: .largeTitle))
          .tracking(-0.4)
          .foregroundStyle(FormaTheme.primary)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
          .accessibilityFocused($headlineFocused)
          .formaReveal(order: 0)
        replayButton
        SessionReplayMetrics(session: session).formaReveal(order: 2)
        if let watch = session.watch {
          WatchSummaryCard(summary: watch).formaReveal(order: 3)
        }
        // No reading arrived, so there is no Watch card to carry the warning: say it here.
        if let notice = Self.standaloneWatchNotice(
          hasSummary: session.watch != nil, notice: watchEndUnconfirmed)
        {
          Label(notice, systemImage: "applewatch.slash")
            .font(.footnote).foregroundStyle(FormaTheme.error)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("receipt-watch-end-unconfirmed")
        }
        SessionPrintLink(art: SessionPrintArt(session))
        // Says what it does (HIG Writing: "Done" ends a flow); the toolbar
        // carries the same action where a modal's exit is expected.
        Button(action: done) {
          Text("Done")
        }
        .buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("receipt-done")
      }.padding(FormaSpacing.xl)
    }
    .background(FormaTheme.canvas)
    .navigationTitle("Session saved").navigationBarTitleDisplayMode(.inline)
    // Swipe-down is off for the workout cover, so the exit is in the toolbar
    // too, not only at the foot of the scroll (HIG Modality).
    .toolbar {
      ToolbarItem(placement: .confirmationAction) {
        if #available(iOS 26.0, *) {
          Button(role: .confirm, action: done)
            .accessibilityLabel("Done")
            .accessibilityIdentifier("receipt-done-toolbar")
        } else {
          Button("Done", action: done)
            .accessibilityIdentifier("receipt-done-toolbar")
        }
      }
    }
    .task {
      // After the cover's transition, so the focus move isn't lost to it.
      try? await Task.sleep(for: .milliseconds(600))
      guard !Task.isCancelled, model.workoutPresented else { return }
      headlineFocused = true
    }
    .accessibilityIdentifier("receipt-screen")
  }

  private var replayButton: some View {
    let map = WorkoutNavigation(session)
    let progress = "\(map.done) of \(setCount(map.total)) completed"
    let shape = RoundedRectangle(cornerRadius: FormaRadius.hero)
    return Button {
      // Open the saved log in the tab that owns it, so the next workout
      // can start from Replay after this cover closes.
      guard model.receipt?.id == session.id, model.widgetRoute == nil else { return }
      navigation.select(.progress)
      navigation.paths[.progress] = [.session(session.id)]
      done()
    } label: {
      VStack(alignment: .leading, spacing: FormaSpacing.sm) {
        HStack {
          Text("Session Replay").font(.caption.bold()).tracking(1).textCase(.uppercase)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: FormaSpacing.xs)
          Image(systemName: "arrow.up.right").font(.headline)
        }
        .foregroundStyle(FormaTheme.lime)
        Text(progress)
          .font(FormaDisplayFont.font(size: 30, relativeTo: .title))
          .foregroundStyle(.white)
          .fixedSize(horizontal: false, vertical: true)
          .formaReveal(order: 1)
        SetMap(counts: map.counts, completed: map.completed, onDark: true)
          .frame(height: FormaSpacing.xxl)
      }
      .padding(FormaSpacing.lg)
      .background(FormaTheme.heroInk, in: shape)
      .overlay { shape.strokeBorder(FormaTheme.boundary) }
      .contentShape(shape)
    }
    .buttonStyle(PressableCardStyle())
    .disabled(model.widgetRoute != nil)
    .accessibilityLabel("Session Replay")
    .accessibilityValue(progress)
    .accessibilityHint("Opens this workout in Progress")
    .accessibilityIdentifier("receipt-replay")
  }

  private func done() { model.workoutPresented = false }
}
