import FORMACore
import Foundation

/// A start is a single decision, even if the paired Watch takes a while to respond.
/// The stored routine and the one-off workout have the same routine ID. Keeping
/// both values here lets us reject stale plans without losing the reviewed sets.
struct WorkoutStart: Identifiable, Equatable {
  let id = UUID()
  let source: Routine
  let routine: Routine
  let restSeconds: Int
  let owner: String
  let epoch: String
  let isCut: Bool

  init(
    source: Routine, cut: SessionCut? = nil, restSeconds: Int, owner: String, epoch: String
  ) throws {
    guard source.archivedAt == nil else { throw AppFailure(Self.changed) }
    if let cut {
      guard let result = cut.result, result.id == source.id,
        cut.counts.count == source.exercises.count
      else { throw AppFailure(Self.changed) }
      // Cuts may remove rows and sets. Never let an unrelated result with a
      // matching ID substitute load, target, order or exercise identity.
      var expected = source
      expected.minutes = result.minutes
      expected.exercises = []
      for (row, sets) in zip(source.exercises, cut.counts) {
        guard sets >= 0, sets <= row.sets else { throw AppFailure(Self.changed) }
        if sets > 0 {
          var retained = row
          retained.sets = sets
          expected.exercises.append(retained)
        }
      }
      guard !expected.exercises.isEmpty, expected == result else { throw AppFailure(Self.changed) }
      routine = result
    } else {
      routine = source
    }
    self.source = source
    self.restSeconds = restSeconds
    self.owner = owner
    self.epoch = epoch
    isCut = cut != nil
  }

  static let changed =
    "The routine or rest time changed. Go back and review the updated plan before starting."

  func matches(_ workspace: Workspace?, owner: String, epoch: String) -> Bool {
    guard self.owner == owner, self.epoch == epoch, let workspace,
      workspace.profile.restSeconds == restSeconds
    else { return false }
    return workspace.routines.first { $0.id == source.id } == source
  }
}
