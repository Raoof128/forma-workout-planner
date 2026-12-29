import FORMACore
import SwiftUI

/// Edits last only for this visit. A changed source invalidates the row indexes
/// a person pinned, even when the replacement routine has the same identifier.
struct SessionCutView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.formaMotion) private var motion
  @State private var source: Routine
  @State private var pinned: Set<Int> = []
  @State private var excluded: Set<String> = []
  @State private var minutes = 20
  @State private var starting = false
  @State private var explaining = false
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.verticalSizeClass) private var height
  let routine: Routine

  init(routine: Routine) {
    self.routine = routine
    _source = State(initialValue: routine)
  }

  var body: some View {
    Group {
      if source != routine {
        ContentUnavailableView {
          Label("Routine updated", systemImage: "arrow.triangle.2.circlepath")
        } description: {
          Text("Review the new exercise list and choose your pins again.")
        } actions: {
          Button("Use updated routine") {
            pinned.removeAll()
            excluded.removeAll()
            source = routine
          }
          .buttonStyle(.formaPrimaryCompact)
        }
      } else if model.activeWorkoutName != nil {
        ContentUnavailableView(
          "Workout in progress", systemImage: "figure.strengthtraining.traditional",
          description: Text("Resume your workout to finish it before starting another."))
      } else if let rest = model.workspace?.profile.restSeconds {
        editor(rest: rest)
      }
    }
    .navigationTitle("Session Cut")
    .navigationBarTitleDisplayMode(.inline)
    .background(FormaTheme.canvas)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button {
          explaining = true
        } label: {
          Image(systemName: "info.circle")
        }
        .accessibilityLabel("How time is estimated")
        .accessibilityIdentifier("cut-info")
      }
    }
    .sheet(isPresented: $explaining) { CutExplanation() }
    .onChange(of: model.activeWorkoutName) { _, active in
      if active != nil { dismiss() }
    }
  }

  private func editor(rest: Int) -> some View {
    let cut = SessionCut.make(
      routine: routine, catalog: model.catalog, restSeconds: rest, minutes: minutes,
      pinned: pinned, excludedEquipment: excluded)
    let stacked = type.isAccessibilitySize || height == .compact
    let gear = equipment
    let owner = model.storeIdentity
    let epoch = model.widgets.epoch
    return ScrollView {
      LazyVStack(alignment: .leading, spacing: FormaSpacing.xl) {
        CutSummary(routine: routine, cut: cut)
        budget
        if !gear.isEmpty { equipmentPicker(gear) }
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text("Keep full sets").font(.title2.bold()).accessibilityAddTraits(.isHeader)
          Text("Pin a movement to keep all its sets. Supersets stay together.")
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
        }
        ForEach(routine.exercises.indices, id: \.self) { index in
          let row = routine.exercises[index]
          CutMovementRow(
            index: index, row: row, exercise: model.exercise(row.exerciseId),
            retained: cut.result == nil ? nil : cut.counts[index],
            pinned: pinned.contains(index),
            excluded: excluded, toggle: { togglePin(index) })
        }
        Text("Your saved routine stays the same. Rest times and exercise targets are unchanged.")
          .font(.footnote).foregroundStyle(FormaTheme.secondary)
        if stacked { start(cut, rest: rest, owner: owner, epoch: epoch) }
      }
      .padding(FormaSpacing.lg)
      .disabled(starting)
    }
    .onChange(of: minutes) { _, _ in model.haptic(.selected) }
    .onChange(of: excluded) { _, _ in model.haptic(.selected) }
    .onChange(of: pinned) { _, _ in model.haptic(.selected) }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if !stacked {
        start(cut, rest: rest, owner: owner, epoch: epoch)
          .padding(.horizontal, FormaSpacing.lg).padding(.vertical, FormaSpacing.xs)
          .background(.bar)
      }
    }
  }

  private func start(_ cut: SessionCut, rest: Int, owner: String, epoch: String) -> some View {
    VStack(spacing: FormaSpacing.xs) {
      if let issue = cut.issue {
        // Identify only the spoken explanation. A compound Label also
        // exposes its decorative symbol to some accessibility clients.
        HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.xs) {
          Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
          Text(issue)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("cut-issue")
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(FormaTheme.error)
      }
      Button {
        guard !starting, cut.result != nil else { return }
        do {
          let request = try WorkoutStart(
            source: source, cut: cut, restSeconds: rest, owner: owner, epoch: epoch)
          starting = true
          Task {
            defer { starting = false }
            await model.requestStart(request)
          }
        } catch {
          model.reportFailure("Review your routine", WorkoutStart.changed)
        }
      } label: {
        HStack {
          if starting { ProgressView().tint(FormaTheme.ink) }
          Text("Start workout")
          Spacer()
          if let result = cut.result {
            Text("~\(result.minutes) min").monospacedDigit()
          }
        }
      }
      .buttonStyle(.formaPrimary)
      .disabled(model.busy || starting || cut.result == nil)
      .accessibilityIdentifier("cut-start")
      .accessibilityHint("Uses this version once and leaves the saved routine unchanged.")
    }
  }

  private var budget: some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      Stepper(value: $minutes, in: 5...180, step: 5) {
        Text("\(minutes) minutes").font(.title2.bold().monospacedDigit())
          .contentTransition(
            motion.allowsSpatialMotion ? .numericText(value: Double(minutes)) : .identity
          )
          .formaAnimation(FormaMotion.state, value: minutes)
          .foregroundStyle(FormaTheme.primary).fixedSize(horizontal: false, vertical: true)
      }
      .accessibilityLabel("Time available")
      .accessibilityValue("\(minutes) minutes")
      .accessibilityIdentifier("cut-stepper")
      HStack(spacing: FormaSpacing.xs) {
        ForEach([10, 20, 30, 45], id: \.self) { option in
          let selected = minutes == option
          Button {
            minutes = option
          } label: {
            Text("\(option)").font(.headline.monospacedDigit())
              .foregroundStyle(selected ? FormaTheme.ink : FormaTheme.primary)
              .frame(maxWidth: .infinity, minHeight: 44)
              .background(selected ? FormaTheme.lime : FormaTheme.surface, in: Capsule())
              .overlay {
                Capsule().strokeBorder(
                  selected ? FormaTheme.accent : FormaTheme.boundary,
                  lineWidth: selected ? 2 : 1)
              }
          }
          .buttonStyle(PressableCardStyle())
          .formaAnimation(FormaMotion.state, value: selected)
          .accessibilityLabel("\(option) minutes")
          .accessibilityAddTraits(selected ? .isSelected : [])
          .accessibilityIdentifier("cut-minutes-\(option)")
        }
      }
    }
  }

  private var equipment: [String] {
    var seen = Set<String>()
    return routine.exercises.flatMap { row in
      SessionCut.equipmentParts(model.exercise(row.exerciseId)?.equipment ?? "")
    }.filter { label in
      !["bodyweight", "none (bodyweight exercise)", "none"].contains(label.lowercased())
        && seen.insert(label).inserted
    }
  }

  private func equipmentPicker(_ gear: [String]) -> some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      Text("Unavailable equipment").font(.headline).accessibilityAddTraits(.isHeader)
      LazyVGrid(
        columns: [GridItem(.adaptive(minimum: type.isAccessibilitySize ? 250 : 142), spacing: 8)],
        alignment: .leading, spacing: FormaSpacing.xs
      ) {
        ForEach(gear.indices, id: \.self) { index in
          let item = gear[index]
          let off = excluded.contains(item)
          Button {
            if off { excluded.remove(item) } else { excluded.insert(item) }
          } label: {
            HStack(spacing: FormaSpacing.xs) {
              Image(systemName: off ? "minus.circle.fill" : "circle").accessibilityHidden(true)
              Text(item).fixedSize(horizontal: false, vertical: true)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(off ? FormaTheme.accent : FormaTheme.primary)
            .padding(.horizontal, FormaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.field))
            .overlay {
              RoundedRectangle(cornerRadius: FormaRadius.field)
                .strokeBorder(off ? FormaTheme.accent : FormaTheme.boundary, lineWidth: off ? 2 : 1)
            }
          }
          .buttonStyle(PressableCardStyle())
          .formaAnimation(FormaMotion.state, value: off)
          .accessibilityLabel(item)
          .accessibilityValue(off ? "Unavailable" : "Available")
          .accessibilityAddTraits(off ? .isSelected : [])
          .accessibilityIdentifier("cut-equipment-\(index)")
        }
      }
    }
  }

  /// Pinning any member pins its group. The same tap on any member unpins it.
  private func togglePin(_ index: Int) {
    let group = routine.exercises[index].groupId
    let indices = routine.exercises.indices.filter {
      $0 == index || (group != nil && routine.exercises[$0].groupId == group)
    }
    if pinned.contains(index) { pinned.subtract(indices) } else { pinned.formUnion(indices) }
  }
}

/// The dial depicts sets kept and the strip shows which movements retain them.
/// Neither is a countdown. All information remains available as text.
private struct CutSummary: View {
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.formaMotion) private var motion
  let routine: Routine
  let cut: SessionCut

  var body: some View {
    let counts = routine.exercises.map(\.sets)
    let total = counts.reduce(0, +)
    let kept = cut.counts.reduce(0, +)
    let before = (cut.originalSeconds + 59) / 60
    let after = cut.result?.minutes ?? 0
    let showDial = type <= .xLarge && total < 1000
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      if cut.result != nil {
        HStack(alignment: .center, spacing: FormaSpacing.xs) {
          VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
            Text(routine.name)
              .font(.headline).foregroundStyle(.white)
              .fixedSize(horizontal: false, vertical: true)
            Text("~\(after) min")
              .font(
                FormaDisplayFont.font(size: type.isAccessibilitySize ? 32 : 48, relativeTo: .title)
              )
              .foregroundStyle(FormaTheme.lime)
              .contentTransition(
                motion.allowsSpatialMotion ? .numericText(value: Double(after)) : .identity
              )
              .formaAnimation(FormaMotion.state, value: after)
            Text(kept == total ? "All sets fit your time." : "Full estimate ~\(before) min")
              .font(.subheadline).foregroundStyle(FormaTheme.heroDetail)
            if !showDial {
              Text("\(kept) of \(countPhrase(total, "set")) kept")
                .font(.headline.monospacedDigit()).foregroundStyle(.white)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if showDial {
            RetainedSetsDial(kept: kept, total: total)
              .frame(width: 100, height: 100)
          }
        }
        SetMap(counts: counts, completed: cut.counts, onDark: true).frame(height: 20)
        Text("Each block is one set. Filled sets stay.")
          .font(.footnote).foregroundStyle(FormaTheme.heroDetail)
      } else {
        Label("Adjust your selection", systemImage: "exclamationmark.circle")
          .font(.title3.bold()).foregroundStyle(FormaTheme.lime)
        Text(routine.name).font(.headline).foregroundStyle(.white)
        if let issue = cut.issue {
          Text(issue).font(.subheadline).foregroundStyle(FormaTheme.heroDetail)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(FormaSpacing.lg)
    .background {
      LinearGradient(
        colors: [FormaTheme.heroInk, Color(hex: 0x223023)], startPoint: .leading,
        endPoint: .topTrailing
      )
      .clipShape(RoundedRectangle(cornerRadius: FormaRadius.hero))
    }
    .overlay { RoundedRectangle(cornerRadius: FormaRadius.hero).strokeBorder(FormaTheme.line) }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Session estimate")
    .accessibilityValue(
      cut.issue
        ?? "\(routine.name), about \(after) minutes, \(countPhrase(kept, "set")) kept out of \(total). Full estimate \(before) minutes."
    )
    .accessibilityIdentifier("cut-summary")
  }
}

private struct RetainedSetsDial: View {
  @Environment(\.formaMotion) private var motion
  let kept: Int
  let total: Int

  var body: some View {
    let fraction = min(1, max(0, Double(kept) / Double(max(1, total))))
    ZStack {
      // The notches are a fixed scale. Only the arc travels with the count.
      Circle().trim(from: 0, to: 0.75)
        .stroke(FormaTheme.heroDetail.opacity(0.6), style: StrokeStyle(lineWidth: 4, dash: [1, 5]))
        .padding(2).rotationEffect(.degrees(135))
      Circle().trim(from: 0, to: 0.75)
        .stroke(.white.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .padding(10).rotationEffect(.degrees(135))
      Circle().trim(from: 0, to: 0.75 * fraction)
        .stroke(FormaTheme.lime, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .padding(10).rotationEffect(.degrees(135))
        .animation(motion.allowsSpatialMotion ? FormaMotion.reveal : nil, value: fraction)
      VStack(spacing: 0) {
        Text("\(kept)")
          .font(FormaDisplayFont.font(size: 30, relativeTo: .title3))
          .foregroundStyle(.white)
          .contentTransition(
            motion.allowsSpatialMotion ? .numericText(value: Double(kept)) : .identity
          )
          .formaAnimation(FormaMotion.state, value: kept)
        Text("of \(total)")
          .font(.caption.weight(.semibold).monospacedDigit())
          .foregroundStyle(FormaTheme.heroDetail)
      }
      .padding(.horizontal, 16)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      Text("SETS")
        .font(.caption2.bold()).tracking(1.2)
        .foregroundStyle(FormaTheme.lime)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
    .accessibilityHidden(true)
  }
}

private struct CutMovementRow: View {
  let index: Int
  let row: Prescription
  let exercise: Exercise?
  let retained: Int?
  let pinned: Bool
  let excluded: Set<String>
  let toggle: () -> Void

  private var preview: Prescription {
    var entry = row
    if let retained, retained > 0 { entry.sets = retained }
    return entry
  }

  private var change: String {
    let label = exercise?.equipment ?? ""
    if !excluded.isDisjoint(with: SessionCut.equipmentParts(label)) {
      return "Unavailable · \(label)"
    }
    guard let retained else { return countPhrase(row.sets, "set") }
    if retained == 0 {
      return row.groupId == nil ? "Left out for time" : "Superset left out"
    }
    return "\(retained) of \(countPhrase(row.sets, "set"))"
  }

  var body: some View {
    let name = exercise?.name ?? "Exercise \(index + 1)"
    Button(action: toggle) {
      HStack(alignment: .top, spacing: FormaSpacing.md) {
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text(name).font(.headline).foregroundStyle(FormaTheme.primary)
          if let exercise {
            Text(PrescriptionText.summary(preview, exercise: exercise, rest: nil))
              .accessibilityLabel(
                PrescriptionText.summary(preview, exercise: exercise, rest: nil, spoken: true)
              )
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
          }
          Text(change + (row.groupId != nil ? " · Superset" : ""))
            .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.accent)
        }
        .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        Image(systemName: pinned ? "pin.fill" : "pin")
          .font(.headline).foregroundStyle(pinned ? FormaTheme.ink : FormaTheme.accent)
          .frame(width: 44, height: 44)
          .background(pinned ? FormaTheme.lime : FormaTheme.surface, in: Circle())
          .formaAnimation(FormaMotion.state, value: pinned)
          .accessibilityHidden(true)
      }
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(PressableCardStyle())
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(pinned ? .isSelected : [])
    .accessibilityHint(pinned ? "Unpin full sets." : "Keep all sets for this movement or superset.")
    .accessibilityIdentifier("cut-pin-\(index)")
  }
}

private struct CutExplanation: View {
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: FormaSpacing.lg) {
          Text("How the cut works").font(.title2.bold()).accessibilityAddTraits(.isHeader)
          Text(
            "Unavailable equipment removes whole movements. Pin a movement to keep every set, including its superset partners. FORMA fits as many different movements as possible, then adds rounds in routine order."
          )
          Text("Time estimate").font(.title2.bold()).accessibilityAddTraits(.isHeader)
          Text(
            "The estimate includes programmed rests between sets and counts both sides. It uses the top of a rep range at 3 seconds per rep, the time target for timed sets, 10 seconds per legacy plank rep and 1 second per metre for loaded carries."
          )
          Text(
            "The minutes saved on a routine are a planning note. This estimate uses the actual sets. Allow extra time for setup and transitions. Keep your own pace."
          )
        }
        .padding(FormaSpacing.lg)
      }
      .navigationTitle("Session Cut")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
      }
    }
  }
}
