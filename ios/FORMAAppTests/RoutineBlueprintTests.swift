import FORMACore
import XCTest

@testable import FORMA

final class RoutineBlueprintTests: XCTestCase {
  func testCountsFollowEntriesEvenWhenRepeatedPerSideOrUnavailable() {
    let routine = Routine(
      name: "Legs",
      exercises: [
        Prescription(exerciseId: "lunge", entryId: "warmup", sets: 1, perSide: true),
        Prescription(exerciseId: "lunge", entryId: "work", sets: 4, perSide: true),
        Prescription(exerciseId: "missing", sets: 2),
      ])
    let lunge = exercise("lunge", equipment: "Dumbbell")
    let blueprint = RoutineBlueprint(routine: routine) { $0 == lunge.id ? lunge : nil }

    XCTAssertEqual(blueprint.counts, [1, 4, 2])
    XCTAssertEqual(blueprint.totalSets, 7)
    XCTAssertEqual(RoutineBlueprint.setCounts(for: routine), blueprint.counts)
    XCTAssertEqual(blueprint.unknownEquipmentCount, 1)
    XCTAssertEqual(blueprint.equipment, ["Dumbbell"])
  }

  func testEquipmentKeepsFirstUseOrderAndSeparatesAccessoriesFromLoads() {
    let catalog = [
      exercise("press", equipment: " Bench + Dumbbell "),
      exercise("row", equipment: "dumbbell + bench"),
      exercise("pushup", equipment: "None (bodyweight exercise)"),
      exercise("dip", equipment: "Bodyweight"),
      exercise("unknown", equipment: "   "),
    ]
    let routine = Routine(
      name: "Upper", exercises: catalog.map { Prescription(exerciseId: $0.id) })
    let blueprint = RoutineBlueprint(routine: routine) { id in catalog.first { $0.id == id } }

    XCTAssertEqual(blueprint.equipment, ["Bench", "Dumbbell", "Bodyweight"])
    XCTAssertEqual(blueprint.unknownEquipmentCount, 1)
  }

  func testOnlyCompleteConsecutiveSupersetsReceiveNumbersInRoutineOrder() {
    let tooLong = String(repeating: "💪", count: 101)
    let groups: [String?] = [
      "split", "split", nil, "split", "solo", "", "", tooLong, tooLong,
      "z", "z", "z", "a", "a", nil,
    ]
    let entries = groups.enumerated().map { index, group in
      Prescription(exerciseId: "e\(index)", groupId: group)
    }
    let routine = Routine(name: "Pairs", exercises: entries)
    let blueprint = RoutineBlueprint(routine: routine) { _ in nil }

    XCTAssertEqual(blueprint.supersetCount, 2)
    XCTAssertEqual(
      blueprint.supersetNumbers,
      [nil, nil, nil, nil, nil, nil, nil, nil, nil, 1, 1, 1, 2, 2, nil])
  }

  func testOutOfRangeCountsPreservePositionsWithoutAddingSets() {
    let entries = [Int.min, 0, 1, 12, 13, Int.max].enumerated().map { index, sets in
      Prescription(exerciseId: "e\(index)", sets: sets)
    }
    let routine = Routine(name: "Bounds", exercises: entries)
    let blueprint = RoutineBlueprint(routine: routine) { _ in nil }

    XCTAssertEqual(blueprint.counts, [0, 0, 1, 12, 0, 0])
    XCTAssertEqual(blueprint.totalSets, 13)
    XCTAssertTrue(blueprint.equipment.isEmpty)
    XCTAssertEqual(blueprint.unknownEquipmentCount, entries.count)
  }

  func testUnequalSupersetDoesNotMultiplySetsOrRestBetweenExercises() {
    let routine = Routine(
      name: "Pairs",
      exercises: [
        Prescription(exerciseId: "a", sets: 2, restSeconds: 30, groupId: "pair"),
        Prescription(exerciseId: "b", sets: 1, groupId: "pair"),
        Prescription(exerciseId: "c", sets: 3),
      ])
    let blueprint = RoutineBlueprint(routine: routine) { _ in nil }
    XCTAssertEqual(blueprint.totalSets, 6)
    XCTAssertTrue(blueprint.continuesSuperset(at: 0))
    XCTAssertFalse(blueprint.continuesSuperset(at: 1))
    XCTAssertFalse(blueprint.continuesSuperset(at: 2))
    XCTAssertFalse(blueprint.continuesSuperset(at: Int.max))
  }

  func testSpokenTargetsPreservePerSideRangeAndFractionalAddedLoad() {
    let entry = Prescription(
      exerciseId: "row", sets: 2, reps: 8, repsMax: 10, weight: 12.125, perSide: true,
      rpe: 7.5, restSeconds: 90)
    var row = exercise("row", equipment: "Dumbbell")
    row.loadType = "added"
    let label = PrescriptionText.summary(
      entry, exercise: row, rest: nil, spoken: true, locale: Locale(identifier: "en_AU"))
    XCTAssertEqual(label, "2 sets, 8 to 10 reps per side, 12.125 kilograms added, RPE 7.5")
  }

  func testSpokenTimedDistanceIncludesDefaultRestAndFullUnits() {
    let entry = Prescription(
      exerciseId: "run", sets: 1, durationSeconds: 60.25, distanceMeters: 200)
    var run = exercise("run", equipment: "Treadmill")
    run.metric = "duration_distance"
    run.loadType = "none"
    let label = PrescriptionText.summary(
      entry, exercise: run, rest: 45, spoken: true, locale: Locale(identifier: "fr_FR"))
    XCTAssertEqual(label, "1 set, 60,25 seconds, 200 metres, 45 seconds rest")
  }

  private func exercise(_ id: String, equipment: String) -> Exercise {
    Exercise(id: id, name: id, muscle: "Legs", equipment: equipment, description: "")
  }
}
