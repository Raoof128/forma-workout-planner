import Accessibility
import Charts
import FORMACore
import SwiftUI

struct ProgressViewScreen: View {
  @Environment(AppModel.self) private var model
  @Environment(TrainingNavigation.self) private var navigation

  var body: some View {
    let history = model.history
    ScrollView {
      VStack(alignment: .leading, spacing: FormaSpacing.xl) {
        if let latest = history.first {
          NavigationLink(value: TrainingRoute.session(latest.id)) {
            SessionReplaySummary(session: latest, isLink: true)
          }
          .buttonStyle(PressableCardStyle())
          .accessibilityHint("Review each movement and compare earlier sets.")
          .accessibilityIdentifier("progress-latest-replay")
          .id(TabScrollAnchor.top)
          // The first replay already gives the exact lifetime figure.
          if history.count > 1 {
            let sets = history.reduce(0) { $0 + completedSets(in: $1) }
            AdaptiveMetricGroup {
              MetricValue(value: "\(history.count)", label: "Workouts")
              MetricValue(value: "\(sets)", label: "Completed sets")
            }
            .formaReveal(order: 0)
          }
          VolumeChart(sessions: Array(history.prefix(8).reversed()))
          let watchTotals = WatchTotals(history)
          if watchTotals.workouts > 0 {
            WatchTotalsCard(
              totals: watchTotals,
              energyRecorded: history.contains { $0.watch?.activeEnergyKcal != nil })
          }
          LazyVStack(alignment: .leading, spacing: 0) {
            Text("Training journal").font(FormaDisplayFont.font(size: 36, relativeTo: .title))
              .accessibilityAddTraits(.isHeader)
              .accessibilityLabel("Training journal, \(countPhrase(history.count, "workout"))")
              .accessibilityIdentifier("progress-journal-heading")
              .padding(.bottom, FormaSpacing.xs)
            ForEach(history) { session in
              Divider()
              NavigationLink(value: TrainingRoute.session(session.id)) {
                JournalRow(session: session)
              }
              .buttonStyle(PressableCardStyle())
              .accessibilityHint("Opens Session Replay.")
              .accessibilityIdentifier(
                session.id == latest.id ? "progress-journal-latest" : "progress-journal-row")
            }
          }
        } else {
          emptyHistory.id(TabScrollAnchor.top)
        }
      }.padding(FormaSpacing.lg)
    }
    .navigationTitle("Progress").navigationBarTitleDisplayMode(.inline)
    .formaTabRoot(.progress)
    .background(FormaTheme.canvas)
  }

  private var emptyHistory: some View {
    VStack(alignment: .leading, spacing: FormaSpacing.xl) {
      VStack(alignment: .leading, spacing: FormaSpacing.sm) {
        EditorialTitle(text: "Training journal")
        Text("No workouts yet").font(.headline)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("progress-empty")
        Text(
          "Finish a workout to see your set map in Session Replay. Repeat a movement to compare the two logs."
        )
        .foregroundStyle(FormaTheme.secondary)
      }
      if model.activeWorkoutName == nil, let routine = model.routines.first {
        // An outlined map is the saved plan. No scheduled set is counted as logged.
        let counts = routine.exercises.map(\.sets)
        let panel = RoundedRectangle(cornerRadius: FormaRadius.hero)
        VStack(alignment: .leading, spacing: FormaSpacing.md) {
          VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
            Text("Saved routine").font(.caption.weight(.bold)).tracking(1.3)
              .textCase(.uppercase).foregroundStyle(FormaTheme.lime)
            Text(routine.name).font(FormaDisplayFont.font(size: 38, relativeTo: .largeTitle))
              .foregroundStyle(.white).accessibilityAddTraits(.isHeader)
          }
          VStack(alignment: .leading, spacing: FormaSpacing.xs) {
            SetMap(
              counts: counts, completed: Array(repeating: 0, count: counts.count), onDark: true
            )
            .frame(height: 36)
            Text(
              "\(countPhrase(counts.count, "exercise")) · \(countPhrase(counts.reduce(0, +), "planned set"))"
            )
            .font(FormaFont.numeral(.subheadline, weight: .semibold)).foregroundStyle(.white)
          }
          Text("Fit this routine to the time and equipment you have.")
            .font(.subheadline).foregroundStyle(FormaTheme.heroDetail)
          ReplayCutLink(routineID: routine.id, onDark: true)
            .accessibilityIdentifier("progress-empty-cut")
        }
        .padding(FormaSpacing.lg)
        .background(FormaTheme.heroInk, in: panel)
        .overlay { panel.strokeBorder(FormaTheme.line) }
      }
      Button {
        navigation.paths[.today] = []
        navigation.select(.today)
      } label: {
        HStack(spacing: FormaSpacing.xs) {
          Text("Go to Today")
          Image(systemName: "arrow.right").accessibilityHidden(true)
        }
        .font(.headline).frame(minHeight: 44)
      }
      .accessibilityIdentifier("progress-empty-start")
    }
  }
}

/// Counts completed sets without allocating a filtered array per exercise.
private func completedSets(in session: WorkoutSession) -> Int {
  session.exercises.reduce(0) { total, entry in
    total + entry.sets.reduce(0) { $0 + ($1.done ? 1 : 0) }
  }
}

/// A workout's length for a journal row: nil when it was never recorded, so
/// the row leaves it out rather than claiming "0 min".
func durationPhrase(_ seconds: Double?) -> String? {
  guard let seconds, seconds >= 0, let minutes = Int(exactly: (seconds / 60).rounded(.down))
  else { return nil }
  return seconds < 60 ? "under 1 min" : "\(minutes) min"
}

/// One journal row. As its own view it re-evaluates only when its session
/// changes, not whenever the whole history list is rebuilt.
private struct JournalRow: View {
  @Environment(\.dynamicTypeSize) private var textSize
  @ScaledMetric(relativeTo: .caption) private var stampWidth: CGFloat = 64
  let session: WorkoutSession

  var body: some View {
    let date = TrainingDate.date(session)
    let stamp = TrainingDate.label(date, template: "d MMM yyyy HHmm")
    let sets =
      "\(completedSets(in: session)) of \(countPhrase(WorkoutEngine.totalSets(session), "set"))"
    HStack(spacing: FormaSpacing.md) {
      if !textSize.isAccessibilitySize {
        VStack(spacing: 0) {
          Text(TrainingDate.label(date, template: "dd"))
            .font(FormaDisplayFont.font(size: 38, relativeTo: .title2))
            .foregroundStyle(FormaTheme.accent)
          Text(TrainingDate.label(date, template: "MMM yyyy")).textCase(.uppercase)
            .font(.caption2.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
        }
        .frame(width: stampWidth)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(stamp)
      }
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        Text(textSize.isAccessibilitySize ? stamp : TrainingDate.label(date, template: "HHmm"))
          .font(FormaFont.numeral(.caption, weight: .semibold)).foregroundStyle(
            FormaTheme.secondary
          )
          .accessibilityHidden(!textSize.isAccessibilitySize)
        Text(session.name).font(.headline).foregroundStyle(FormaTheme.primary)
        Text([sets, durationPhrase(session.duration)].compactMap { $0 }.joined(separator: " · "))
          .font(.subheadline).monospacedDigit().foregroundStyle(FormaTheme.secondary)
        if let watch = session.watch {
          Label(
            watch.averageHeartRate.map { "Apple Watch · \($0) bpm average" } ?? "Apple Watch",
            systemImage: "applewatch"
          )
          .font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.accent)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
        .foregroundStyle(FormaTheme.secondary).accessibilityHidden(true)
    }
    .padding(.vertical, FormaSpacing.md).contentShape(Rectangle())
  }
}

struct MetricValue: View {
  @Environment(\.formaMotion) private var motion
  let value: String
  let label: String
  /// What VoiceOver says instead of an abbreviated label and value, such as
  /// "Average heart rate" and "128 beats per minute" for "128 / Average bpm".
  var spoken: (label: String, value: String)? = nil
  var body: some View {
    let metric = VStack(alignment: .leading, spacing: 6) {
      Text(value).font(FormaFont.numeral(.largeTitle))
        .foregroundStyle(FormaTheme.primary)
        // A new real total replaces the old one digit by digit at full motion,
        // cross-fades at minimal and swaps at once when off. Nothing between
        // the two values is ever drawn.
        .contentTransition(Self.transition(for: motion))
        .formaAnimation(FormaMotion.state, value: value)
      Text(label).font(.subheadline).foregroundStyle(FormaTheme.secondary)
    }
    if let spoken {
      metric.accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken.label).accessibilityValue(spoken.value)
    } else {
      metric.accessibilityElement(children: .combine)
    }
  }

  /// How a changing number is replaced at each motion level; `value` lets
  /// the full-motion roll count in the right direction.
  static func transition(for level: FormaMotionLevel, value: Double? = nil) -> ContentTransition {
    switch level {
    case .full: value.map { .numericText(value: $0) } ?? .numericText()
    case .minimal: .opacity
    case .off: .identity
    }
  }
}

struct VolumeChart: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.dynamicTypeSize) private var textSize
  @ScaledMetric(relativeTo: .body) private var chartHeight = 176.0
  /// The bars carry no text, so past this they only push the values list off
  /// screen at the largest text sizes.
  private static let maximumChartHeight = 320.0
  /// Flips once, when the chart first has data on screen. Only the chart's
  /// opacity follows it; bar heights are always the real volumes.
  @State private var marksShown = false
  /// The bar being touched, by session id. Touching a bar reads its value out
  /// above the chart; letting go returns to the latest workout.
  @State private var selectedID: String?
  let sessions: [WorkoutSession]

  /// Everything a session contributes to the chart, worked out once per render.
  /// `WorkoutEngine.volume` indexes the whole exercise catalogue on each call,
  /// and the chart, its axis, scale and value list used to call it (and parse
  /// the date) several times per session.
  private struct Bar: Identifiable {
    let id: String
    let index: Int
    let title: String
    let date: String
    let volume: Double
  }

  var body: some View {
    let catalog = model.catalog
    let bars: [Bar] = sessions.indices.map { index in
      let session = sessions[index]
      let date = TrainingDate.label(TrainingDate.date(session))
      return Bar(
        id: session.id, index: index, title: "\(date) · \(session.name)", date: date,
        volume: WorkoutEngine.volume(session, catalog: catalog))
    }
    let spokenCategories = Self.categories(bars.map(\.title))
    let peak = bars.map(\.volume).max() ?? 0
    let average = bars.isEmpty ? 0 : bars.map(\.volume).reduce(0, +) / Double(bars.count)
    VStack(alignment: .leading, spacing: FormaSpacing.md) {
      VStack(alignment: .leading, spacing: FormaSpacing.xs) {
        Text("Lifting volume")
          .font(FormaDisplayFont.font(size: 32, relativeTo: .title))
          .foregroundStyle(FormaTheme.primary)
          .accessibilityAddTraits(.isHeader)
        readout(bars)
      }
      Group {
        if peak == 0 {
          Text(
            "Only completed sets with weight and reps add lifting volume. Open Session Replay for your other measurements."
          )
          .font(.subheadline).foregroundStyle(FormaTheme.secondary)
        } else if bars.count == 1, let session = sessions.first {
          // One workout has no trend. Show what made up its total instead.
          FirstWorkoutLifts(session: session, total: peak)
        } else {
          chart(bars, spokenCategories: spokenCategories, peak: peak, average: average)
            .frame(height: min(chartHeight, Self.maximumChartHeight))
            .accessibilityLabel(
              "Lifting volume over your latest \(countPhrase(sessions.count, "workout"))"
            )
            .accessibilityValue(Self.summary(bars, peak: peak, average: average))
            .accessibilityChartDescriptor(
              VolumeChartDescriptor(
                categories: spokenCategories, volumes: bars.map(\.volume), peak: peak,
                average: average)
            )
            .formaAnimation(FormaMotion.state, value: selectedID)
            .onChange(of: selectedID) { _, id in
              if id != nil { model.haptic(.selected) }
            }
        }
      }
      // Bars are always drawn at their measured size. Only the selection
      // changes position, and the first appearance fades the whole plot in.
      .animation(nil, value: bars.map(\.volume))
      .opacity(marksShown || motion != .full || bars.count == 1 ? 1 : 0)
      .onAppear {
        guard !marksShown else { return }
        withFormaAnimation(motion, FormaMotion.reveal) { marksShown = true }
      }
      .accessibilityIdentifier("lifting-volume-chart")
      if bars.count > 1 && peak > 0 {
        HStack(spacing: FormaSpacing.xs) {
          Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: 24, y: 0))
          }
          .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
          .frame(width: 24, height: 1).accessibilityHidden(true)
          Text("Average \(Self.display(average)) kg × reps · \(countPhrase(bars.count, "workout"))")
        }
        .font(.footnote).monospacedDigit().foregroundStyle(FormaTheme.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          "Average of \(Self.spoken(average)) over \(countPhrase(bars.count, "workout"))"
        )
      }
      if peak > 0 {
        Text("Completed lifting sets only. Time, distance and carries are excluded.")
          .font(.caption).foregroundStyle(FormaTheme.secondary)
      }
      DisclosureGroup("Read chart values") {
        ForEach(bars) { bar in
          let value = "\(Self.display(bar.volume)) kg × reps"
          ViewThatFits(in: .horizontal) {
            HStack {
              Text(spokenCategories[bar.index])
              Spacer()
              Text(value)
                .monospacedDigit()
            }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 6) {
              Text(spokenCategories[bar.index])
              Text(value).monospacedDigit()
            }
          }.font(.subheadline).padding(.vertical, FormaSpacing.xs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenCategories[bar.index])
            .accessibilityValue(Self.spoken(bar.volume))
        }
      }.font(.subheadline)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(FormaSpacing.lg)
    .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
    .overlay { RoundedRectangle(cornerRadius: FormaRadius.card).strokeBorder(FormaTheme.line) }
  }

  /// A positive imported amount can be smaller than our two-decimal readout.
  /// Keep it distinguishable from a workout that has no lifting volume.
  static func display(_ volume: Double) -> String {
    if volume > 0 && volume < 0.01 { return "<" + 0.01.formatted() }
    return volume.formatted(.number.precision(.fractionLength(0...2)))
  }

  nonisolated static func spoken(_ volume: Double) -> String {
    let amount =
      volume > 0 && volume < 0.001 ? "less than \(0.001.formatted())" : volume.formatted()
    return "\(amount) kilogram repetitions"
  }

  /// The value above the chart: the touched bar, or the latest workout, with
  /// its change from the workout before it. Every number is a real total.
  @ViewBuilder private func readout(_ bars: [Bar]) -> some View {
    let focus = bars.first { $0.id == selectedID } ?? bars.last
    if let focus {
      let previous = focus.index > 0 ? bars[focus.index - 1].volume : nil
      let layout =
        textSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xxs))
        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: FormaSpacing.xs))
      VStack(alignment: .leading, spacing: FormaSpacing.xs) {
        layout {
          Text(Self.display(focus.volume))
            .font(FormaFont.numeral(.largeTitle)).foregroundStyle(FormaTheme.primary)
            .contentTransition(MetricValue.transition(for: motion, value: focus.volume))
          Text("kg × reps").font(.subheadline.weight(.semibold))
            .foregroundStyle(FormaTheme.secondary)
            .fixedSize(horizontal: true, vertical: false)
        }
        if bars.count > 1 {
          layout {
            Text(selectedID == nil ? "Latest · \(focus.date)" : focus.title)
              .lineLimit(textSize.isAccessibilitySize ? nil : 2)
            if let previous, previous > 0 {
              change(from: previous, to: focus.volume)
            }
          }
          .font(.footnote.weight(.medium)).foregroundStyle(FormaTheme.secondary)
        }
      }
      .formaAnimation(FormaMotion.state, value: focus.id)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(focus.title)
      .accessibilityValue(spokenReadout(volume: focus.volume, previous: previous))
      .accessibilityIdentifier("lifting-volume-readout")
    }
  }

  private func spokenReadout(volume: Double, previous: Double?) -> String {
    let amount = Self.spoken(volume)
    guard let previous, previous > 0 else { return amount }
    return amount + ". " + Self.changeSummary(from: previous, to: volume)
  }

  /// The change from the workout before, as a small capsule: an arrow and a
  /// whole percentage, with the direction in the words too ("Up 12% on
  /// previous"), so VoiceOver, which reads only the title, can tell a rise from
  /// a fall. Never colour alone.
  private func change(from previous: Double, to current: Double) -> some View {
    let percent = Self.changePercent(from: previous, to: current)
    let up = current >= previous
    return Label(
      Self.changeSummary(from: previous, to: current),
      systemImage: percent == 0 ? "equal" : up ? "arrow.up.right" : "arrow.down.right"
    )
    .labelStyle(.titleAndIcon)
    .font(.caption.weight(.bold))
    .foregroundStyle(up ? FormaTheme.accent : FormaTheme.secondary)
    .padding(.horizontal, 8).padding(.vertical, 3)
    .background((up ? FormaTheme.accent : FormaTheme.secondary).opacity(0.14), in: Capsule())
  }

  /// "Up 12% on previous", "Down 12% on previous" or "Same as before".
  nonisolated static func changeSummary(from previous: Double, to current: Double) -> String {
    guard let percent = changePercent(from: previous, to: current) else {
      return current >= previous ? "Higher than previous" : "Lower than previous"
    }
    guard percent != 0 else { return "Same as before" }
    return "\(percent > 0 ? "Up" : "Down") \(percent.magnitude)% on previous"
  }

  nonisolated private static func changePercent(from previous: Double, to current: Double) -> Int? {
    // A valid historical workout may have an arbitrarily small positive volume.
    let percent = ((current - previous) / previous * 100).rounded()
    return Int(exactly: percent)
  }

  private func chart(
    _ bars: [Bar], spokenCategories: [String], peak: Double, average: Double
  ) -> some View {
    let focusID = bars.first { $0.id == selectedID }?.id ?? bars.last?.id
    return Chart {
      ForEach(bars) { bar in
        BarMark(
          x: .value("Session", bar.id),
          y: .value("Lifting volume, kg times reps", bar.volume),
          width: .ratio(bars.count < 4 ? 0.42 : 0.64)
        )
        .foregroundStyle(barStyle(focused: bar.id == focusID))
        .cornerRadius(4, style: .continuous)
        // Focus is marked by shape as well as colour.
        .annotation(position: .top, spacing: 2) {
          if bar.id == focusID {
            Circle().fill(FormaTheme.lime)
              .overlay { Circle().strokeBorder(FormaTheme.ink, lineWidth: 2) }
              .frame(width: 12, height: 12).accessibilityHidden(true)
          }
        }
        .accessibilityLabel(Text(spokenCategories[bar.index]))
        .accessibilityValue(Text(Self.spoken(bar.volume)))
      }
      if bars.count > 1, average > 0 {
        RuleMark(y: .value("Average", average))
          .foregroundStyle(FormaTheme.secondary.opacity(0.7))
          .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
          .accessibilityHidden(true)
      }
    }
    .chartXSelection(value: $selectedID)
    .chartBackground { proxy in
      // Follow the focused category using the chart's own coordinates.
      // No mark is stretched or interpolated during a selection.
      GeometryReader { geometry in
        if let frame = proxy.plotFrame, let focusID,
          let x = proxy.position(forX: focusID), x.isFinite
        {
          let plot = geometry[frame]
          let column = plot.width / CGFloat(max(1, bars.count))
          RoundedRectangle(cornerRadius: FormaRadius.field)
            .fill(FormaTheme.accent.opacity(0.09))
            .frame(width: column * (bars.count < 4 ? 0.62 : 0.9), height: plot.height)
            .position(x: plot.minX + x, y: plot.midY)
            .animation(motion.allowsSpatialMotion ? FormaMotion.state : nil, value: focusID)
        }
      }
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
    .chartXAxis {
      AxisMarks(values: labelledBars(bars)) { value in
        AxisValueLabel {
          if let id = value.as(String.self), let bar = bars.first(where: { $0.id == id }) {
            Text(bar.date).font(.caption2)
          }
        }
      }
    }
    .chartYAxis {
      AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
          .foregroundStyle(FormaTheme.line)
        AxisValueLabel {
          if let volume = value.as(Double.self) {
            Text(volume.formatted(.number.notation(.compactName))).font(.caption2)
          }
        }
      }
    }
    .chartYScale(domain: 0...max(1, peak * 1.15))
  }

  /// The focused bar (touched, or the latest) is the accent with a marker
  /// above it; the others are `boundary`. Every bar is a real value, so each
  /// keeps at least 3:1 against the card in all four appearance variants
  /// (WCAG 1.4.11); focus is never shown by fading the rest.
  private func barStyle(focused: Bool) -> Color {
    focused ? FormaTheme.accent : FormaTheme.boundary
  }

  /// The bars that get a date under them: at most about four on a narrow screen
  /// or at large text sizes, always including the newest, so labels don't collide.
  private func labelledBars(_ bars: [Bar]) -> [String] {
    let count = bars.count
    let crowded = horizontalSizeClass == .compact || textSize.isAccessibilitySize
    guard crowded, count > Self.maximumLabels else { return bars.map(\.id) }
    let step = (count + Self.maximumLabels - 1) / Self.maximumLabels
    return stride(from: count - 1, through: 0, by: -step).reversed().map { bars[$0].id }
  }

  private static let maximumLabels = 4

  /// One spoken overview of the real values: the newest bar, the highest and
  /// the average line. Each bar is still reachable on its own with its date,
  /// name and volume.
  private static func summary(_ bars: [Bar], peak: Double, average: Double) -> Text {
    guard let latest = bars.last else { return Text("No completed lifting sets") }
    return Text(
      "Bar chart. Latest, \(latest.title), \(spoken(latest.volume)). Highest, \(spoken(peak)). Average, \(spoken(average))."
    )
  }

  /// The chart and values list use the same ordered labels. A fixed prefix
  /// keeps categories unique even when a workout name includes a number.
  nonisolated static func categories(_ titles: [String]) -> [String] {
    guard Set(titles).count != titles.count else { return titles }
    return titles.enumerated().map { index, title in
      "Workout \(index + 1), \(title)"
    }
  }
}

/// Show a single workout as its contributing lifts. Each rail spans that
/// workout's total. Long workouts keep the first three contributions visible
/// and combine the remaining ones without losing any of the volume.
private struct FirstWorkoutLifts: View {
  @Environment(AppModel.self) private var model
  let session: WorkoutSession
  let total: Double

  private struct Lift: Identifiable {
    let id: Int
    let name: String
    let volume: Double
  }

  private var lifts: [Lift] {
    let catalog = model.catalog
    let values = session.exercises.enumerated().compactMap { index, entry -> Lift? in
      guard let exercise = model.exercise(entry.exerciseId), exercise.metric == "load_reps" else {
        return nil
      }
      // Use the engine's existing completed-set and unit rules for each row.
      var one = session
      one.exercises = [entry]
      let volume = WorkoutEngine.volume(one, catalog: catalog)
      guard volume > 0 else { return nil }
      return Lift(id: index, name: "\(index + 1). \(exercise.name)", volume: volume)
    }
    guard values.count > 4 else { return values }
    let others = values.dropFirst(3)
    let combined = Lift(
      id: -1, name: "\(others.count) more exercises", volume: others.reduce(0) { $0 + $1.volume })
    return Array(values.prefix(3)) + [combined]
  }

  var body: some View {
    let contributions = lifts
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      ForEach(Array(contributions.enumerated()), id: \.element.id) { index, lift in
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          let amount = VolumeChart.display(lift.volume)
          ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.md) {
              Text(lift.name).fixedSize()
              Spacer(minLength: 0)
              Text(amount).monospacedDigit().fixedSize()
            }
            VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
              Text(lift.name)
              Text(amount).monospacedDigit()
            }
          }
          .font(.subheadline.weight(.semibold))
          GeometryReader { proxy in
            let share = min(1, max(0, lift.volume / total))
            ZStack(alignment: .leading) {
              Capsule().fill(FormaTheme.line)
              Capsule().fill(FormaTheme.accent).frame(width: proxy.size.width * CGFloat(share))
            }
          }
          .frame(height: FormaSpacing.xs).accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lift.name)
        .accessibilityValue(VolumeChart.spoken(lift.volume))
        .formaReveal(order: index)
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Lifting volume by exercise")
    .accessibilityValue(VolumeChart.spoken(total))
    .accessibilityChartDescriptor(
      VolumeChartDescriptor(
        categories: contributions.map(\.name), volumes: contributions.map(\.volume),
        peak: total, average: 0, byExercise: true))
  }
}

/// The volume chart as Audio Graphs and Chart Details describe it. Swift
/// Charts would otherwise build one from the plotted values, whose x-axis is
/// the sessions' ids.
struct VolumeChartDescriptor: AXChartDescriptorRepresentable {
  let categories: [String]
  let volumes: [Double]
  let peak: Double
  let average: Double
  var byExercise = false

  func makeChartDescriptor() -> AXChartDescriptor {
    let spoken: @Sendable (Double) -> String = {
      VolumeChart.spoken($0)
    }
    let x = AXCategoricalDataAxisDescriptor(
      title: byExercise ? "Exercise" : "Workout", categoryOrder: categories)
    let y = AXNumericDataAxisDescriptor(
      title: "Lifting volume", range: 0...max(1, peak), gridlinePositions: [],
      valueDescriptionProvider: spoken)
    let series = AXDataSeriesDescriptor(
      name: "Lifting volume", isContinuous: false,
      dataPoints: zip(categories, volumes).map { AXDataPoint(x: $0, y: $1) })
    return AXChartDescriptor(
      title: byExercise
        ? "Lifting volume by exercise"
        : "Lifting volume, \(countPhrase(categories.count, "workout"))",
      summary: byExercise
        ? "Share of the workout total, \(spoken(peak))."
        : "Bar chart of completed lifting sets, oldest first. Average \(spoken(average)). Highest \(spoken(peak)).",
      xAxis: x, yAxis: y, additionalAxes: [], series: [series])
  }
}

struct SessionDetailView: View {
  @Environment(AppModel.self) private var model
  private let sessionID: String

  init(session: WorkoutSession) {
    sessionID = session.id
  }

  init(sessionID: String) {
    self.sessionID = sessionID
  }

  var body: some View {
    Group {
      if let replay = SessionReplay(
        sessionID: sessionID, history: model.history, completionDate: { TrainingDate.date($0) })
      {
        SessionReplayView(replay: replay)
      } else {
        ContentUnavailableView(
          "This workout was removed", systemImage: "clock.arrow.circlepath",
          description: Text("It is no longer stored in your training history on this iPhone.")
        )
        .accessibilityIdentifier("removed-workout-detail")
      }
    }
    .background(FormaTheme.canvas)
    .navigationTitle("Workout details").navigationBarTitleDisplayMode(.inline)
  }
}

func measurementText(_ set: LoggedSet, exercise: Exercise?) -> String {
  MeasurementText.summary(set, exercise: exercise)
}
