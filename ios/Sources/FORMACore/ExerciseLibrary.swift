import Foundation

/// Eight broad filters keep specific stations and equipment combinations
/// discoverable without requiring a separate chip for every label.
public enum EquipmentFamily: String, CaseIterable, Hashable, Identifiable, Sendable {
  case bodyweight, dumbbell, barbell, kettlebell, cable, machine, band, other

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .bodyweight: "Bodyweight"
    case .dumbbell: "Dumbbell"
    case .barbell: "Barbell"
    case .kettlebell: "Kettlebell"
    case .cable: "Cable"
    case .machine: "Machine"
    case .band: "Band"
    case .other: "Other"
    }
  }

  /// The groups a catalogue `equipment` value belongs to. A combination
  /// belongs to each of its parts' groups ("Barbell + Band" is both).
  /// Benches, pull-up bars, mats and Roman chairs only hold the body or another
  /// piece of equipment: with a load they add no group ("Bench + Dumbbell" is
  /// Dumbbell), on their own the movement is bodyweight (bench dips, pull-ups).
  /// Anything else unrecognised ("Specialty equipment", balls, rollers) is `other`.
  public static func families(of equipment: String) -> Set<EquipmentFamily> {
    var found = Set<EquipmentFamily>()
    var accessoryOnly = false
    var unrecognised = false
    for part in equipment.lowercased().split(separator: "+") {
      let item = part.trimmingCharacters(in: .whitespaces)
      if item.contains("bodyweight") {
        found.insert(.bodyweight)
      } else if [
        "bench", "incline bench", "decline bench", "back extension bench", "pull-up bar",
        "gym mat", "roman chair", "parallel bars", "parallettes", "horizontal bar",
        "gymnastic rings",
      ].contains(item) {
        accessoryOnly = true
      } else if item.contains("cable") {
        found.insert(.cable)
      } else if item.contains("dumbbell") {
        found.insert(.dumbbell)
        if item.contains("barbell") { found.insert(.barbell) }
      } else if item.contains("kettlebell") {
        found.insert(.kettlebell)
      } else if item.contains("barbell") || item.contains("ez bar") || item.contains("sz-bar")
        || item.contains("landmine") || ["trap bar", "axle bar", "t-bar"].contains(item)
      {
        found.insert(.barbell)
      } else if item.contains("band") {
        found.insert(.band)
      } else if item.contains("machine") || item.contains("station") || item.contains("ergometer")
        || item.contains("stepper") || item.contains("bike")
        || ["treadmill", "glute-ham developer"].contains(item)
      {
        found.insert(.machine)
      } else {
        unrecognised = true
      }
    }
    if found.isEmpty { found.insert(accessoryOnly && !unrecognised ? .bodyweight : .other) }
    return found
  }

  fileprivate var bit: UInt8 {
    UInt8(1) << UInt8(Self.allCases.firstIndex(of: self) ?? 0)
  }
}

/// What the library is showing: typed text plus muscle and equipment filters.
/// Within one kind of filter any chosen value matches (Chest or Back); the
/// text and the two kinds must all match.
public struct ExerciseLibraryQuery: Hashable, Sendable {
  public var text: String
  public var muscles: Set<String>
  public var equipment: Set<EquipmentFamily>

  public init(text: String = "", muscles: Set<String> = [], equipment: Set<EquipmentFamily> = []) {
    self.text = text
    self.muscles = muscles
    self.equipment = equipment
  }

  /// Same rule as `Exercise.matches(query:)`: text with no words matches all.
  public var hasText: Bool { text.contains { !$0.isWhitespace } }
  public var hasFilters: Bool { !muscles.isEmpty || !equipment.isEmpty }
}

/// The selectable catalogue prepared once for browsing and searching, so a
/// keystroke or a filter tap is a single pass over precomputed keys: no
/// sorting of the whole catalogue, no Unicode folding of its names.
public struct ExerciseLibraryIndex: Sendable {
  /// Selectable exercises only, in catalogue order (FORMA's own movements
  /// first, then the imported ones alphabetically).
  public let exercises: [Exercise]
  /// Muscle groups present, in a fixed head-to-toe order.
  public let muscles: [String]
  /// Equipment groups present, in `EquipmentFamily` order.
  public let equipmentFamilies: [EquipmentFamily]
  /// Size of the catalogue this was built from, to notice a reload.
  public let catalogCount: Int

  private let familyMasks: [UInt8]
  /// Each name folded like the search key, with the offsets where its words
  /// start, for ranking.
  private let foldedNames: [[UInt8]]
  private let wordStarts: [[Int]]
  private let positions: [String: Int]
  /// Retired IDs whose catalogue entry names a selectable replacement
  /// (`canonicalId`), so old workouts still count toward Recent.
  private let replacements: [String: Int]

  private static let muscleOrder = [
    "Chest", "Back", "Shoulders", "Arms", "Core", "Legs", "Full body",
  ]

  public init(catalog: [Exercise]) {
    catalogCount = catalog.count
    let selectable = catalog.filter(\.selectable)
    exercises = selectable
    var masks = [UInt8]()
    var names = [[UInt8]]()
    var starts = [[Int]]()
    var positions = [String: Int]()
    masks.reserveCapacity(selectable.count)
    names.reserveCapacity(selectable.count)
    starts.reserveCapacity(selectable.count)
    var present = Set<EquipmentFamily>()
    for (position, exercise) in selectable.enumerated() {
      let families = EquipmentFamily.families(of: exercise.equipment)
      present.formUnion(families)
      masks.append(families.reduce(0) { $0 | $1.bit })
      var folded = [UInt8]()
      var wordOffsets = [Int]()
      for word in exercise.name.split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "/" })
      {
        let bytes = Array(Exercise.fold(String(word)).utf8)
        guard !bytes.isEmpty else { continue }
        wordOffsets.append(folded.count)
        folded.append(contentsOf: bytes)
      }
      names.append(folded)
      starts.append(wordOffsets)
      positions[exercise.id] = positions[exercise.id] ?? position
    }
    familyMasks = masks
    foldedNames = names
    wordStarts = starts
    self.positions = positions
    var replacements = [String: Int]()
    for exercise in catalog where !exercise.selectable && positions[exercise.id] == nil {
      if exercise.canonicalId != exercise.id, let position = positions[exercise.canonicalId] {
        replacements[exercise.id] = position
      }
    }
    self.replacements = replacements
    equipmentFamilies = EquipmentFamily.allCases.filter(present.contains)
    let found = Set(selectable.map(\.muscle))
    let known = Self.muscleOrder.filter(found.contains)
    muscles = known + found.subtracting(known).sorted()
  }

  /// A selectable exercise by ID; nil for an unknown or retired one.
  public func exercise(id: String) -> Exercise? {
    positions[id].map { exercises[$0] }
  }

  /// The exercises for `query`. Without text they keep catalogue order. With
  /// text they hold exactly the exercises `Exercise.filter` finds (every word
  /// in the name, muscle, equipment or an alias; case and accents ignored),
  /// ranked so a name that reads like the query comes first:
  ///
  /// 0. the query is the whole name,
  /// 1. the query starts one of the name's words ("bench" in "Barbell bench press"),
  /// 2. the query appears inside the name,
  /// 3. every word appears in the name, apart,
  /// 4. a word only matched the muscle, equipment or an alias.
  ///
  /// Ties keep catalogue order, so FORMA's own movements lead.
  public func results(for query: ExerciseLibraryQuery) -> [Exercise] {
    let words = Exercise.foldedWords(of: query.text)
    let mask = query.equipment.reduce(UInt8(0)) { $0 | $1.bit }
    let muscles = query.muscles
    var ranked = [(tier: Int, position: Int)]()
    ranked.reserveCapacity(words.isEmpty ? exercises.count : 64)
    for position in exercises.indices {
      if !muscles.isEmpty && !muscles.contains(exercises[position].muscle) { continue }
      if mask != 0 && familyMasks[position] & mask == 0 { continue }
      if words.isEmpty {
        ranked.append((0, position))
        continue
      }
      guard exercises[position].matches(foldedWords: words) else { continue }
      ranked.append((tier(position, words: words), position))
    }
    if !words.isEmpty {
      ranked.sort { ($0.tier, $0.position) < ($1.tier, $1.position) }
    }
    return ranked.map { exercises[$0.position] }
  }

  /// Exercises the member has used, most recent first: those in finished
  /// workouts (pass `history` newest first), then those in their routines, in
  /// routine order. Each appears once. A retired ID counts as its catalogue
  /// replacement (`canonicalId`) when it has a selectable one; otherwise, like
  /// an unknown ID, it is skipped. Never returns a non-selectable exercise.
  public func recent(history: [WorkoutSession], routines: [Routine], limit: Int = 8)
    -> [Exercise]
  {
    guard limit > 0 else { return [] }
    var seen = Set<String>()
    var found = [Exercise]()
    func take(_ id: String) -> Bool {
      if let position = positions[id] ?? replacements[id],
        seen.insert(exercises[position].id).inserted
      {
        found.append(exercises[position])
      }
      return found.count >= limit
    }
    for session in history {
      for entry in session.exercises {
        if take(entry.exerciseId) { return found }
      }
    }
    for routine in routines where routine.archivedAt == nil {
      for entry in routine.exercises {
        if take(entry.exerciseId) { return found }
      }
    }
    return found
  }

  private func tier(_ position: Int, words: [[UInt8]]) -> Int {
    let name = foldedNames[position]
    let phrase = words.flatMap { $0 }
    if name == phrase { return 0 }
    return name.withUnsafeBufferPointer { haystack in
      if let first = phrase.first {
        for start in wordStarts[position] where haystack[start] == first {
          if haystack.count - start >= phrase.count
            && haystack[start..<(start + phrase.count)].elementsEqual(phrase)
          {
            return 1
          }
        }
      }
      if Exercise.contains(haystack, phrase) { return 2 }
      if words.allSatisfy({ Exercise.contains(haystack, $0) }) { return 3 }
      return 4
    }
  }
}
