import FORMACore
import XCTest

@testable import FORMA

/// Deleting a set moves the sets after it up one, so every piece of screen
/// state keyed by set position must move with them.
final class WorkoutSetRenumberingTests: XCTestCase {
  func testTheDeletedSetsDraftGoesAndLaterDraftsMoveUp() {
    let drafts = ["bench-0": "a", "bench-1": "b", "bench-2": "c", "row-1": "other"]
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "bench", deleting: 1),
      ["bench-0": "a", "bench-1": "c", "row-1": "other"])
  }

  /// Entry IDs are often UUIDs with dashes, and one entry ID may start with
  /// another's. Only "<this entry>-<whole number>" keys move.
  func testEntryIDsWithDashesAreNotConfusedWithOneAnother() {
    let drafts = ["a-1": 1, "a-2": 2, "a-1-0": 10, "a-1-1": 11]
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "a", deleting: 1),
      ["a-1": 2, "a-1-0": 10, "a-1-1": 11])
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "a-1", deleting: 0),
      ["a-1": 1, "a-2": 2, "a-1-0": 11])
  }

  func testAFieldKeyNamesItsSet() {
    XCTAssertEqual(WorkoutView.rowIndex(of: "bench-2-weight", entryID: "bench"), 2)
    XCTAssertEqual(WorkoutView.rowIndex(of: "bench-12", entryID: "bench"), 12)
    XCTAssertNil(WorkoutView.rowIndex(of: "row-2-weight", entryID: "bench"))
  }
}

extension WorkoutSetRenumberingTests {
  /// Sets reopened to correct them are remembered by key, and move the same way.
  func testReopenedSetsMoveWithTheirSets() {
    XCTAssertNil(WorkoutView.renumberedKey("bench-1", entryID: "bench", deleting: 1))
    XCTAssertEqual(WorkoutView.renumberedKey("bench-3", entryID: "bench", deleting: 1), "bench-2")
    XCTAssertEqual(WorkoutView.renumberedKey("bench-0", entryID: "bench", deleting: 1), "bench-0")
    XCTAssertEqual(WorkoutView.renumberedKey("row-3", entryID: "bench", deleting: 1), "row-3")
  }
}
