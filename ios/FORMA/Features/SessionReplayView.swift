import FORMACore
import SwiftUI

/// One saved result, with the same map in Progress and on the replay.
struct SessionReplaySummary: View {
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var textSize
  let session: WorkoutSession
  var isLink = false

  var body: some View {
    let date = TrainingDate.label(TrainingDate.date(session), template: "d MMM yyyy HHmm")
    let map = WorkoutNavigation(session)
    let result = "\(map.done) of \(countPhrase(map.total, "set")) completed"
    let panel = RoundedRectangle(cornerRadius: FormaRadius.hero)
    VStack(alignment: .leading, spacing: FormaSpacing.md) {
      HStack(alignment: .top, spacing: FormaSpacing.sm) {
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text("Session Replay").textCase(.uppercase)
            .font(.caption.weight(.bold)).tracking(1.3).foregroundStyle(FormaTheme.lime)
          Text(session.name)
            .font(FormaDisplayFont.font(size: 38, relativeTo: .largeTitle))
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(.white)
            .accessibilityHidden(true)
          Text(isLink ? "Latest · \(date)" : date)
            .font(.subheadline).monospacedDigit().foregroundStyle(FormaTheme.heroDetail)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if isLink {
          Image(systemName: "arrow.up.right")
            .font(.body.weight(.bold)).dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .foregroundStyle(FormaTheme.ink)
            .frame(width: 40, height: 40)
            .background(FormaTheme.lime, in: Circle())
        }
      }
      VStack(alignment: .leading, spacing: FormaSpacing.sm) {
        SetMap(counts: map.counts, completed: map.completed, onDark: true)
          .frame(height: 36)
        let layout =
          textSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: FormaSpacing.xs))
        layout {
          Text(result).foregroundStyle(.white)
            .font(FormaFont.numeral(.subheadline, weight: .semibold))
          if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
          Text(countPhrase(map.counts.count, "exercise"))
            .font(.footnote).foregroundStyle(FormaTheme.heroDetail)
        }
      }
    }
    .padding(FormaSpacing.lg)
    .background(FormaTheme.heroInk, in: panel)
    .overlay {
      if colorScheme == .dark { panel.strokeBorder(FormaTheme.boundary) }
    }
    .contentShape(panel)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "Session Replay, \(session.name), \(date), \(countPhrase(map.counts.count, "exercise"))"
    )
    .accessibilityValue(result)
  }
}

struct SessionReplayView: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  @State private var comparing = true
  let replay: SessionReplay

  var body: some View {
    let session = replay.session
    ScrollView {
      LazyVStack(alignment: .leading, spacing: FormaSpacing.xl) {
        SessionReplaySummary(session: session)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("session-replay-summary")
        SessionReplayMetrics(session: session).formaReveal(order: 0)
        SessionPrintLink(art: SessionPrintArt(session))
        if !replay.previous.isEmpty {
          Toggle(isOn: $comparing) {
            VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
              Text("Compare earlier sets").font(.headline)
              Text("Uses the last matching workout for each movement.")
                .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            }
          }
          .accessibilityIdentifier("session-replay-compare")
        }
        // Match the workout map's numbering, including repeated exercises.
        ForEach(Array(session.exercises.enumerated()), id: \.element.id) { index, entry in
          ReplayMovement(
            number: index + 1, entry: entry, exercise: model.exercise(entry.exerciseId),
            previous: comparing ? replay.previous[entry.id] : nil
          )
          .animation(motion.allowsSpatialMotion ? FormaMotion.reveal : nil, value: comparing)
        }
        if replay.previous.isEmpty {
          Text("Repeat a movement to compare sets across workouts.")
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
        }
        if let watch = session.watch { WatchSummaryCard(summary: watch) }
        if !session.notes.isEmpty {
          Text("Session notes").font(.headline).accessibilityAddTraits(.isHeader)
          Text(session.notes).font(.body).textSelection(.enabled)
        }
        if model.activeWorkoutName == nil, let routineID = session.routineId,
          let routine = model.routines.first(where: { $0.id == routineID })
        {
          VStack(alignment: .leading, spacing: FormaSpacing.sm) {
            Text("Next time").font(FormaDisplayFont.font(size: 32, relativeTo: .title))
              .accessibilityAddTraits(.isHeader)
            Text("Fit the current version of \(routine.name) to your time and equipment.")
              .foregroundStyle(FormaTheme.secondary)
            ReplayCutLink(routineID: routine.id)
              .accessibilityIdentifier("replay-session-cut")
          }
        }
        LocalSaveStatus(saving: false)
      }
      .padding(FormaSpacing.xl)
    }
  }
}

/// Receipt and Replay read the same duration and lifting volume.
struct SessionReplayMetrics: View {
  @Environment(AppModel.self) private var model
  @Environment(\.locale) private var locale
  let session: WorkoutSession

  var body: some View {
    let volume = WorkoutEngine.volume(session, catalog: model.catalog)
    AdaptiveMetricGroup {
      if let duration = session.duration, duration >= 0,
        let seconds = Int(exactly: duration.rounded(.down))
      {
        MetricValue(
          value: WorkoutClock.text(seconds, locale: locale), label: "Time",
          spoken: ("Duration", WorkoutClock.spoken(seconds, locale: locale)))
      }
      if volume.isFinite && volume > 0 {
        MetricValue(
          value: VolumeChart.display(volume),
          label: "Volume · kg × reps",
          spoken: ("Lifting volume", VolumeChart.spoken(volume)))
      }
    }
  }
}

struct ReplayCutLink: View {
  @Environment(AppModel.self) private var model
  let routineID: String
  var onDark = false

  var body: some View {
    NavigationLink(value: TrainingRoute.sessionCut(routineID)) {
      Label("Session Cut", systemImage: "slider.horizontal.3")
    }
    .buttonStyle(PrimaryButtonStyle(onDarkSurface: onDark))
    .disabled(model.busy)
    .accessibilityHint("Adjust the saved routine for one workout.")
  }
}

private struct ReplayMovement: View {
  @Environment(\.formaMotion) private var motion
  let number: Int
  let entry: SessionEntry
  let exercise: Exercise?
  let previous: SessionReplay.Comparison?

  var body: some View {
    let progress = WorkoutEngine.setProgress(entry)
    let name = exercise?.name ?? entry.exerciseId
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      Divider()
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.sm) {
          Text(number.formatted(.number.precision(.integerLength(2...))))
            .font(FormaFont.numeral(.subheadline, weight: .semibold))
            .foregroundStyle(FormaTheme.accent)
          Text(name)
            .font(FormaDisplayFont.font(size: 30, relativeTo: .title2))
            .foregroundStyle(FormaTheme.primary)
            .fixedSize(horizontal: false, vertical: true)
        }
        let status = "\(progress.done) of \(countPhrase(progress.total, "set")) completed"
        Text(status).font(FormaFont.numeral(.subheadline, weight: .semibold))
          .foregroundStyle(FormaTheme.secondary)
      }
      .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)

      if let target = SessionReplay.RepTarget(entry, exercise: exercise) {
        Text(targetLabel(target))
          .font(.subheadline.weight(.medium)).foregroundStyle(FormaTheme.accent)
      }
      // A wholly unfinished movement has no measurements to repeat.
      if progress.done > 0 || previous != nil {
        ReplayEvidence(exercise: exercise, sets: entry.sets, previous: previous?.entry.sets)
      }
      if let previous {
        let date = TrainingDate.label(previous.date, template: "d MMM yyyy HHmm")
        Text("Previous · \(date) · \(previous.name)")
          .font(.footnote).foregroundStyle(FormaTheme.secondary)
          .transition(motion.transition(.opacity.combined(with: .offset(y: -4))))
      }
    }
  }

  private func targetLabel(_ target: SessionReplay.RepTarget) -> String {
    let range = target.range
    let goal =
      range.lowerBound == range.upperBound
      ? countPhrase(range.lowerBound, "rep") : "\(range.lowerBound)–\(range.upperBound) reps"
    let side = target.perSide ? " per side" : ""
    let measure = range.lowerBound == range.upperBound ? "matched" : "in range"
    let result =
      target.completed == 0 ? "" : " · \(target.inRange) of \(target.completed) \(measure)"
    return "Target \(goal)\(side)\(result)"
  }
}

/// Align the actual set positions, including gaps. If a pair of measurements
/// cannot fit, use the same rows with the earlier value underneath.
private struct ReplayEvidence: View {
  @Environment(\.locale) private var locale
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.formaMotion) private var motion
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  let exercise: Exercise?
  let sets: [LoggedSet]
  let previous: [LoggedSet]?

  private struct Reading {
    let text: String
    let spoken: String

    init(_ text: String, spoken: String? = nil) {
      self.text = text
      self.spoken = spoken ?? text
    }
  }

  private struct Row: Identifiable {
    let id: Int
    let current: Reading
    let earlier: Reading?

    var spoken: String {
      guard let earlier else { return current.spoken }
      return "This workout, \(current.spoken). Previous, \(earlier.spoken)"
    }
  }

  var body: some View {
    let rows = (0..<max(sets.count, previous?.count ?? 0)).map { index in
      Row(
        id: index + 1, current: reading(sets, at: index),
        earlier: previous.map { reading($0, at: index) })
    }
    Group {
      if textSize.isAccessibilitySize || voiceOver {
        stacked(rows)
      } else {
        ViewThatFits(in: .horizontal) {
          table(rows).fixedSize(horizontal: true, vertical: false)
          stacked(rows)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(FormaSpacing.md)
    .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
    .font(.subheadline).monospacedDigit()
  }

  private func table(_ rows: [Row]) -> some View {
    Grid(alignment: .leading, horizontalSpacing: FormaSpacing.lg, verticalSpacing: FormaSpacing.sm)
    {
      GridRow {
        Text("Set")
        Text("This workout")
        if previous != nil { Text("Previous") }
      }
      .font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
      .accessibilityHidden(true)
      ForEach(rows) { row in
        GridRow(alignment: .firstTextBaseline) {
          Text("\(row.id)").foregroundStyle(FormaTheme.secondary)
          Text(row.current.text).fontWeight(.semibold).foregroundStyle(FormaTheme.primary)
          if let earlier = row.earlier {
            Text(earlier.text).foregroundStyle(FormaTheme.secondary)
              .transition(motion.transition(.opacity.combined(with: .offset(x: 6))))
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Set \(row.id)").accessibilityValue(row.spoken)
      }
    }
  }

  private func stacked(_ rows: [Row]) -> some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      ForEach(rows) { row in
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text("Set \(row.id)").font(.caption.weight(.semibold)).foregroundStyle(
            FormaTheme.secondary)
          Text(row.current.text).fontWeight(.semibold).foregroundStyle(FormaTheme.primary)
          if let earlier = row.earlier {
            Text("Previous · \(earlier.text)").foregroundStyle(FormaTheme.secondary)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Set \(row.id)").accessibilityValue(row.spoken)
      }
    }
  }

  private func reading(_ sets: [LoggedSet], at index: Int) -> Reading {
    guard sets.indices.contains(index) else { return Reading("No set") }
    let set = sets[index]
    guard set.done else { return Reading("Unfinished") }
    // Never guess the units of an unrecognised catalogue entry.
    guard let exercise,
      ["load_reps", "duration", "duration_distance", "load_distance"].contains(exercise.metric)
    else { return Reading("Completed") }
    return Reading(
      MeasurementText.summary(set, exercise: exercise, locale: locale),
      spoken: MeasurementText.spokenSummary(set, exercise: exercise, locale: locale))
  }
}
