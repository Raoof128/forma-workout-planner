import XCTest

/// Owner-reported workout defects from build 1.0.0 (2): typed reps fill the
/// later sets as on the website, and a set can be removed or deleted.
final class WorkoutSetEditingUITests: XCTestCase {
  @MainActor
  private func startWorkout() -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 15))
    start.tap()
    app.continueWorkoutOnIPhone()
    return app
  }

  /// The seed's first exercise is three sets of 10 at 40 kg: typing 12 reps
  /// once shows 12 on every set, and they save as 12.
  @MainActor
  func testTypedRepsFillTheRemainingSets() {
    let app = startWorkout()
    let first = app.textFields["set-value-0-0-reps"]
    XCTAssertTrue(first.waitForExistence(timeout: 15))
    XCTAssertEqual(first.label, "Set 1, Repetitions")
    XCTAssertEqual(app.textFields["set-value-0-0-weight"].label, "Set 1, Weight in kilograms")
    first.tap()
    first.doubleTap()
    first.typeText(XCUIKeyboardKey.delete.rawValue + "12")
    for set in 1...2 {
      XCTAssertTrue(
        app.textFields["set-value-0-\(set)-reps"].waitForEditedValue("12", timeout: 10),
        "set \(set + 1)")
    }
    app.buttons["save-workout-drafts"].firstMatch.tap()
    app.buttons["complete-set-0-2"].tap()
    XCTAssertTrue(app.buttons["complete-set-0-2"].waitForEditedValue("Completed", timeout: 10))
    XCTAssertEqual(app.textFields["set-value-0-2-reps"].value as? String, "12")
  }

  /// "Remove set" takes the last open set; a completed set is deleted from its
  /// own menu after a confirmation; the last remaining set cannot go.
  @MainActor
  func testSetsCanBeRemovedButNeverTheLastOne() {
    let app = startWorkout()
    let remove = app.buttons["remove-set"]
    XCTAssertTrue(remove.waitForExistence(timeout: 15))
    remove.tap()
    XCTAssertTrue(app.buttons["complete-set-0-2"].waitForNonExistence(timeout: 10))

    let first = app.buttons["complete-set-0-0"]
    first.tap()
    XCTAssertTrue(first.waitForEditedValue("Completed", timeout: 10))
    first.press(forDuration: 1.0)
    let delete = app.buttons["delete-set-0-0"].firstMatch
    XCTAssertTrue(delete.waitForExistence(timeout: 10))
    delete.tap()
    let confirm = app.buttons["delete-set-confirm"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 10))
    confirm.tap()
    XCTAssertTrue(app.buttons["complete-set-0-1"].waitForNonExistence(timeout: 10))
    XCTAssertEqual(app.buttons["complete-set-0-0"].value as? String, "Not completed")
    XCTAssertFalse(app.buttons["remove-set"].exists)
  }
}

extension XCUIElement {
  fileprivate func waitForEditedValue(_ expected: String, timeout: TimeInterval) -> Bool {
    XCTWaiter.wait(
      for: [
        XCTNSPredicateExpectation(
          predicate: NSPredicate(format: "value == %@", expected), object: self)
      ], timeout: timeout) == .completed
  }
}
