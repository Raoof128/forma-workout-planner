import Foundation

/// The equipment groups the exercise library filters by. The catalogue names
/// 67 kinds of equipment, many of them combinations ("Bench + Dumbbell") or
/// single machines, so a chip per raw value would be unusable; these eight
/// cover every selectable exercise.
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
  /// Benches, incline benches and Roman chairs only support another piece of
  /// equipment, so they add no group; anything left with none is `other`.
  public static func families(of equipment: String) -> Set<EquipmentFamily> {
    var found = Set<EquipmentFamily>()
    for part in equipment.lowercased().split(separator: "+") {
      let item = part.trimmingCharacters(in: .whitespaces)
      if item.contains("bodyweight") || item == "pull-up bar" || item == "gym mat" {
        found.insert(.bodyweight)
      } else if item.contains("cable") {
        found.insert(.cable)
      } else if item.contains("dumbbell") {
        found.insert(.dumbbell)
      } else if item.contains("kettlebell") {
        found.insert(.kettlebell)
      } else if item.contains("barbell") || item.contains("ez bar") || item.contains("sz-bar")
        || item.contains("landmine")
      {
        found.insert(.barbell)
      } else if item.contains("band") {
        found.insert(.band)
      } else if item.contains("machine") || item.contains("station") || item.contains("ergometer")
        || item.contains("stepper") || item.contains("bike")
      {
        found.insert(.machine)
      }
    }
    if found.isEmpty { found.insert(.other) }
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
  /// 0. the query starts one of the name's words ("bench" in "Barbell bench press"),
  /// 1. the query appears inside the name,
  /// 2. every word appears in the name, apart,
  /// 3. a word only matched the muscle, equipment or an alias.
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
  /// routine order. Each appears once; retired or unknown IDs are skipped.
  public func recent(history: [WorkoutSession], routines: [Routine], limit: Int = 8)
    -> [Exercise]
  {
    guard limit > 0 else { return [] }
    var seen = Set<String>()
    var found = [Exercise]()
    func take(_ id: String) -> Bool {
      if let position = positions[id], seen.insert(id).inserted {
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
    return name.withUnsafeBufferPointer { haystack in
      if let first = phrase.first {
        for start in wordStarts[position] where haystack[start] == first {
          if haystack.count - start >= phrase.count
            && haystack[start..<(start + phrase.count)].elementsEqual(phrase)
          {
            return 0
          }
        }
      }
      if Exercise.contains(haystack, phrase) { return 1 }
      if words.allSatisfy({ Exercise.contains(haystack, $0) }) { return 2 }
      return 3
    }
  }
}
