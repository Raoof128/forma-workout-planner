import XCTest

@testable import FORMACore

final class SessionCutInvariantTests: XCTestCase {
  private let routine = Routine(
    id: "mixed", name: "Mixed session",
    exercises: [
      Prescription(
        exerciseId: "single-row", entryId: "heavy", sets: 4, reps: 8, repsMax: 10, weight: 22.5,
        perSide: true, rpe: 8.5, restSeconds: 180, note: "Pause at the top"),
      Prescription(
        exerciseId: "rower", sets: 3, reps: 1, durationSeconds: 120, distanceMeters: 500),
      Prescription(
        exerciseId: "single-row", entryId: "light", sets: 2, reps: 4, weight: 12.5,
        perSide: true, rpe: 6, restSeconds: 15, note: "Slow return"),
      Prescription(exerciseId: "bench", sets: 3, reps: 6, weight: 60, groupId: "pair"),
      Prescription(
        exerciseId: "carry", sets: 3, reps: 1, weight: 20, distanceMeters: 30, groupId: "pair"),
    ])

  func testEveryPreviewReproducesTheReviewedRowsWhenStarted() throws {
    for minutes in [5, 10, 25, 180] {
      for excluded in [Set<String>(), Set(["Machine"])] {
        func preview() -> SessionCut {
          SessionCut.make(
            routine: routine, catalog: Fixtures.catalog, restSeconds: 90, minutes: minutes,
            pinned: [2], excludedEquipment: excluded)
        }

        let cut = preview()
        let repeated = preview()
        XCTAssertNil(cut.issue)
        let result = try XCTUnwrap(cut.result)
        XCTAssertEqual(repeated.result, cut.result)
        XCTAssertEqual(repeated.counts, cut.counts)
        XCTAssertEqual(repeated.estimatedSeconds, cut.estimatedSeconds)
        XCTAssertGreaterThan(cut.estimatedSeconds, 0)
        XCTAssertLessThanOrEqual(cut.estimatedSeconds, min(cut.originalSeconds, minutes * 60))
        guard cut.counts.count == routine.exercises.count else {
          return XCTFail("Every source row needs a count, including omitted rows.")
        }

        // Pin the second occurrence only, even when the row between them disappears.
        XCTAssertEqual(cut.counts[2], routine.exercises[2].sets)
        if minutes == 5 { XCTAssertLessThan(cut.counts[0], routine.exercises[0].sets) }
        if !excluded.isEmpty { XCTAssertEqual(cut.counts[1], 0) }
        if minutes == 180 && excluded.isEmpty {
          XCTAssertEqual(cut.counts, routine.exercises.map(\.sets))
        }

        var expected: [Prescription] = []
        for (source, count) in zip(routine.exercises, cut.counts) {
          XCTAssertTrue((0...source.sets).contains(count))
          guard count > 0 else { continue }
          var row = source
          row.sets = count
          expected.append(row)
        }
        XCTAssertEqual(result.exercises, expected)
        let session = try WorkoutEngine.start(routine: result, now: 0, catalog: Fixtures.catalog)
        XCTAssertEqual(session.exercises.map(\.id), expected.map(\.id))
        XCTAssertEqual(session.exercises.map { $0.sets.count }, expected.map(\.sets))
        let light = try XCTUnwrap(session.exercises.first { $0.id == "light" })
        XCTAssertEqual(light.sets.first?.sides, SetSides(left: 4, right: 4))
      }
    }
  }
}
