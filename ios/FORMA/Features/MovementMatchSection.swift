import FORMACore
import SwiftUI

/// Present only in the routine picker. A choice goes back to its pending
/// selection, never directly to the routine or an active workout.
struct MovementMatchSelection {
  let chosenIDs: Set<String>
  let routineIDs: Set<String>
  let hasRoom: Bool
  let choose: @MainActor (Exercise) -> Void
}

struct MovementMatchSection: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  let exercise: Exercise
  let selection: MovementMatchSelection?
  let showPreview: (Exercise) -> Void

  @State private var options: [Exercise]?
  @State private var expanded = false

  var body: some View {
    if options?.isEmpty != true {
      Section {
        // Sibling buttons retain their own Voice Control names and identifiers.
        // A DisclosureGroup can propagate its identifier to every option.
        disclosureButton
        if expanded {
          if let options {
            VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
              Text("\(exercise.muscle) · \(tracking)")
                .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.primary)
              Text("Set targets separately for each exercise.")
                .font(.footnote).foregroundStyle(FormaTheme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            ForEach(options) { option in
              previewButton(option)
            }
          } else {
            ProgressView("Finding exercises")
          }
        }
      }
    }
  }

  private var disclosureButton: some View {
    Button {
      expanded.toggle()
    } label: {
      HStack(spacing: FormaSpacing.xs) {
        Image(systemName: "dumbbell.fill").font(.headline)
          .foregroundStyle(FormaTheme.accent).accessibilityHidden(true)
        Text("Explore other equipment")
          .font(FormaDisplayFont.font(size: 23, relativeTo: .headline))
          .foregroundStyle(FormaTheme.primary)
          .fixedSize(horizontal: false, vertical: true)
          .multilineTextAlignment(.leading)
        Spacer(minLength: 0)
        // Reserve the digit during the background lookup.
        Text((options?.count ?? 0).formatted())
          .font(FormaFont.numeral(.subheadline, weight: .semibold))
          .foregroundStyle(FormaTheme.secondary)
          .opacity(options == nil ? 0 : 1)
          .formaAnimation(FormaMotion.fade, value: options != nil)
        Image(systemName: "chevron.down")
          .font(.subheadline.bold()).foregroundStyle(FormaTheme.accent)
          .rotationEffect(.degrees(expanded ? 180 : 0))
          .animation(motion.allowsSpatialMotion ? FormaMotion.state : nil, value: expanded)
      }
      .frame(minHeight: 44).contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel("Explore other equipment")
    .accessibilityValue(disclosureValue)
    .accessibilityIdentifier("movement-matches-\(exercise.id)")
    .task(id: exercise.id) {
      guard options == nil else { return }
      let catalog = model.selectableExercises
      let source = exercise
      let found = await Task.detached(priority: .userInitiated) {
        MovementMatch.options(for: source, in: catalog)
      }.value
      guard !Task.isCancelled else { return }
      options = found
    }
  }

  private var disclosureValue: String {
    let state = expanded ? "Expanded" : "Collapsed"
    guard let options else { return state }
    return "\(state), \(exerciseCount(options.count))"
  }

  /// The matcher requires exact metric, load and side agreement. Show
  /// what that means without borrowing the original movement's targets.
  private var tracking: String {
    var fields = [String]()
    if exercise.loadType == "load" { fields.append("Weight") }
    if exercise.loadType == "added" { fields.append("Added weight") }
    switch exercise.metric {
    case "load_reps": fields.append("Reps")
    case "duration": fields.append("Time")
    case "duration_distance": fields.append(contentsOf: ["Time", "Distance"])
    case "load_distance": fields.append("Distance")
    default: break
    }
    if exercise.perSide { fields.append("Per side") }
    return fields.joined(separator: " · ")
  }

  private func previewButton(_ option: Exercise) -> some View {
    let inRoutine = selection?.routineIDs.contains(option.id) == true
    let chosen = selection?.chosenIDs.contains(option.id) == true
    return Button {
      showPreview(option)
    } label: {
      HStack {
        ExerciseLibraryRow(exercise: option, inRoutine: inRoutine, chosen: chosen)
        Spacer(minLength: 0)
        Image(systemName: chosen ? "checkmark.circle.fill" : "info.circle")
          .font(.title3).foregroundStyle(FormaTheme.accent)
      }
      .frame(minHeight: 44).contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(ExerciseLibraryView.spokenName(option))
    .accessibilityValue(inRoutine ? "Already in this routine" : "")
    .accessibilityAddTraits(chosen ? .isSelected : [])
    .accessibilityHint("Opens its technique guide.")
    .accessibilityIdentifier("movement-match-\(option.id)")
  }
}

/// The outer guide owns exactly one presenter. A List section can attach a
/// sheet to several reusable cells, which can dismiss their enclosing editor.
struct MovementMatchPresenter: ViewModifier {
  @Binding var preview: Exercise?
  let selection: MovementMatchSelection?
  let enabled: Bool

  @State private var pendingChoice: Exercise?

  @ViewBuilder
  func body(content: Content) -> some View {
    if enabled {
      content
        .sheet(item: $preview, onDismiss: finishPreview) { option in
          NavigationStack {
            GuideView(exercise: option, showsMatches: false)
              .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                  Button("Close") { preview = nil }
                }
                if let selection {
                  ToolbarItem(placement: .confirmationAction) {
                    chooseButton(option, selection: selection)
                  }
                }
              }
          }
        }
    } else {
      // The preview is a read-only guide, without a nested presenter.
      content
    }
  }

  private func chooseButton(_ option: Exercise, selection: MovementMatchSelection) -> some View {
    let chosen = selection.chosenIDs.contains(option.id)
    let title = chosen ? "Chosen" : selection.hasRoom ? "Choose" : "Full"
    return Button(title) {
      pendingChoice = option
      preview = nil
    }
    .modifier(ProminentConfirmation())
    .disabled(chosen || !selection.hasRoom)
    .accessibilityLabel(
      chosen
        ? "\(option.name) chosen" : selection.hasRoom ? "Choose \(option.name)" : "Routine full"
    )
    .accessibilityHint(
      chosen || !selection.hasRoom
        ? "" : "Returns to your choices. Tap Add to add them to the routine."
    )
    .accessibilityIdentifier("movement-choose-\(option.id)")
  }

  private func finishPreview() {
    // Wait for the modal to close before the picker pops its own guide.
    guard let pendingChoice else { return }
    self.pendingChoice = nil
    selection?.choose(pendingChoice)
  }
}
