import FORMACore
import XCTest

@testable import FORMA

final class RoutineBlueprintMutationTests: XCTestCase {
  func testReplacementRequiresTheMostRecentlyConfirmedSnapshot() throws {
    let original = Routine(id: "a", name: "Legs")
    let changed = Routine(id: "a", name: "Legs", minutes: 30)
    let newer = Routine(id: "a", name: "Legs", minutes: 25)
    let draft = Routine(id: "a", name: "Squats")
    var routines = [changed]
    XCTAssertThrowsError(
      try RoutineDraftRules.save(draft, replacing: original, in: &routines)
    ) { error in
      XCTAssertEqual((error as? RoutineDraftConflict)?.current, changed)
    }
    routines = [newer]
    XCTAssertThrowsError(try RoutineDraftRules.save(draft, replacing: changed, in: &routines))
    XCTAssertEqual(routines, [newer])
    try RoutineDraftRules.save(draft, replacing: newer, in: &routines)
    XCTAssertEqual(routines, [draft])
  }

  func testSaveDoesNotUndoAnArchiveOrRestoreADeletedRoutineWithoutConfirmation() throws {
    let routine = Routine(id: "a", name: "Legs")
    let archived = Routine(id: "a", name: "Legs", archivedAt: 1)
    var routines = [archived]
    XCTAssertThrowsError(try RoutineDraftRules.save(routine, replacing: routine, in: &routines))
    XCTAssertEqual(routines, [archived])
    routines = []
    XCTAssertThrowsError(
      try RoutineDraftRules.save(routine, replacing: routine, in: &routines)
    ) { error in
      XCTAssertEqual(error as? RoutineDraftConflict, RoutineDraftConflict(current: nil))
    }
    XCTAssertTrue(routines.isEmpty)
    try RoutineDraftRules.save(routine, replacing: nil, in: &routines)
    XCTAssertEqual(routines, [routine])
  }

  func testNameLimitUsesTheTrimmedUTF16LengthSavedToDisk() {
    let name = String(repeating: "💪", count: 30)
    var routine = Routine(name: "  \(name)\n", exercises: [Prescription(exerciseId: "squat")])
    XCTAssertNil(RoutineDraftRules.issues(for: routine, targetError: nil) { _ in nil }.first)
    routine.name = name + "a"
    XCTAssertNotNil(RoutineDraftRules.issues(for: routine, targetError: nil) { _ in nil }.details)
  }

  func testDeleteRemovesOnlyTheConfirmedRoutineAndPreservesOrder() throws {
    let sibling = Routine(id: "a", name: "Legs")
    let target = Routine(id: "b", name: "Legs")
    let archived = Routine(id: "c", name: "Legs", archivedAt: 1)
    var routines = [sibling, target, archived]

    try RoutineDraftRules.delete(target, from: &routines)

    XCTAssertEqual(routines, [sibling, archived])
  }

  func testDeleteRejectsAChangedPrescriptionEvenWhenTheIDAndNameMatch() {
    let target = Routine(
      id: "a", name: "Legs", exercises: [Prescription(exerciseId: "squat", entryId: "s1")])
    var changed = target
    changed.exercises[0].sets += 1
    assertDeleteRejected(target, from: [changed])
  }

  func testDeleteRejectsMissingAndArchivedRoutines() {
    let target = Routine(id: "a", name: "Legs")
    let sibling = Routine(id: "b", name: "Legs")
    var archived = target
    archived.archivedAt = 1

    assertDeleteRejected(target, from: [sibling])
    assertDeleteRejected(target, from: [sibling, archived])
    assertDeleteRejected(archived, from: [sibling, archived])
  }

  private func assertDeleteRejected(
    _ target: Routine, from original: [Routine], file: StaticString = #filePath, line: UInt = #line
  ) {
    var routines = original
    XCTAssertThrowsError(
      try RoutineDraftRules.delete(target, from: &routines), file: file, line: line)
    XCTAssertEqual(routines, original, file: file, line: line)
  }
}
