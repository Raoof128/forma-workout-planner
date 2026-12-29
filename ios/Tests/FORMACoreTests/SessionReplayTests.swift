import Foundation
import XCTest

@testable import FORMACore

final class SessionReplayTests: XCTestCase {
  private func saved(
    _ id: String, _ time: Double, _ entries: [SessionEntry], routine: String? = "upper"
  ) -> WorkoutSession {
    WorkoutSession(
      id: id, name: id, routineId: routine, startedAt: time * 1_000, exercises: entries)
  }

  private func bench(_ weight: Double, row: String? = nil, done: Bool = true) -> SessionEntry {
    SessionEntry(
      exerciseId: "bench", entryId: row, targetReps: 8,
      sets: [LoggedSet(weight: weight, reps: 8, done: done)])
  }

  private func replay(_ id: String, _ history: [WorkoutSession]) -> SessionReplay? {
    SessionReplay(sessionID: id, history: history) {
      Date(timeIntervalSince1970: $0.startedAt / 1_000)
    }
  }

  func testOnlyTheSavedWorkoutSuppliesTargetsAndSetPositions() throws {
    let now = 1_792_700_000_000.0
    let active = try WorkoutEngine.toggleSet(
      in: Fixtures.active(now: now), entryIndex: 0, setIndex: 1, now: now, catalog: Fixtures.catalog
    )
    var workspace = try WorkoutEngine.finish(active, now: now + 25_000, catalog: Fixtures.catalog)
    workspace.routines[0].exercises[0].sets = 5
    workspace.routines[0].exercises[0].reps = 12
    let original = try XCTUnwrap(workspace.history.first)
    let value = try XCTUnwrap(replay(original.id, workspace.history))
    let entry = try XCTUnwrap(value.session.exercises.first)
    XCTAssertEqual(entry.sets.map(\.done), [false, true, false])
    XCTAssertEqual(WorkoutEngine.volume(value.session, catalog: Fixtures.catalog), 480)
    let target = try XCTUnwrap(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.first))
    XCTAssertEqual(target.range, 8...8)
    XCTAssertEqual(target.completed, 1)
    XCTAssertEqual(target.inRange, 1)
    XCTAssertTrue(value.previous.isEmpty)
    XCTAssertNil(replay(original.id, []))
    XCTAssertNil(replay("removed", workspace.history))
  }

  func testEachMovementFindsItsOwnEarlierCompletedWorkoutAndPreservesGaps() throws {
    var rower = SessionEntry(
      exerciseId: "rower",
      sets: [LoggedSet(durationSeconds: 30.5, distanceMeters: 151.25, done: true)])
    let earlier = saved("rowing", 3, [bench(75, done: false), rower], routine: "mixed")
    rower.sets[0].done = false
    var olderBench = bench(60.25)
    olderBench.sets.insert(LoggedSet(weight: 90, done: false), at: 0)
    let history = [
      saved("newer", 6, [bench(100)]), saved("selected", 5, [bench(80), rower]),
      saved("tied", 5, [bench(99)]), earlier, saved("lifting", 2, [olderBench]),
      saved("oldest", 1, [bench(50)]),
    ]
    let result = try XCTUnwrap(replay("selected", history))
    XCTAssertEqual(result.previous["bench"]?.entry, olderBench)
    XCTAssertEqual(result.previous["bench"]?.name, "lifting")
    XCTAssertEqual(result.previous["rower"]?.date, Date(timeIntervalSince1970: 3))
    XCTAssertEqual(result.previous["rower"]?.entry.sets.first?.distanceMeters, 151.25)
    XCTAssertTrue(try XCTUnwrap(replay("oldest", history)).previous.isEmpty)
  }

  func testRepeatedMovementsUseRoutineRowIdentityEvenAcrossReorderingAndCuts() throws {
    let selected = saved("selected", 4, [bench(60, row: "heavy"), bench(40, row: "light")])
    let unrelated = saved("other", 3, [bench(25, row: "light")], routine: "other")
    let reordered = saved("reordered", 2, [bench(35, row: "light"), bench(55, row: "heavy")])
    let result = try XCTUnwrap(replay("selected", [selected, unrelated, reordered]))
    XCTAssertEqual(result.previous["heavy"]?.entry.sets.first?.weight, 55)
    XCTAssertEqual(result.previous["light"]?.entry.sets.first?.weight, 35)
    let cut = saved("cut", 5, [bench(65, row: "heavy")])
    let otherCut = saved("other-cut", 3, [bench(30, row: "light")])
    XCTAssertTrue(try XCTUnwrap(replay("cut", [cut, otherCut])).previous.isEmpty)
    let old = saved("old", 1, [bench(40)], routine: nil)
    XCTAssertTrue(try XCTUnwrap(replay("selected", [selected, old])).previous.isEmpty)
  }

  func testDifferentSideModesAreNotComparedAndBothSidesMustBeInRange() throws {
    let entry = SessionEntry(
      exerciseId: "single-row", repsMax: 10, perSide: true, targetReps: 8,
      sets: [
        LoggedSet(reps: 18, sides: SetSides(left: 8, right: 10), done: true),
        LoggedSet(reps: 18, sides: SetSides(left: 7, right: 11), done: true),
        LoggedSet(reps: 16, sides: SetSides(left: 8, right: 8), done: false),
      ])
    let target = try XCTUnwrap(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.last))
    XCTAssertTrue(target.perSide)
    XCTAssertEqual(target.completed, 2)
    XCTAssertEqual(target.inRange, 1)
    let combined = SessionEntry(exerciseId: "single-row", sets: [LoggedSet(reps: 18, done: true)])
    var inconsistent = combined
    inconsistent.perSide = true
    let history = [
      saved("now", 3, [entry]), saved("imported", 2, [inconsistent]), saved("then", 1, [combined]),
    ]
    XCTAssertTrue(try XCTUnwrap(replay("now", history)).previous.isEmpty)
  }

  func testACompletedMatchStopsFurtherDateLookupsForThatExercise() throws {
    let carry = SessionEntry(
      exerciseId: "carry", sets: [LoggedSet(weight: 14, distanceMeters: 20, done: true)])
    let history = [
      saved("selected", 5, [bench(75), carry]), saved("bench", 4, [bench(70)]),
      saved("older bench", 3, [bench(65)]), saved("carry", 2, [carry]),
      saved("oldest", 1, [carry]),
    ]
    var lookups: [String] = []
    let replay = try XCTUnwrap(
      SessionReplay(sessionID: "selected", history: history) { session in
        lookups.append(session.id)
        return Date(timeIntervalSince1970: session.startedAt / 1_000)
      })
    XCTAssertEqual(lookups, ["selected", "bench", "carry"])
    XCTAssertEqual(replay.previous["carry"]?.entry, carry)
  }

  func testAnExplicitBlankDoesNotBecomeARecordedRepOrLoad() throws {
    var entry = bench(0)
    XCTAssertEqual(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.first)?.inRange, 1)
    entry.sets = [
      try JSONDecoder().decode(
        LoggedSet.self, from: Data(#"{"weight":"","reps":"","done":true}"#.utf8))
    ]
    XCTAssertNil(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.first))
  }

  func testNoTargetIsInferredFromMeasurementsOrMalformedProgramming() {
    var entry = bench(0)
    XCTAssertNil(SessionReplay.RepTarget(entry, exercise: nil))
    XCTAssertNil(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.last))
    entry.repsMax = 6
    XCTAssertNil(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.first))
    entry.targetReps = nil
    XCTAssertNil(SessionReplay.RepTarget(entry, exercise: Fixtures.catalog.first))
    for exercise in Fixtures.catalog where exercise.metric != "load_reps" {
      let timedOrCarry = SessionEntry(exerciseId: exercise.id, targetReps: 1)
      XCTAssertNil(SessionReplay.RepTarget(timedOrCarry, exercise: exercise))
    }
  }
}
