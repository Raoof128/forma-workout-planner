import Foundation

/// A one-workout copy. Only the retained set counts and the copy's minute estimate change.
public struct SessionCut: Equatable, Sendable {
  public let result: Routine?
  public let originalSeconds: Int
  public let estimatedSeconds: Int
  /// Indexed by prescription, including zeroes for omitted rows and repeated exercise IDs.
  public let counts: [Int]
  public let issue: String?

  /// Keep catalogue labels intact for matching. Display names belong to the caller.
  public static func equipmentParts(_ label: String) -> [String] {
    label.split(separator: "+").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
  }

  public static func make(
    routine: Routine, catalog: [Exercise], restSeconds: Int, minutes: Int,
    pinned: Set<Int>, excludedEquipment: Set<String>
  ) -> SessionCut {
    let rows = routine.exercises
    func failure(_ reason: String, original: Int = 0) -> SessionCut {
      SessionCut(
        result: nil, originalSeconds: original, estimatedSeconds: 0,
        counts: Array(repeating: 0, count: rows.count), issue: reason)
    }

    guard (1...100).contains(rows.count) else {
      return failure("Choose a routine with 1–100 exercises.")
    }
    guard (5...180).contains(minutes) else { return failure("Choose between 5 and 180 minutes.") }
    guard (10...600).contains(restSeconds) else {
      return failure("Choose a default rest between 10 and 600 seconds.")
    }
    guard pinned.allSatisfy(rows.indices.contains) else {
      return failure("The routine changed. Choose your pins again.")
    }
    // Validate finite measurements, set limits, row identities and contiguous groups before
    // converting any targets to seconds. Empty catalogues must not bypass ID validation.
    do {
      try Workspace(routines: [routine]).validate(catalog: catalog)
    } catch {
      return failure("Check this routine’s exercises and targets before shortening it.")
    }
    guard
      let all = blocks(
        rows, catalog: catalog, restSeconds: restSeconds, pinned: pinned,
        excludedEquipment: excludedEquipment)
    else { return failure("Check the exercise targets and per-side reps in this routine.") }

    let original = all.reduce(0) { total, block in
      total + block.seconds(block.rounds, final: block.indices.upperBound == rows.count)
    }
    if all.contains(where: { $0.pinned && $0.excluded }) {
      return failure(
        "A pinned exercise or its superset needs unavailable equipment. Unpin it or allow the equipment.",
        original: original)
    }
    let available = all.filter { !$0.excluded }
    guard !available.isEmpty else {
      return failure("Allow more equipment or choose another routine.", original: original)
    }
    let limit = minutes * 60
    guard let allocation = allocate(available, limit: limit) else {
      let required = pinned.isEmpty ? available : available.filter(\.pinned)
      let minimum =
        pinned.isEmpty
        ? required.map { $0.seconds(1, final: true) }.min() ?? 0
        : required.reduce(0) { total, block in
          total + block.seconds(block.rounds, final: block.indices == required.last?.indices)
        }
      let needed = (minimum + 59) / 60
      if needed > 180 {
        let reason =
          pinned.isEmpty
          ? "No complete set or round fits within 180 minutes. Choose another routine."
          : "Pinned sets exceed 180 minutes. Unpin an exercise to shorten this routine."
        return failure(reason, original: original)
      }
      if !pinned.isEmpty {
        return failure(
          "Pinned sets need about \(needed) minutes. Unpin an exercise or choose more time.",
          original: original)
      }
      return failure(
        "The shortest option needs about \(needed) minutes. Choose more time or another routine.",
        original: original)
    }

    var counts = Array(repeating: 0, count: rows.count)
    for (block, rounds) in zip(available, allocation.rounds) {
      for index in block.indices { counts[index] = min(rounds, rows[index].sets) }
    }
    var copy = routine
    copy.exercises = zip(rows, counts).compactMap { row, count in
      guard count > 0 else { return nil }
      var retained = row
      retained.sets = count
      return retained
    }
    copy.minutes = (allocation.seconds + 59) / 60
    return SessionCut(
      result: copy, originalSeconds: original, estimatedSeconds: allocation.seconds,
      counts: counts, issue: nil)
  }
}

extension SessionCut {
  /// One exercise or one intact superset. Uneven groups retain a prefix of their rounds.
  private struct Block {
    let indices: Range<Int>
    let work: [Int]
    let rest: Int
    let restRounds: Int
    let pinned: Bool
    let excluded: Bool

    var rounds: Int { work.count }

    func seconds(_ count: Int, final: Bool) -> Int {
      // The logger starts rest only on the last member. A workout ends with its last
      // working set, so there is no trailing rest to budget for.
      let rests = min(restRounds, max(0, count - (final ? 1 : 0)))
      return work.prefix(count).reduce(0, +) + rest * rests
    }
  }

  private static func blocks(
    _ rows: [Prescription], catalog: [Exercise], restSeconds: Int, pinned: Set<Int>,
    excludedEquipment: Set<String>
  ) -> [Block]? {
    // Match WorkoutEngine's first catalogue hit, including retired aliases.
    var missing = Set(rows.map(\.exerciseId))
    var exercises: [String: Exercise] = [:]
    for exercise in catalog where missing.remove(exercise.id) != nil {
      exercises[exercise.id] = exercise
      if missing.isEmpty { break }
    }
    var result: [Block] = []
    var start = 0
    while start < rows.count {
      var end = start + 1
      if let group = rows[start].groupId {
        while end < rows.count && rows[end].groupId == group { end += 1 }
      }
      let indices = start..<end
      var work = Array(repeating: 0, count: rows[indices].map(\.sets).max() ?? 1)
      var excluded = false
      for row in rows[indices] {
        guard let exercise = exercises[row.exerciseId],
          let seconds = setSeconds(row, exercise: exercise)
        else { return nil }
        for round in 0..<row.sets { work[round] += seconds }
        let label = exercise.equipment
        if excludedEquipment.contains(label)
          || !excludedEquipment.isDisjoint(with: equipmentParts(label))
        {
          excluded = true
        }
      }
      let tail = rows[end - 1]
      result.append(
        Block(
          indices: indices, work: work, rest: tail.restSeconds ?? restSeconds,
          restRounds: tail.sets, pinned: !pinned.isDisjoint(with: indices), excluded: excluded))
      start = end
    }
    return result
  }

  private static func setSeconds(_ row: Prescription, exercise: Exercise) -> Int? {
    switch exercise.metric {
    case "duration", "duration_distance":
      return row.durationSeconds.map { Int($0.rounded(.up)) }
    case "load_distance":
      // Loaded carries have distance but no pace target. Allow one second per metre.
      return row.distanceMeters.map { Int($0.rounded(.up)) }
    case "load_reps":
      let reps = row.repsMax ?? row.reps
      guard !row.perSide || reps <= 50 else { return nil }
      // Legacy planks record ten-second holds as reps. Other reps use a planning pace.
      let seconds = exercise.id == "plank" ? 10 : 3
      return reps * (row.perSide ? 2 : 1) * seconds
    default:
      return nil
    }
  }

  /// Find the least time needed to cover each possible number of rows. Working backwards
  /// tells us whether a block needs rest after it. At most 100 × 101 decisions are stored,
  /// independent of target durations. An exact tie favours the earlier exercise.
  private static func allocate(_ blocks: [Block], limit: Int) -> (rounds: [Int], seconds: Int)? {
    let size = blocks.reduce(0) { $0 + $1.indices.count } + 1
    let impossible = Array(repeating: limit + 1, count: size)
    var costs = impossible
    costs[0] = 0
    var take = Array(repeating: Array(repeating: false, count: size), count: blocks.count)
    for i in blocks.indices.reversed() {
      let block = blocks[i]
      let width = block.indices.count
      let minimum = block.pinned ? block.rounds : 1
      var next = block.pinned ? impossible : costs
      let asLast = block.seconds(minimum, final: true)
      let beforeMore = block.seconds(minimum, final: false)
      for covered in 0..<(size - width) where costs[covered] <= limit {
        let cost = costs[covered] + (covered == 0 ? asLast : beforeMore)
        if cost <= limit && cost <= next[covered + width] {
          next[covered + width] = cost
          take[i][covered + width] = true
        }
      }
      costs = next
    }
    guard var covered = costs.lastIndex(where: { $0 <= limit }), covered > 0 else { return nil }
    var seconds = costs[covered]
    var rounds = Array(repeating: 0, count: blocks.count)
    for i in blocks.indices where take[i][covered] {
      rounds[i] = blocks[i].pinned ? blocks[i].rounds : 1
      covered -= blocks[i].indices.count
    }

    // Offer every retained movement its second round before any gets a third, and so on.
    let last = rounds.lastIndex { $0 > 0 }
    for round in 2...12 {
      for i in blocks.indices where rounds[i] == round - 1 && blocks[i].rounds >= round {
        let extra =
          blocks[i].seconds(round, final: i == last)
          - blocks[i].seconds(round - 1, final: i == last)
        if seconds + extra <= limit {
          rounds[i] = round
          seconds += extra
        }
      }
    }
    return (rounds, seconds)
  }
}
