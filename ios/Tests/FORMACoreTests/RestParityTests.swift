import Foundation
import XCTest

@testable import FORMACore

/// Web/native parity for the rest a completed set starts, and the engine changes that keep it so.
/// The web rule is `restAfter` in `src/components/Workout.jsx`: the clicked exercise's rest,
/// else the session's rest, else 90 seconds, timed from the click. It never writes the session's
/// rest. Play after Skip (`toggleRest` in `src/routineProgramming.js`) uses
/// `restPaused || session.restSeconds || 90`.
final class RestParityTests: XCTestCase {
  private let now = 1_792_700_000_000.0

  /// The web's `restAfter` deadline, transcribed for comparison.
  private func webRestEnd(entryRest: Int?, sessionRest: Int?, clickedAt: Double) -> Double {
    clickedAt + Double(entryRest ?? sessionRest ?? 90) * 1_000
  }

  private func workspace(entryRest: Int?, sessionRest: Int, profileRest: Int) -> Workspace {
    var routine = Fixtures.routine()
    routine.exercises[0].restSeconds = entryRest
    var workspace = Workspace(routines: [routine])
    workspace.profile.restSeconds = profileRest
    workspace.active = try! WorkoutEngine.start(
      routine: routine, now: now, restSeconds: sessionRest)
    return workspace
  }

  func testCompletedSetRestMatchesTheWebForEveryCombination() throws {
    // (exercise rest, session rest, profile rest)
    let cases: [(Int?, Int, Int)] = [
      (nil, 90, 90), (nil, 120, 90), (nil, 60, 180), (45, 120, 90), (180, 90, 60), (600, 10, 90),
    ]
    for (entryRest, sessionRest, profileRest) in cases {
      let start = workspace(entryRest: entryRest, sessionRest: sessionRest, profileRest: profileRest)
      let ticked = try WorkoutEngine.toggleSet(
        in: start, entryIndex: 0, setIndex: 0, now: now + 5_000, catalog: Fixtures.catalog)
      let label = "exercise \(entryRest.map(String.init) ?? "nil"), session \(sessionRest)"
      XCTAssertEqual(
        ticked.active?.restEnd,
        webRestEnd(entryRest: entryRest, sessionRest: sessionRest, clickedAt: now + 5_000), label)
      // The session's rest is the session default on both platforms, never the last exercise's.
      XCTAssertEqual(ticked.active?.restSeconds, sessionRest, label)
    }
  }

  func testSessionRestChosenOnTheWebOutranksTheProfileRest() throws {
    // The web's in-session 60/90/120 choice sets `session.restSeconds`; the profile says 90.
    let start = workspace(entryRest: nil, sessionRest: 120, profileRest: 90)
    let ticked = try WorkoutEngine.toggleSet(
      in: start, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(ticked.active?.restEnd, now + 120_000)
  }

  func testCustomExerciseRestLeavesTheSessionDefaultForPlayAfterSkip() throws {
    var routine = Fixtures.routine()
    routine.exercises[0].restSeconds = 180
    routine.exercises.append(Prescription(exerciseId: "single-row", sets: 2, reps: 8, weight: 20))
    var workspace = Workspace(routines: [routine])
    workspace.active = try WorkoutEngine.start(routine: routine, now: now, restSeconds: 90)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active?.restEnd, now + 180_000)
    XCTAssertEqual(workspace.active?.restSeconds, 90)
    workspace = try WorkoutEngine.skipRest(in: workspace)
    let later = now + 300_000
    workspace = try WorkoutEngine.resumeRest(in: workspace, now: later)
    // Web: now + (restPaused || session.restSeconds || 90) * 1000.
    XCTAssertEqual(workspace.active?.restEnd, later + 90_000)
  }

  func testRestLengthIsTheProgrammedRestOfTheExerciseThatStartedIt() throws {
    var routine = Fixtures.routine()
    routine.exercises[0].restSeconds = 180
    routine.exercises.append(
      Prescription(exerciseId: "single-row", sets: 2, reps: 8, weight: 20, restSeconds: 45))
    var workspace = Workspace(routines: [routine])
    workspace.active = try WorkoutEngine.start(routine: routine, now: now, restSeconds: 90)
    // Nothing ticked: the session default.
    XCTAssertEqual(WorkoutEngine.restLength(workspace.active!), 90)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(WorkoutEngine.restLength(workspace.active!), 180)
    // The first exercise finished: the screen moves on, the rest is still the first one's.
    for set in 1..<3 {
      workspace = try WorkoutEngine.toggleSet(
        in: workspace, entryIndex: 0, setIndex: set, now: now, catalog: Fixtures.catalog)
    }
    XCTAssertEqual(WorkoutEngine.resumeIndex(workspace.active!), 1)
    XCTAssertEqual(WorkoutEngine.restLength(workspace.active!), 180)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 1, setIndex: 0, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(WorkoutEngine.restLength(workspace.active!), 45)
    XCTAssertEqual(workspace.active?.restEnd, now + 45_000)
  }

  func testSupersetRestLengthIsTheLastMembersRest() throws {
    var routine = Fixtures.routine()
    routine.exercises[0].groupId = "pair"
    routine.exercises[0].restSeconds = 30
    routine.exercises.append(
      Prescription(
        exerciseId: "single-row", sets: 3, reps: 8, weight: 20, restSeconds: 150, groupId: "pair"))
    var workspace = Workspace(routines: [routine])
    workspace.active = try WorkoutEngine.start(routine: routine, now: now, restSeconds: 90)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 1, setIndex: 0, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active?.restEnd, now + 150_000)
    XCTAssertEqual(WorkoutEngine.restLength(workspace.active!), 150)
  }

  // MARK: O9-04, an explicit target state

  func testCompletingASetAnotherSurfaceAlreadyCompletedLeavesItDone() throws {
    var workspace = Fixtures.active(now: now)
    // The Lock Screen's Complete set landed first.
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    let restEnd = workspace.active?.restEnd
    // The in-app tap the person made while seeing the set open still means "complete".
    let after = try WorkoutEngine.setCompletion(
      in: workspace, entryIndex: 0, setIndex: 0, done: true, now: now + 3_000,
      catalog: Fixtures.catalog)
    XCTAssertEqual(after.active?.exercises[0].sets[0].done, true)
    XCTAssertEqual(after.active?.restEnd, restEnd)
    XCTAssertEqual(after, workspace)
    // And reopening an already reopened set changes nothing either.
    let reopened = try WorkoutEngine.setCompletion(
      in: Fixtures.active(now: now), entryIndex: 0, setIndex: 0, done: false, now: now,
      catalog: Fixtures.catalog)
    XCTAssertEqual(reopened.active?.exercises[0].sets[0].done, false)
    XCTAssertNil(reopened.active?.restEnd)
  }

  func testExplicitCompletionStillStartsAndReopensLikeAToggle() throws {
    var workspace = Fixtures.active(now: now)
    workspace = try WorkoutEngine.setCompletion(
      in: workspace, entryIndex: 0, setIndex: 1, done: true, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active?.exercises[0].sets[1].done, true)
    XCTAssertEqual(workspace.active?.restEnd, now + 90_000)
    workspace = try WorkoutEngine.setCompletion(
      in: workspace, entryIndex: 0, setIndex: 1, done: false, now: now, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active?.exercises[0].sets[1].done, false)
    XCTAssertThrowsError(
      try WorkoutEngine.setCompletion(
        in: workspace, entryIndex: 0, setIndex: 9, done: true, now: now, catalog: Fixtures.catalog))
  }

  // MARK: L-4, validate what changed

  func testTapsValidateTheActiveSessionAndLeaveHistoryToTheStore() throws {
    var workspace = Fixtures.active(now: now)
    // A history record the engine did not touch. Only the full validation, which
    // `WorkspaceStore.save` runs before every write, looks at it.
    var old = try WorkoutEngine.start(routine: Fixtures.routine(), now: now - 86_400_000)
    old.exercises[0].sets[0].done = true
    old.date = "2026-10-03T10:00:00.000Z"
    old.duration = 600
    old.exercises[0].exerciseId = "not-in-this-catalogue"
    workspace.history = [old]
    XCTAssertThrowsError(try workspace.validate(catalog: Fixtures.catalog))
    // Engine operations on the active session no longer revisit the whole history.
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    workspace = try WorkoutEngine.pauseRest(in: workspace, now: now + 1_000)
    workspace = try WorkoutEngine.resumeRest(in: workspace, now: now + 2_000)
    workspace = try WorkoutEngine.adjustRest(in: workspace, by: 15, now: now + 2_000)
    workspace = try WorkoutEngine.skipRest(in: workspace)
    // A problem in the session being changed is still refused at once.
    var broken = workspace
    broken.active!.exercises[0].sets[1].weight = 5_000
    XCTAssertThrowsError(
      try WorkoutEngine.toggleSet(
        in: broken, entryIndex: 0, setIndex: 1, now: now, catalog: Fixtures.catalog))
    broken = workspace
    broken.active!.exercises[0].exerciseId = "unknown-movement"
    XCTAssertThrowsError(
      try WorkoutEngine.toggleSet(
        in: broken, entryIndex: 0, setIndex: 1, now: now, catalog: Fixtures.catalog))
    broken = workspace
    broken.active!.restSeconds = 5
    XCTAssertThrowsError(try WorkoutEngine.skipRest(in: broken))
  }

  func testFinishValidatesTheFinishedSessionAndItsPlaceInHistory() throws {
    var workspace = Fixtures.active(now: now)
    workspace = try WorkoutEngine.toggleSet(
      in: workspace, entryIndex: 0, setIndex: 0, now: now, catalog: Fixtures.catalog)
    var duplicate = workspace
    var copy = duplicate.active!
    copy.date = "2026-10-03T10:00:00.000Z"
    copy.duration = 60
    duplicate.history = [copy]
    XCTAssertThrowsError(
      try WorkoutEngine.finish(duplicate, now: now + 60_000, catalog: Fixtures.catalog))
    var unknown = workspace
    unknown.active!.exercises[0].exerciseId = "unknown-movement"
    XCTAssertThrowsError(
      try WorkoutEngine.finish(unknown, now: now + 60_000, catalog: Fixtures.catalog))
    let finished = try WorkoutEngine.finish(workspace, now: now + 60_000, catalog: Fixtures.catalog)
    XCTAssertNoThrow(try finished.validate(catalog: Fixtures.catalog))
  }
}
