import XCTest

final class MovementMatchPickerTests: XCTestCase {
  @MainActor
  func testPreviewStagesOnlyTheChosenMovementUntilAdd() throws {
    #if !DEBUG
      throw XCTSkip("Exercise picker tests require the isolated Debug workspace.")
    #else
      continueAfterFailure = false
      let app = XCUIApplication()
      app.launchArguments = [
        "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
        "UICTContentSizeCategoryL",
      ]
      app.launch()

      let plan = app.trainingTab("Plan")
      XCTAssertTrue(plan.waitForExistence(timeout: 20))
      plan.tap()
      let create = app.buttons["create-routine"]
      app.revealTrainingControl(create)
      XCTAssertTrue(create.isHittable)
      create.tap()
      XCTAssertTrue(app.textFields["routine-name"].waitForExistence(timeout: 10))
      let open = app.buttons["Add exercise"]
      app.revealTrainingControl(open)
      XCTAssertTrue(open.isHittable)
      open.tap()

      let search = app.searchFields.firstMatch
      XCTAssertTrue(search.waitForExistence(timeout: 10))
      search.tap()
      search.typeText("Barbell bench press")
      let guide = app.buttons["exercise-guide-bench"].firstMatch
      XCTAssertTrue(guide.waitForExistence(timeout: 10))
      guide.tap()
      let matches = app.descendants(matching: .any)
        .matching(identifier: "movement-matches-bench").firstMatch
      XCTAssertTrue(matches.waitForExistence(timeout: 10))
      matches.tap()

      let preview = app.buttons["movement-match-db-dumbbell-bench-press"].firstMatch
      XCTAssertTrue(preview.waitForExistence(timeout: 10))
      if !preview.isHittable { app.revealTrainingControl(preview) }
      preview.tap()
      let choose = app.buttons["movement-choose-db-dumbbell-bench-press"]
      XCTAssertTrue(choose.waitForExistence(timeout: 10))
      XCTAssertTrue(choose.isEnabled)
      app.buttons["Close"].firstMatch.tap()
      XCTAssertTrue(choose.waitForNonExistence(timeout: 10))
      XCTAssertTrue(preview.waitForExistence(timeout: 10))
      XCTAssertFalse(preview.isSelected, "Closing a preview must leave choices untouched")
      preview.tap()
      XCTAssertTrue(choose.waitForExistence(timeout: 10))
      choose.tap()

      XCTAssertTrue(app.buttons["exercise-picker-cancel"].waitForExistence(timeout: 10))
      let add = app.buttons["exercise-picker-add"]
      XCTAssertEqual(add.label, "Add 1 exercise")
      XCTAssertFalse(app.buttons["exercise-row-bench"].firstMatch.isSelected)
      add.tap()
      XCTAssertTrue(app.navigationBars["New routine"].waitForExistence(timeout: 10))
      XCTAssertTrue(
        app.staticTexts["Dumbbell Bench Press"].firstMatch.waitForExistence(timeout: 10))
      XCTAssertFalse(app.staticTexts["Barbell bench press"].firstMatch.exists)

      // Inspect only the editor draft. Never save a routine or start a workout.
      app.buttons["Cancel"].tap()
      let discard = app.buttons["Discard changes"]
      XCTAssertTrue(discard.waitForExistence(timeout: 10))
      discard.tap()
      XCTAssertTrue(app.navigationBars["New routine"].waitForNonExistence(timeout: 10))
    #endif
  }
}
