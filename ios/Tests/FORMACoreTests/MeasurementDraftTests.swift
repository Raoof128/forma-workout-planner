import Foundation
import XCTest

@testable import FORMACore

final class MeasurementDraftTests: XCTestCase {
  func testEditingRepsPreservesFullPrecisionLoadAndOtherMeasurements() throws {
    let original = LoggedSet(weight: 50.123456789, reps: 8, durationSeconds: 45.123456789)
    var draft = MeasurementDraft(original)
    draft.reps = "9"
    let result = try draft.value(from: original)
    XCTAssertEqual(result.weight, original.weight)
    XCTAssertEqual(result.durationSeconds, original.durationSeconds)
    XCTAssertEqual(result.reps, 9)
  }

  func testDotAndCommaDecimalsNormalizeToCanonicalKilograms() throws {
    let original = LoggedSet(weight: 0, reps: 8)
    for input in ["2.5", "2,5", " 2,5 "] {
      var draft = MeasurementDraft(original)
      draft.weight = input
      XCTAssertEqual(try draft.value(from: original).weight, 2.5)
    }
  }

  func testAmbiguousBlankAndNonFiniteDraftsNeverBecomeSavedNumbers() {
    let original = LoggedSet(weight: 40, reps: 8)
    for input in ["", " ", "NaN", "inf", "1,234.5", "1.234,5", "2 500"] {
      var draft = MeasurementDraft(original)
      draft.weight = input
      XCTAssertThrowsError(try draft.value(from: original), input)
    }
    for input in ["0", "101", "8.5", "-1"] {
      var draft = MeasurementDraft(original)
      draft.reps = input
      XCTAssertThrowsError(try draft.value(from: original), input)
    }
  }

  func testPerSideDraftKeepsTotalRepsAndRejectsInvalidSides() throws {
    let original = LoggedSet(weight: 12, reps: 16, sides: SetSides(left: 8, right: 8))
    var draft = MeasurementDraft(original)
    draft.left = "9"
    draft.right = "10"
    let result = try draft.value(from: original)
    XCTAssertEqual(result.reps, 19)
    XCTAssertEqual(result.sides, SetSides(left: 9, right: 10))
    for invalid in ["0", "101", "1.5", ""] {
      draft.left = invalid
      XCTAssertThrowsError(try draft.value(from: original))
    }
  }

  func testUnequalSidesWithinCanonicalTotalRemainEditableWithoutHiddenReps() throws {
    let original = LoggedSet(weight: 12, reps: 100, sides: SetSides(left: 60, right: 40))
    var draft = MeasurementDraft(original)
    XCTAssertEqual(try draft.value(from: original), original)
    draft.reps = "not a visible field"
    draft.weight = "12,5"
    let edited = try draft.value(from: original)
    XCTAssertEqual(edited.reps, 100)
    XCTAssertEqual(edited.sides, SetSides(left: 60, right: 40))
    XCTAssertEqual(edited.weight, 12.5)
  }

  func testPerSideDraftRejectsACombinedCountAboveTheCanonicalLimit() {
    let original = LoggedSet(weight: 12, reps: 16, sides: SetSides(left: 8, right: 8))
    var draft = MeasurementDraft(original)
    draft.left = "60"
    draft.right = "41"
    XCTAssertThrowsError(try draft.value(from: original))
  }

  func testLocaleKeyboardDigitsSaveForEveryVisibleMeasurement() throws {
    let original = LoggedSet(
      weight: 12, reps: 16, sides: SetSides(left: 8, right: 8), durationSeconds: 45,
      distanceMeters: 100)
    var draft = MeasurementDraft(original, locale: Locale(identifier: "ar_EG"))
    draft.weight = "١٢٫٥"
    draft.left = "٩"
    draft.right = "١٠"
    draft.seconds = "٤٥٫٥"
    draft.distance = "١٠٠٫٢٥"
    let value = try draft.value(from: original)
    XCTAssertEqual(value.weight, 12.5)
    XCTAssertEqual(value.reps, 19)
    XCTAssertEqual(value.sides, SetSides(left: 9, right: 10))
    XCTAssertEqual(value.durationSeconds, 45.5)
    XCTAssertEqual(value.distanceMeters, 100.25)
  }

  func testLocaleDraftDisplayPreservesPrecisionWhileOnlyRepsChange() throws {
    let original = LoggedSet(weight: 50.12345678912345, reps: 8, durationSeconds: 45.12345678912345)
    var draft = MeasurementDraft(original, locale: Locale(identifier: "fr_FR"))
    XCTAssertTrue(draft.weight.contains(","))
    draft.reps = "٩"
    let value = try draft.value(from: original)
    XCTAssertEqual(value.weight, original.weight)
    XCTAssertEqual(value.durationSeconds, original.durationSeconds)
    XCTAssertEqual(value.reps, 9)
  }

  func testCorrectingAWebBlankPreservesOtherBlanksUntilTheyAreEntered() throws {
    let partial = try JSONDecoder().decode(
      LoggedSet.self, from: Data(#"{"weight":"","reps":"","done":false}"#.utf8))
    var draft = MeasurementDraft(partial)
    XCTAssertEqual(draft.weight, "")
    XCTAssertEqual(draft.reps, "")
    draft.reps = "8"
    XCTAssertEqual(draft.invalidField(for: partial), "weight")
    XCTAssertNil(draft.invalidField(for: partial, retainingSavedBlanks: true))
    let edited = try draft.value(from: partial, retainingSavedBlanks: true)
    XCTAssertTrue(edited.isBlank(.weight))
    XCTAssertEqual(edited.value(of: .reps), 8)

    var workspace = Fixtures.active(now: 1_000)
    workspace.active?.exercises[0].sets[0] = edited
    try workspace.validate(catalog: Fixtures.catalog)
    XCTAssertThrowsError(
      try WorkoutEngine.setCompletion(
        in: workspace, entryIndex: 0, setIndex: 0, done: true, now: 2_000,
        catalog: Fixtures.catalog))

    // An actual zero is legal for weight and is distinct from the cleared field.
    draft.weight = "0"
    let corrected = try draft.value(from: edited, retainingSavedBlanks: true)
    XCTAssertFalse(corrected.hasBlankMeasurements)
    workspace.active?.exercises[0].sets[0] = corrected
    let completed = try WorkoutEngine.setCompletion(
      in: workspace, entryIndex: 0, setIndex: 0, done: true, now: 2_000, catalog: Fixtures.catalog)
    XCTAssertEqual(completed.active?.exercises[0].sets[0].done, true)
    XCTAssertEqual(completed.active?.exercises[0].sets[0].value(of: .weight), 0)
  }

  func testASingleClearedSideKeepsRepsBlankUntilBothSidesAreEntered() throws {
    let partial = try JSONDecoder().decode(
      LoggedSet.self,
      from: Data(#"{"weight":0,"reps":"","sides":{"left":"","right":8},"done":false}"#.utf8))
    var draft = MeasurementDraft(partial)
    draft.right = "9"
    let edited = try draft.value(from: partial, retainingSavedBlanks: true)
    XCTAssertTrue(edited.isBlank(.reps))
    XCTAssertTrue(edited.isBlank(.left))
    XCTAssertEqual(edited.value(of: .right), 9)
    draft.left = "7"
    let both = try draft.value(from: edited, retainingSavedBlanks: true)
    XCTAssertEqual(both.sides, SetSides(left: 7, right: 9))
    XCTAssertEqual(both.value(of: .reps), 16)
  }

  func testMissingRequiredMeasurementsStayAbsentUntilEntered() throws {
    let partial = try JSONDecoder().decode(
      LoggedSet.self,
      from: Data(#"{"weight":0,"reps":1,"distanceMeters":"","done":false}"#.utf8))
    let metric = "duration_distance"
    var draft = MeasurementDraft(partial, metric: metric)
    XCTAssertEqual(draft.seconds, "")
    XCTAssertEqual(draft.distance, "")
    XCTAssertEqual(draft.invalidField(for: partial), "seconds")
    XCTAssertEqual(MeasurementDraft(partial).seconds, "60")

    draft.weight = "2"
    let saved = try draft.value(from: partial, retainingSavedBlanks: true)
    XCTAssertNil(saved.durationSeconds)
    XCTAssertFalse(saved.isBlank(.durationSeconds))
    XCTAssertTrue(saved.isBlank(.distanceMeters))
    XCTAssertTrue(saved.hasBlankRequiredMeasurements(metric: metric))
    XCTAssertFalse(saved.hasBlankRequiredMeasurements(metric: "load_reps"))

    var workspace = Fixtures.active(now: 1_000)
    workspace.active?.exercises = [SessionEntry(exerciseId: "rower", sets: [saved])]
    try workspace.validate(catalog: Fixtures.catalog)
    XCTAssertThrowsError(
      try WorkoutEngine.setCompletion(
        in: workspace, entryIndex: 0, setIndex: 0, done: true, now: 2_000,
        catalog: Fixtures.catalog))

    draft.seconds = "30"
    let timed = try draft.value(from: saved, retainingSavedBlanks: true)
    XCTAssertEqual(timed.durationSeconds, 30)
    XCTAssertTrue(timed.isBlank(.distanceMeters))
    XCTAssertTrue(timed.hasBlankRequiredMeasurements(metric: metric))

    draft.distance = "100"
    let ready = try draft.value(from: timed, retainingSavedBlanks: true)
    XCTAssertEqual(ready.distanceMeters, 100)
    XCTAssertFalse(ready.hasBlankRequiredMeasurements(metric: metric))
    workspace.active?.exercises[0].sets[0] = ready
    let completed = try WorkoutEngine.setCompletion(
      in: workspace, entryIndex: 0, setIndex: 0, done: true, now: 2_000, catalog: Fixtures.catalog)
    XCTAssertEqual(completed.active?.exercises[0].sets[0].done, true)

    let absentDistance = LoggedSet(reps: 1)
    var distanceOnly = MeasurementDraft(absentDistance, metric: "load_distance")
    XCTAssertEqual(distanceOnly.distance, "")
    XCTAssertTrue(absentDistance.hasBlankRequiredMeasurements(metric: "load_distance"))
    distanceOnly.distance = "200"
    let editedDistance = try distanceOnly.value(from: absentDistance)
    XCTAssertEqual(editedDistance.distanceMeters, 200)
    XCTAssertNil(editedDistance.durationSeconds)
  }
}
