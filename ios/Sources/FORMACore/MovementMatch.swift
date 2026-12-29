import Foundation

/// A short list for comparing catalogue guides. A shared muscle group and
/// logging format do not imply equivalent effort or transferable targets.
public enum MovementMatch {
  public static func options(for source: Exercise, in catalog: [Exercise]) -> [Exercise] {
    guard hasGuide(source),
      ["load_reps", "duration", "duration_distance", "load_distance"]
        .contains(source.metric), ["load", "none", "added"].contains(source.loadType),
      catalog.first(where: { $0.id == source.id }) == source
    else { return [] }

    let equipment = EquipmentFamily.families(of: source.equipment)
    let words = nameWords(source)
    var seen = Set<String>()
    var candidates = [Candidate]()
    for (position, exercise) in catalog.enumerated() {
      // The catalogue lookup also resolves a repeated ID to its first row.
      guard seen.insert(exercise.id).inserted, exercise.muscle == source.muscle,
        exercise.metric == source.metric, exercise.loadType == source.loadType,
        exercise.perSide == source.perSide, exercise.side == source.side,
        exercise.usesHoldTimer == source.usesHoldTimer, exercise.holdUnit == source.holdUnit,
        exercise.canonicalId != source.canonicalId, exercise.guideId != source.guideId,
        exercise.equipment != "Specialty equipment", hasGuide(exercise)
      else { continue }
      let families = EquipmentFamily.families(of: exercise.equipment)
      guard families.isDisjoint(with: equipment) else { continue }
      let name = nameWords(exercise)
      let common = name.intersection(words).count
      candidates.append(
        Candidate(
          exercise: exercise, families: families, common: common,
          extra: common > 0 ? name.count - common : 0, position: position))
    }

    // Prefer shared words, e.g. "bench press", then fewer unrelated words.
    // Ties keep catalogue order. Show another equipment group before repeating.
    candidates.sort {
      if $0.common != $1.common { return $0.common > $1.common }
      if $0.extra != $1.extra { return $0.extra < $1.extra }
      return $0.position < $1.position
    }
    // A broad group such as Legs also contains deadlifts. If there are
    // calf raises, do not displace one just to show a third equipment type.
    let sharedName = (candidates.first?.common ?? 0) > 0
    var shown = Set<EquipmentFamily>()
    var options = [Exercise]()
    var repeats = [Exercise]()
    for candidate in candidates {
      if sharedName && candidate.common == 0 { break }
      if shown.isDisjoint(with: candidate.families) {
        options.append(candidate.exercise)
        shown.formUnion(candidate.families)
        if options.count == 3 { return options }
      } else if repeats.count < 2 {
        repeats.append(candidate.exercise)
      }
    }
    return options + repeats.prefix(3 - options.count)
  }

  private struct Candidate {
    let exercise: Exercise
    let families: Set<EquipmentFamily>
    let common: Int
    let extra: Int
    let position: Int
  }

  private static func hasGuide(_ exercise: Exercise) -> Bool {
    guard exercise.selectable, exercise.id == exercise.canonicalId, !exercise.guideUnavailable
    else { return false }
    return [
      exercise.id, exercise.guideId, exercise.name, exercise.muscle, exercise.equipment,
      exercise.guide,
    ].allSatisfy { $0.contains { !$0.isWhitespace } }
  }

  private static func nameWords(_ exercise: Exercise) -> Set<String> {
    let words = exercise.name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
    return Set(words.map { Exercise.fold(String($0)) }.filter { $0.count > 2 })
      .subtracting(["and", "the", "with", "for"])
  }
}
