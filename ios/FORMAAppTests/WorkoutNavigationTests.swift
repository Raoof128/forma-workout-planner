import FORMACore
import XCTest

@testable import FORMA

final class WorkoutNavigationTests: XCTestCase {
  private var session: WorkoutSession {
    WorkoutSession(
      id: "workout", name: "Upper body", startedAt: 1_793_200_000_000,
      exercises: [
        SessionEntry(
          exerciseId: "press", entryId: "press-a", groupId: "pair",
          sets: [LoggedSet(), LoggedSet(done: true), LoggedSet(done: true)]),
        SessionEntry(exerciseId: "row", groupId: "pair", sets: [LoggedSet(weight: 30, reps: 8)]),
        SessionEntry(
          exerciseId: "press", entryId: "press-b",
          sets: [LoggedSet(done: true), LoggedSet(done: true)]),
      ])
  }

  func testMapCountsOutOfOrderSetsAndKeepsEachSupersetMemberAndRepeatedExerciseSeparate() {
    let map = WorkoutNavigation(session)
    XCTAssertEqual(map.counts, [3, 1, 2])
    XCTAssertEqual(map.completed, [2, 0, 2])
    XCTAssertEqual(map.done, 4)
    XCTAssertEqual(map.total, 6)
  }

  func testReopeningAndAddingSetsUpdatesTheMap() {
    var workout = session
    workout.exercises[2].sets[0].done = false
    workout.exercises[1].sets.append(LoggedSet())
    let map = WorkoutNavigation(workout)
    XCTAssertEqual(map.counts, [3, 2, 2])
    XCTAssertEqual(map.completed, [2, 0, 1])
    XCTAssertEqual(map.done, 3)
    XCTAssertEqual(map.total, 7)
  }

  func testEmptyWorkoutHasNoMarksOrCompletions() {
    let map = WorkoutNavigation(WorkoutSession(name: "Empty", startedAt: 0))
    XCTAssertEqual(map.counts, [])
    XCTAssertEqual(map.completed, [])
    XCTAssertEqual(map.done, 0)
    XCTAssertEqual(map.total, 0)
  }

  func testJumpTracksTheChosenOccurrenceAcrossReorderingAndRejectsItsRemoval() {
    var workout = session
    let basis = WorkoutDraftBasis(sessionID: workout.id, reloadGeneration: 1)
    let ambiguous = WorkoutNavigation.Destination(basis: basis, entryID: "press")
    XCTAssertNil(ambiguous.index(in: Workspace(active: workout), generation: 1))
    let target = WorkoutNavigation.Destination(
      basis: basis, entryID: workout.exercises[2].id)
    XCTAssertEqual(target.index(in: Workspace(active: workout), generation: 1), 2)
    workout.exercises.swapAt(0, 2)
    XCTAssertEqual(target.index(in: Workspace(active: workout), generation: 1), 0)
    workout.exercises.removeFirst()
    XCTAssertNil(target.index(in: Workspace(active: workout), generation: 1))
  }

  func testJumpExpiresWhenTheWorkoutClosesOrTheWorkspaceReloads() {
    var workout = session
    let target = WorkoutNavigation.Destination(
      basis: WorkoutDraftBasis(sessionID: workout.id, reloadGeneration: 1),
      entryID: workout.exercises[1].id)
    XCTAssertEqual(target.index(in: Workspace(active: workout), generation: 1), 1)
    XCTAssertNil(target.index(in: nil, generation: 1))
    XCTAssertNil(target.index(in: Workspace(history: [workout]), generation: 1))
    XCTAssertNil(target.index(in: Workspace(active: workout), generation: 2))
    workout.id = "replacement"
    XCTAssertNil(target.index(in: Workspace(active: workout), generation: 1))
  }
}
