import FORMACore

/// Set counts and superset numbers follow prescription order, so repeated
/// movements and missing catalogue entries each keep their slot.
struct RoutineBlueprint: Equatable, Sendable {
  let counts: [Int]
  let totalSets: Int
  let equipment: [String]
  let unknownEquipmentCount: Int
  let supersetNumbers: [Int?]
  let supersetCount: Int

  static func setCounts(for routine: Routine) -> [Int] {
    // The logger puts both sides in a single set. Count the prescription once.
    routine.exercises.map { (1...12).contains($0.sets) ? $0.sets : 0 }
  }

  /// The logger starts rest only on the last movement in a group. Unequal
  /// set counts are valid, so the grouping should never imply equal rounds.
  func continuesSuperset(at index: Int) -> Bool {
    guard supersetNumbers.indices.contains(index), let group = supersetNumbers[index],
      supersetNumbers.indices.contains(index + 1)
    else { return false }
    return supersetNumbers[index + 1] == group
  }

  init(routine: Routine, exercise: (String) -> Exercise?) {
    counts = Self.setCounts(for: routine)
    totalSets = counts.reduce(0, +)

    // Use the editor's adjacency rules on a copy, including for older plans.
    var entries = routine.exercises
    RoutineDraftRules.preserveValidGroups(&entries)
    var numbers: [String: Int] = [:]
    supersetNumbers = entries.map { entry in
      guard let group = entry.groupId, (1...200).contains(group.utf16.count) else { return nil }
      if let number = numbers[group] { return number }
      let number = numbers.count + 1
      numbers[group] = number
      return number
    }
    supersetCount = numbers.count

    var items: [String] = []
    var seen = Set<String>()
    var unknown = 0
    for entry in entries {
      let label = exercise(entry.exerciseId)?.equipment ?? ""
      let parts = SessionCut.equipmentParts(label)
      if parts.isEmpty { unknown += 1 }
      for part in parts {
        // A few catalogue combinations use this longer alias for bodyweight.
        let item = part.lowercased() == "none (bodyweight exercise)" ? "Bodyweight" : part
        if seen.insert(item.lowercased()).inserted { items.append(item) }
      }
    }
    equipment = items
    unknownEquipmentCount = unknown
  }
}
