import FORMACore
import SwiftUI

/// An actual preview of the twenty-minute starting point. Planning runs only
/// when its inputs change, never on a clock tick or on the scrolling path.
struct TodayCutLink: View {
  @Environment(AppModel.self) private var model
  @Environment(\.dynamicTypeSize) private var type
  let routine: Routine
  @State private var preview: Preview?

  private struct Inputs: Equatable, Sendable {
    let routine: Routine
    let rest: Int
  }

  private struct Preview {
    let inputs: Inputs
    let cut: SessionCut
  }

  var body: some View {
    let key = Inputs(routine: routine, rest: model.workspace?.profile.restSeconds ?? 90)
    let cut = preview?.inputs == key ? preview?.cut : nil
    let detail = description(cut)
    NavigationLink(value: TrainingRoute.sessionCut(routine.id)) {
      HStack(spacing: FormaSpacing.md) {
        if !type.isAccessibilitySize {
          Image(systemName: "slider.horizontal.3")
            .font(.title2.weight(.semibold)).foregroundStyle(FormaTheme.accent)
            .frame(width: 40, height: 44)
            .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: FormaSpacing.xs) {
          Text("Session Cut").font(.headline).foregroundStyle(FormaTheme.primary)
          Text(detail)
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            .fixedSize(horizontal: false, vertical: true)
          if let cut, cut.result != nil {
            SetMap(counts: routine.exercises.map(\.sets), completed: cut.counts, onDark: false)
              .frame(height: 9)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: "chevron.right").foregroundStyle(FormaTheme.secondary)
          .accessibilityHidden(true)
      }
      .padding(FormaSpacing.md)
      .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
      .overlay { RoundedRectangle(cornerRadius: FormaRadius.card).strokeBorder(FormaTheme.line) }
    }
    .buttonStyle(PressableCardStyle())
    .accessibilityLabel("Session Cut")
    .accessibilityValue(detail)
    .accessibilityHint("Adjust time and equipment without changing your routine.")
    .accessibilityIdentifier("today-session-cut")
    .task(id: key) {
      let catalog = model.catalog
      let cut = await Task.detached(priority: .userInitiated) {
        SessionCut.make(
          routine: key.routine, catalog: catalog, restSeconds: key.rest, minutes: 20,
          pinned: [], excludedEquipment: [])
      }.value
      guard !Task.isCancelled else { return }
      preview = Preview(inputs: key, cut: cut)
    }
  }

  private func description(_ cut: SessionCut?) -> String {
    if let cut, let result = cut.result {
      let kept = cut.counts.reduce(0, +)
      let total = routine.exercises.reduce(0) { $0 + $1.sets }
      if kept < total {
        return "Short on time? Keep \(kept) of \(total) sets in about \(result.minutes) min."
      }
    }
    return "Adjust time and equipment for this workout."
  }
}

/// Keep set-by-set observation out of Today’s navigation and routine list.
struct ActiveSessionArtwork: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    if let session = model.workspace?.active {
      let map = WorkoutNavigation(session)
      VStack(alignment: .leading, spacing: FormaSpacing.xs) {
        SessionRack(counts: map.counts).frame(height: 132)
        SetMap(counts: map.counts, completed: map.completed, onDark: true)
          .frame(height: 12)
          .padding(.horizontal, FormaSpacing.lg)
        Text("\(map.done) of \(countPhrase(map.total, "set")) completed")
          .font(.subheadline.monospacedDigit().weight(.medium))
          .foregroundStyle(FormaTheme.heroDetail)
          .padding(.horizontal, FormaSpacing.lg)
      }
      .padding(.bottom, FormaSpacing.md)
    }
  }
}
