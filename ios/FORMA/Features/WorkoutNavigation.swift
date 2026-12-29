import FORMACore
import SwiftUI

/// The map is a projection of the current log. A reopened set, a Watch tick
/// or an added set changes the same counts used on the receipt.
struct WorkoutNavigation {
  let counts: [Int]
  let completed: [Int]
  var total: Int { counts.reduce(0, +) }
  var done: Int { completed.reduce(0, +) }

  init(_ session: WorkoutSession) {
    let progress = session.exercises.map(WorkoutEngine.setProgress)
    counts = progress.map { $0.total }
    completed = progress.map { $0.done }
  }

  /// The same movement may occur twice. Keep the occurrence the person
  /// chose, and resolve its position again after any pending saves.
  struct Destination {
    let basis: WorkoutDraftBasis
    let entryID: String

    func index(in workspace: Workspace?, generation: UInt64) -> Int? {
      guard basis.matches(workspace, generation: generation) else { return nil }
      return workspace?.active?.exercises.firstIndex { $0.id == entryID }
    }
  }
}

/// Each whole row is one target, even for movements with dozens of sets.
struct WorkoutNavigationRow: View {
  let index: Int
  let entry: SessionEntry
  let name: String
  let current: Bool
  let hasHold: Bool
  let select: () -> Void

  var body: some View {
    let progress = WorkoutEngine.setProgress(entry)
    let title = "\(index + 1). \(name)"
    let status = [
      current ? "Current" : nil,
      entry.groupId == nil ? nil : "Superset",
      hasHold ? "Hold timer" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
    let count = "\(progress.done) of \(progress.total) \(progress.total == 1 ? "set" : "sets") done"
    Button(action: select) {
      HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.sm) {
        Text("\(index + 1).")
          .font(FormaFont.numeral(.subheadline, weight: .semibold))
          .foregroundStyle(current ? FormaTheme.accent : FormaTheme.secondary)
          .frame(minWidth: FormaSpacing.lg, alignment: .trailing)
          .fixedSize()
        VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
          Text(name)
            .font(.body.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(FormaTheme.primary)
          if !status.isEmpty {
            Text(status).font(.caption.weight(.semibold)).foregroundStyle(FormaTheme.accent)
              .fixedSize(horizontal: false, vertical: true)
          }
          HStack(spacing: FormaSpacing.sm) {
            SetMap(counts: [progress.total], completed: [progress.done], onDark: false)
              .frame(height: FormaSpacing.xs)
            Text("\(progress.done)/\(progress.total)")
              .font(FormaFont.numeral(.caption, weight: .semibold))
              .foregroundStyle(FormaTheme.secondary)
              .fixedSize()
          }
        }
      }
      .padding(.vertical, FormaSpacing.xs)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityValue(status.isEmpty ? count : "\(count), \(status)")
    .accessibilityAddTraits(current ? .isSelected : [])
    .accessibilityIdentifier("workout-map-\(index)")
  }
}
