import XCTest

@testable import FORMACore

final class SessionCutTests: XCTestCase {
  private let timed = Exercise(
    id: "walk", name: "Walk", muscle: "Cardio", equipment: "Treadmill", description: "",
    metric: "duration")

  private func walk(_ seconds: Double, id: String = "one", rest: Int? = nil) -> Prescription {
    Prescription(
      exerciseId: timed.id, entryId: id, sets: 1, reps: 1, durationSeconds: seconds,
      restSeconds: rest)
  }

  private func preview(
    _ rows: [Prescription], minutes: Int = 5, rest: Int = 90, pins: Set<Int> = [],
    excluded: Set<String> = []
  ) -> SessionCut {
    SessionCut.make(
      routine: Routine(id: "source", name: "Plan", exercises: rows),
      catalog: Fixtures.catalog + [timed], restSeconds: rest, minutes: minutes,
      pinned: pins, excludedEquipment: excluded)
  }

  func testExactTimedTargetFitsWithoutTrailingRest() {
    let cut = preview([walk(1_200)], minutes: 20)
    XCTAssertNil(cut.issue)
    XCTAssertEqual(cut.result?.id, "source")
    XCTAssertEqual(cut.result?.minutes, 20)
    XCTAssertEqual(cut.estimatedSeconds, 1_200)
    XCTAssertEqual(cut.originalSeconds, 1_200)
    XCTAssertNil(preview([walk(1_200.1)], minutes: 20).result)
  }

  func testMetricEstimatesUseBothSidesUpperRepsAndOnlyTheRelevantTarget() {
    let plank = Exercise(
      id: "plank", name: "Plank", muscle: "Core", equipment: "Bodyweight", description: "",
      usesHoldTimer: true, holdUnit: HoldUnit(key: "reps", seconds: 10, max: 1_000))
    let routine = Routine(
      name: "Mixed",
      exercises: [
        Prescription(exerciseId: "single-row", sets: 1, reps: 6, repsMax: 10, perSide: true),
        Prescription(
          exerciseId: "rower", sets: 1, reps: 1, durationSeconds: 120.1, distanceMeters: 500),
        Prescription(exerciseId: "carry", sets: 1, reps: 1, distanceMeters: 30.2),
        Prescription(exerciseId: "plank", sets: 1, reps: 4),
      ])
    let cut = SessionCut.make(
      routine: routine, catalog: Fixtures.catalog + [plank], restSeconds: 90, minutes: 10,
      pinned: [], excludedEquipment: [])
    XCTAssertEqual(cut.estimatedSeconds, 60 + 121 + 31 + 40 + 3 * 90)
    XCTAssertEqual(cut.result?.minutes, 9)
    XCTAssertEqual(cut.result?.exercises, routine.exercises)
  }

  func testCoverageBeatsTakingAnExpensiveFirstMovement() {
    let rows = [walk(250), walk(100, id: "two"), walk(100, id: "three")]
    let cut = preview(rows, rest: 60)
    XCTAssertEqual(cut.counts, [0, 1, 1])
    XCTAssertEqual(cut.originalSeconds, 570)
    XCTAssertEqual(cut.estimatedSeconds, 260)
    XCTAssertEqual(preview(rows, rest: 60, pins: [0]).counts, [1, 0, 0])
  }

  func testEqualCoverageAndTimePreferEarlierRowsAndCustomRest() {
    let cut = preview([
      walk(130, rest: 40), walk(130, id: "two", rest: 40), walk(130, id: "three", rest: 600),
    ])
    XCTAssertEqual(cut.counts, [1, 1, 0])
    XCTAssertEqual(cut.estimatedSeconds, 300)
    XCTAssertEqual(cut.originalSeconds, 470)
  }

  func testCoverageMatchesExhaustiveChoicesWithDifferentTerminalRests() {
    let work = [175, 65, 115, 80, 135]
    let rest = [10, 270, 30, 100, 600]
    let rows = work.indices.map { walk(Double(work[$0]), id: "row-\($0)", rest: rest[$0]) }
    for minutes in [5, 7, 10, 15, 20] {
      for pins in [Set<Int>(), Set([0]), Set([1, 3])] {
        var best = 0
        for mask in 1..<(1 << rows.count) {
          let indices = work.indices.filter { mask & (1 << $0) != 0 }
          guard pins.isSubset(of: indices) else { continue }
          let total =
            indices.reduce(0) { $0 + work[$1] }
            + indices.dropLast().reduce(0) { $0 + rest[$1] }
          if total <= minutes * 60 { best = max(best, indices.count) }
        }
        let cut = preview(rows, minutes: minutes, pins: pins)
        XCTAssertEqual(cut.result?.exercises.count ?? 0, best)
        XCTAssertEqual(cut.issue == nil, best > 0)
      }
    }
  }

  func testExtraRoundsReachEachMovementBeforeRepeatingTheFirst() {
    let rows = ["one", "two", "three"].map {
      Prescription(exerciseId: "bench", entryId: $0, sets: 4, reps: 10)
    }
    let cut = preview(rows, rest: 20)
    XCTAssertEqual(cut.counts, [2, 2, 2])
    XCTAssertEqual(cut.estimatedSeconds, 280)
  }

  func testUnevenSupersetUsesOnlyItsLastMembersProgrammedRests() {
    let rows = [
      Prescription(exerciseId: "bench", sets: 3, reps: 10, restSeconds: 600, groupId: "pair"),
      Prescription(exerciseId: "single-row", sets: 2, reps: 20, restSeconds: 60, groupId: "pair"),
    ]
    let cut = preview(rows)
    XCTAssertEqual(cut.counts, [2, 2])
    XCTAssertEqual(cut.estimatedSeconds, 240)
    XCTAssertEqual(cut.originalSeconds, 330)
    XCTAssertEqual(preview(rows, minutes: 6).counts, [3, 2])
  }

  func testCompoundEquipmentAndRetiredAliasesUseFirstCatalogMatch() {
    var first = timed
    first.equipment = "Bench + Dumbbell"
    first.selectable = false
    XCTAssertEqual(SessionCut.equipmentParts(first.equipment), ["Bench", "Dumbbell"])
    for missing in ["Bench", "Dumbbell", first.equipment] {
      let cut = SessionCut.make(
        routine: Routine(name: "Mixed", exercises: [walk(30)]), catalog: [first, timed],
        restSeconds: 90, minutes: 5, pinned: [], excludedEquipment: [missing])
      XCTAssertNil(cut.result)
      XCTAssertNotNil(cut.issue)
      XCTAssertEqual(cut.counts, [0])
      XCTAssertEqual(cut.originalSeconds, 30)
    }
  }

  func testInvalidInputsCannotProduceAStartablePreviewOrOverflow() {
    let row = walk(30)
    let invalid = [
      preview([]), preview([row], minutes: .max), preview([row], minutes: 4),
      preview([row], rest: .min), preview([row], pins: [1]), preview([row, row]),
      preview([walk(.infinity)]), preview([walk(.nan)]),
      preview([Prescription(exerciseId: "bench", sets: .max)]),
      preview([Prescription(exerciseId: "unknown")]),
      preview([Prescription(exerciseId: "single-row", repsMax: 51, perSide: true)]),
      preview([Prescription(exerciseId: "bench", groupId: "orphan")]),
    ]
    for cut in invalid {
      XCTAssertNil(cut.result)
      XCTAssertNotNil(cut.issue)
      XCTAssertEqual(cut.estimatedSeconds, 0)
      XCTAssertTrue(cut.counts.allSatisfy { $0 == 0 })
    }
  }

  func testFullSizeRoutineDoesNotRequireStorageProportionalToItsDuration() {
    let rows = (0..<100).map {
      Prescription(
        exerciseId: "carry", entryId: "entry-\($0)", sets: 12, reps: 1,
        distanceMeters: 1_000_000)
    }
    let cut = preview(rows, minutes: 180, rest: 600)
    XCTAssertNil(cut.result)
    XCTAssertEqual(cut.originalSeconds, 1_200_000_000 + 1_199 * 600)
    XCTAssertEqual(cut.counts, Array(repeating: 0, count: 100))
  }
}
