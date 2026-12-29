import XCTest

@testable import FORMACore

final class SessionCutGroupTests: XCTestCase {
  private let pair = [
    Prescription(
      exerciseId: "bench", sets: 5, reps: 6, repsMax: 8, weight: 60, groupId: "pair"),
    Prescription(
      exerciseId: "single-row", sets: 5, reps: 6, weight: 20, perSide: true, rpe: 7.5,
      restSeconds: 90, note: "Pause at the top", groupId: "pair"),
  ]

  private let rower = Prescription(
    exerciseId: "rower", sets: 1, reps: 1, durationSeconds: 120, distanceMeters: 500)

  func testUnavailableEquipmentRemovesTheEntireSuperset() {
    let cut = SessionCut.make(
      routine: Routine(name: "Mixed", exercises: pair + [rower]), catalog: Fixtures.catalog,
      restSeconds: 60, minutes: 30, pinned: [], excludedEquipment: ["Dumbbell"])

    XCTAssertNil(cut.issue)
    XCTAssertEqual(cut.counts, [0, 0, 1])
    XCTAssertEqual(cut.result?.exercises, [rower])
  }

  func testPinConflictsWhenOnlyThePartnerNeedsUnavailableEquipment() throws {
    let cut = SessionCut.make(
      routine: Routine(name: "Mixed", exercises: pair + [rower]), catalog: Fixtures.catalog,
      restSeconds: 60, minutes: 30, pinned: [0], excludedEquipment: ["Dumbbell"])

    XCTAssertNil(cut.result)
    XCTAssertFalse(try XCTUnwrap(cut.issue).isEmpty)
  }

  func testShorteningKeepsCompleteRoundsAndAllOtherTargets() throws {
    let cut = SessionCut.make(
      routine: Routine(name: "Upper", exercises: pair), catalog: Fixtures.catalog,
      restSeconds: 60, minutes: 5, pinned: [], excludedEquipment: [])

    let rounds = try XCTUnwrap(cut.counts.first)
    XCTAssertTrue((1..<5).contains(rounds))
    XCTAssertEqual(cut.counts, [rounds, rounds])
    var expected = pair
    for index in expected.indices { expected[index].sets = rounds }
    XCTAssertEqual(cut.result?.exercises, expected)
  }

  func testPinningOneMemberRequiresEveryRoundEvenWhenTimeIsShort() {
    let routine = Routine(name: "Upper", exercises: pair)
    let short = SessionCut.make(
      routine: routine, catalog: Fixtures.catalog, restSeconds: 60, minutes: 5,
      pinned: [1], excludedEquipment: [])
    XCTAssertNil(short.result)
    XCTAssertNotNil(short.issue)

    let full = SessionCut.make(
      routine: routine, catalog: Fixtures.catalog, restSeconds: 60, minutes: 30,
      pinned: [1], excludedEquipment: [])
    XCTAssertNil(full.issue)
    XCTAssertEqual(full.counts, [5, 5])
    XCTAssertEqual(full.result?.exercises, pair)
  }
}
