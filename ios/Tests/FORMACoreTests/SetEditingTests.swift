import Foundation
import XCTest

@testable import FORMACore

/// The web's set rules (`src/workoutSession.js`, `src/components/Workout.jsx`),
/// mirrored case for case from `unit/workout-session.test.js`.
final class SetFillRuleTests: XCTestCase {
  private func bench(_ sets: [LoggedSet]) -> SessionEntry {
    SessionEntry(exerciseId: "bench", sets: sets)
  }

  private var fiveSets: SessionEntry {
    bench([
      LoggedSet(weight: 40, reps: 10),
      LoggedSet(weight: 40, reps: 10),
      LoggedSet(weight: 45, reps: 10),
      LoggedSet(weight: 40, reps: 10, done: true),
      LoggedSet(weight: 40, reps: 10),
    ])
  }

  func testFillingCarriesAValueToLaterUnfinishedSetsThatStillMatch() {
    let filled = WorkoutEngine.updateSetValue(
      fiveSets, index: 0, field: .weight, value: 50, fill: true)
    XCTAssertEqual(filled.sets.map(\.weight), [50, 50, 45, 40, 50])
  }

  func testWithoutFillOnlyTheEditedSetChanges() {
    let single = WorkoutEngine.updateSetValue(
      fiveSets, index: 0, field: .weight, value: 50, fill: false)
    XCTAssertEqual(single.sets.map(\.weight), [50, 40, 45, 40, 40])
  }

  func testOnlyLaterSetsFollow() {
    let later = WorkoutEngine.updateSetValue(fiveSets, index: 2, field: .reps, value: 8, fill: true)
    XCTAssertEqual(later.sets.map(\.reps), [10, 10, 8, 10, 8])
  }

  func testACompletedSetNeverChangesEvenWhenItIsTheEditedOne() {
    let edited = WorkoutEngine.updateSetValue(fiveSets, index: 3, field: .reps, value: 1, fill: true)
    XCTAssertEqual(edited.sets[3].reps, 10)
  }

  func testRPEIsAlwaysPerSet() {
    var entry = fiveSets
    for index in entry.sets.indices { entry.sets[index].rpe = 7 }
    let edited = WorkoutEngine.updateSetValue(entry, index: 0, field: .rpe, value: 8, fill: true)
    XCTAssertEqual(edited.sets.map(\.rpe), [8, 7, 7, 7, 7])
  }

  func testASideFillsAndKeepsRepsAsTheTotal() {
    let sides = SetSides(left: 10, right: 10)
    let entry = SessionEntry(
      exerciseId: "lunge", perSide: true,
      sets: Array(repeating: LoggedSet(weight: 12, reps: 20, sides: sides), count: 3))
    let filled = WorkoutEngine.updateSetValue(entry, index: 0, field: .left, value: 12, fill: true)
    XCTAssertEqual(filled.sets.map { $0.sides?.left }, [12, 12, 12])
    XCTAssertEqual(filled.sets.map(\.reps), [22, 22, 22])
  }
}

/// The same rule on the text the workout screen shows while typing.
final class SetFillDraftTests: XCTestCase {
  private let english = Locale(identifier: "en_AU")

  private func drafts(_ sets: [LoggedSet]) -> [MeasurementDraft] {
    sets.map { MeasurementDraft($0, locale: english) }
  }

  func testTypingTenRepsOnceFillsEveryLaterOpenSet() {
    let sets = Array(repeating: LoggedSet(weight: 60, reps: 8), count: 4)
    let rows = drafts(sets)
    var edited = rows[0]
    edited.reps = "10"
    let changes = SetFill.changes(
      rows: rows, done: [false, false, false, false], editing: 0, to: edited, fill: true,
      locale: english)
    XCTAssertEqual(changes.keys.sorted(), [0, 1, 2, 3])
    XCTAssertEqual(changes.values.map(\.reps), ["10", "10", "10", "10"])
    XCTAssertEqual(changes.values.map(\.weight), ["60", "60", "60", "60"])
  }

  /// Each keystroke follows the one before, so "1" then "10" ends on "10"
  /// everywhere, and clearing the field first carries the blank along too.
  func testKeystrokesFollowOneAfterAnother() {
    var rows = drafts(Array(repeating: LoggedSet(weight: 60, reps: 8), count: 3))
    let done = [false, false, false]
    for text in ["", "1", "10"] {
      var edited = rows[0]
      edited.reps = text
      for (index, row) in SetFill.changes(
        rows: rows, done: done, editing: 0, to: edited, fill: true, locale: english)
      {
        rows[index] = row
      }
    }
    XCTAssertEqual(rows.map(\.reps), ["10", "10", "10"])
  }

  func testASetChangedOnPurposeADoneSetAndEarlierSetsKeepTheirValues() {
    let rows = drafts([
      LoggedSet(weight: 40, reps: 10),
      LoggedSet(weight: 40, reps: 10),
      LoggedSet(weight: 45, reps: 10),
      LoggedSet(weight: 40, reps: 10, done: true),
      LoggedSet(weight: 40, reps: 10),
    ])
    var edited = rows[1]
    edited.weight = "50"
    let changes = SetFill.changes(
      rows: rows, done: [false, false, false, true, false], editing: 1, to: edited, fill: true,
      locale: english)
    XCTAssertEqual(changes.keys.sorted(), [1, 4])
    XCTAssertEqual(changes[4]?.weight, "50")
  }

  func testTheSameNumberWrittenDifferentlyStillFollows() {
    var rows = drafts(Array(repeating: LoggedSet(weight: 60, reps: 8), count: 2))
    rows[1].weight = "60.0"
    var edited = rows[0]
    edited.weight = "62.5"
    let changes = SetFill.changes(
      rows: rows, done: [false, false], editing: 0, to: edited, fill: true, locale: english)
    XCTAssertEqual(changes[1]?.weight, "62.5")
  }

  func testFillOffOrAStrayCharacterChangesOnlyTheEditedRow() {
    let rows = drafts(Array(repeating: LoggedSet(weight: 60, reps: 8), count: 3))
    var edited = rows[0]
    edited.reps = "10"
    XCTAssertEqual(
      SetFill.changes(
        rows: rows, done: [false, false, false], editing: 0, to: edited, fill: false,
        locale: english
      ).keys.sorted(), [0])
    edited.reps = "1x"
    XCTAssertEqual(
      SetFill.changes(
        rows: rows, done: [false, false, false], editing: 0, to: edited, fill: true,
        locale: english
      ).keys.sorted(), [0])
  }

  func testSidesFollowOneSideAtATime() {
    let set = LoggedSet(weight: 12, reps: 20, sides: SetSides(left: 10, right: 10))
    let rows = drafts([set, set])
    var edited = rows[0]
    edited.left = "12"
    let changes = SetFill.changes(
      rows: rows, done: [false, false], editing: 0, to: edited, fill: true, locale: english)
    XCTAssertEqual(changes[1]?.left, "12")
    XCTAssertEqual(changes[1]?.right, "10")
  }
}

final class SetRemovalTests: XCTestCase {
  private let now = 1_792_700_000_000.0

  func testAnySetCanBeDeletedButAnExerciseKeepsOne() throws {
    var workspace = Fixtures.active(now: now)
    let entryID = workspace.active!.exercises[0].id
    workspace.active!.exercises[0].sets[1].weight = 70
    workspace = try WorkoutEngine.removeSet(
      in: workspace, entryID: entryID, setIndex: 0, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active!.exercises[0].sets.map(\.weight), [70, 60])
    workspace = try WorkoutEngine.removeSet(
      in: workspace, entryID: entryID, setIndex: 1, catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active!.exercises[0].sets.count, 1)
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(
        in: workspace, entryID: entryID, setIndex: 0, catalog: Fixtures.catalog))
    XCTAssertEqual(workspace.active!.exercises[0].sets.count, 1)
  }

  func testACompletedSetIsDeletedWithoutTouchingTheRunningRest() throws {
    var workspace = try WorkoutEngine.toggleSet(
      in: Fixtures.active(now: now), entryIndex: 0, setIndex: 0, now: now,
      catalog: Fixtures.catalog)
    let rest = workspace.active!.restEnd
    workspace = try WorkoutEngine.removeSet(
      in: workspace, entryID: workspace.active!.exercises[0].id, setIndex: 0,
      catalog: Fixtures.catalog)
    XCTAssertEqual(workspace.active!.exercises[0].sets.map(\.done), [false, false])
    XCTAssertEqual(workspace.active!.restEnd, rest)
  }

  func testAMissingSetOrExerciseIsRefused() {
    let workspace = Fixtures.active(now: now)
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(in: workspace, entryID: "gone", setIndex: 0))
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(
        in: workspace, entryID: workspace.active!.exercises[0].id, setIndex: 9))
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(in: Fixtures.workspace(), entryID: "bench", setIndex: 0))
  }

  /// A delete names the set it saw. A second tap queued behind the first, or a
  /// confirmation answered after the sets moved, deletes nothing.
  func testADeleteOfASetThatHasSinceChangedIsRefused() throws {
    var workspace = Fixtures.active(now: now)
    let entryID = workspace.active!.exercises[0].id
    workspace.active!.exercises[0].sets[2].weight = 70
    let seen = workspace.active!.exercises[0].sets[2]
    let once = try WorkoutEngine.removeSet(
      in: workspace, entryID: entryID, setIndex: 2, expecting: seen, catalog: Fixtures.catalog)
    XCTAssertEqual(once.active!.exercises[0].sets.count, 2)
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(
        in: once, entryID: entryID, setIndex: 2, expecting: seen, catalog: Fixtures.catalog))

    let first = workspace.active!.exercises[0].sets[0]
    var moved = workspace
    moved.active!.exercises[0].sets.insert(LoggedSet(weight: 99, reps: 1), at: 0)
    XCTAssertThrowsError(
      try WorkoutEngine.removeSet(
        in: moved, entryID: entryID, setIndex: 0, expecting: first, catalog: Fixtures.catalog))
    XCTAssertEqual(moved.active!.exercises[0].sets.count, 4)
  }

  /// Two queued deletes of "set 1 of 3" among identical planned sets: the
  /// first applies; the second sees 2 sets and is stale, so only one set goes.
  func testASecondQueuedDeleteOfIdenticalSetsIsStale() throws {
    let workspace = Fixtures.active(now: now)
    let entryID = workspace.active!.exercises[0].id
    let seen = workspace.active!.exercises[0].sets[0]
    XCTAssertEqual(workspace.active!.exercises[0].sets[1], seen, "identical planned sets")
    XCTAssertTrue(
      WorkoutEngine.deletionStillApplies(in: workspace, entryID: entryID, setIndex: 0, setCount: 3))
    let once = try WorkoutEngine.removeSet(
      in: workspace, entryID: entryID, setIndex: 0, expecting: seen, catalog: Fixtures.catalog)
    XCTAssertFalse(
      WorkoutEngine.deletionStillApplies(in: once, entryID: entryID, setIndex: 0, setCount: 3))
    XCTAssertFalse(
      WorkoutEngine.deletionStillApplies(in: once, entryID: entryID, setIndex: 2, setCount: 3))
    XCTAssertTrue(
      WorkoutEngine.deletionStillApplies(in: once, entryID: "gone", setIndex: 0, setCount: 3))
  }

  /// The web's "Remove set" takes the last set, only while it is open and not the only one.
  func testTheWebsRemoveSetRule() {
    var entry = SessionEntry(exerciseId: "bench", sets: [LoggedSet(), LoggedSet()])
    XCTAssertEqual(WorkoutEngine.removableLastSet(entry), 1)
    entry.sets[1].done = true
    XCTAssertNil(WorkoutEngine.removableLastSet(entry))
    entry.sets = [LoggedSet()]
    XCTAssertNil(WorkoutEngine.removableLastSet(entry))
    XCTAssertFalse(WorkoutEngine.canRemoveSet(entry))
  }
}

final class QueuedRestControlTests: XCTestCase {
  private let now = 1_792_700_000_000.0

  /// Resume tapped on a paused rest, saved after a Skip that landed first.
  func testAResumeQueuedBehindASkipChangesNothing() throws {
    var workspace = try WorkoutEngine.toggleSet(
      in: Fixtures.active(now: now), entryIndex: 0, setIndex: 0, now: now,
      catalog: Fixtures.catalog)
    workspace = try WorkoutEngine.pauseRest(in: workspace, now: now + 10_000)
    let paused = workspace
    let resumed = try WorkoutEngine.resumePausedRest(in: paused, now: now + 20_000)
    XCTAssertEqual(resumed.active?.restEnd, now + 20_000 + 80_000)
    XCTAssertNil(resumed.active?.restPaused)

    let skipped = try WorkoutEngine.skipRest(in: paused)
    let queued = try WorkoutEngine.resumePausedRest(in: skipped, now: now + 20_000)
    XCTAssertEqual(queued, skipped)
    XCTAssertNil(queued.active?.restEnd)
    // A second Resume behind the first keeps the running deadline.
    XCTAssertEqual(try WorkoutEngine.resumePausedRest(in: resumed, now: now + 25_000), resumed)
  }
}

final class CountdownTests: XCTestCase {
  private let now = 1_792_700_000_000.0

  /// "Timer stuck at 0:01": a clock a fraction of a millisecond short of the
  /// deadline read one whole second under the old `ceil`, and the dock's last
  /// timeline entry was the deadline itself, so nothing redrew it after.
  func testASubMillisecondRemainderReadsZero() {
    let end = now + 90_000
    // The next double below the deadline: about a quarter of a microsecond early.
    let hair = end.nextDown
    XCTAssertLessThan(end - hair, 0.001)
    XCTAssertEqual(max(0, ceil((end - hair) / 1_000)), 1, "the old reading")
    XCTAssertEqual(Countdown.remainingSeconds(until: end, now: hair), 0)
    var session = Fixtures.active(now: now).active!
    session.restEnd = end
    XCTAssertEqual(WorkoutEngine.remainingRest(session, now: hair), 0)
    XCTAssertEqual(WorkoutEngine.remainingRest(session, now: end), 0)
    XCTAssertEqual(WorkoutEngine.remainingRest(session, now: end + 5), 0)
  }

  func testWholeMillisecondsStillRoundUpToTheSecond() {
    XCTAssertEqual(Countdown.remainingSeconds(until: now + 1, now: now), 1)
    XCTAssertEqual(Countdown.remainingSeconds(until: now + 1_000, now: now), 1)
    XCTAssertEqual(Countdown.remainingSeconds(until: now + 1_001, now: now), 2)
    XCTAssertEqual(Countdown.remainingSeconds(until: now + 74_500, now: now), 75)
    XCTAssertEqual(
      Countdown.remainingSeconds(
        until: Date(timeIntervalSince1970: 100), at: Date(timeIntervalSince1970: 99.9999999)), 0)
  }

  /// The ticks land on each whole second before the deadline, on the deadline,
  /// and once more just past it, so the last redraw always reads zero.
  func testTicksAlignToTheDeadlineAndEndPastIt() {
    let end = Date(timeIntervalSince1970: 1_000)
    var ticks: [Date] = [Date(timeIntervalSince1970: 996.6)]
    while let next = Countdown.nextTick(after: ticks.last!, end: end) { ticks.append(next) }
    XCTAssertEqual(ticks.count, 6)
    XCTAssertEqual(ticks[0].timeIntervalSince1970, 996.6, accuracy: 0.000_001)
    XCTAssertEqual(ticks[1...4].map(\.timeIntervalSince1970), [997, 998, 999, 1_000])
    XCTAssertEqual(ticks[5].timeIntervalSince(end), Countdown.settle, accuracy: 0.000_001)
    XCTAssertEqual(ticks.map { Countdown.remainingSeconds(until: end, at: $0) }, [4, 3, 2, 1, 0, 0])
    XCTAssertTrue(ticks.last! > end)
  }

  func testAWholeSecondStartAndAnExpiredDeadline() {
    let end = Date(timeIntervalSince1970: 1_000)
    XCTAssertEqual(
      Countdown.nextTick(after: Date(timeIntervalSince1970: 998), end: end),
      Date(timeIntervalSince1970: 999))
    XCTAssertNil(Countdown.nextTick(after: Date(timeIntervalSince1970: 1_001), end: end))
  }
}
