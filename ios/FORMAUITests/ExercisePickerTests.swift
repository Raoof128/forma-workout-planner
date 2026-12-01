import XCTest

/// The routine editor's exercise picker: choose several, then Add once.
final class ExercisePickerTests: XCTestCase {
  @MainActor
  func testChoosingSeveralExercisesAddsThemInOrderOnlyAfterAdd() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    let plan = app.trainingTab("Plan")
    XCTAssertTrue(plan.waitForExistence(timeout: 20))
    plan.tap()
    let create = app.buttons["create-routine"]
    app.revealTrainingControl(create)
    XCTAssertTrue(create.exists && create.isHittable)
    create.tap()
    XCTAssertTrue(app.textFields["routine-name"].waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["save-routine"].isEnabled, "A new routine still needs an exercise")

    openPicker(in: app)
    let add = app.buttons["exercise-picker-add"]
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    XCTAssertFalse(add.isEnabled, "Nothing chosen yet")

    // Choose two exercises from two different searches: a choice survives a new search.
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Barbell bench press")
    let bench = row("bench", in: app)
    XCTAssertTrue(bench.waitForExistence(timeout: 10))
    bench.tap()
    XCTAssertTrue(bench.isSelected)
    XCTAssertEqual(add.label, "Add 1 exercise")
    XCTAssertTrue(app.buttons["exercise-picker-cancel"].exists, "Leaving now needs Cancel or Add")

    search.tap()
    search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 24))
    search.typeText("Standing calf raise")
    let calf = row("calf", in: app)
    XCTAssertTrue(calf.waitForExistence(timeout: 10))
    calf.tap()
    XCTAssertEqual(add.label, "Add 2 exercises")

    // Tapping a chosen row again removes it; choosing it again puts it back.
    calf.tap()
    XCTAssertEqual(add.label, "Add 1 exercise")
    calf.tap()
    XCTAssertEqual(add.label, "Add 2 exercises")

    add.tap()
    XCTAssertTrue(app.navigationBars["New routine"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Barbell bench press"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Standing calf raise"].firstMatch.exists)
    XCTAssertTrue(app.buttons["save-routine"].isEnabled)

    // Back in the picker, the routine's exercises are marked, and Cancel adds nothing.
    openPicker(in: app)
    let marked = app.searchFields.firstMatch
    XCTAssertTrue(marked.waitForExistence(timeout: 10))
    marked.tap()
    marked.typeText("Barbell bench press")
    let again = row("bench", in: app)
    XCTAssertTrue(again.waitForExistence(timeout: 10))
    XCTAssertEqual(again.value as? String, "Already in this routine")
    // The guide is its own named button, reachable by Voice Control.
    XCTAssertTrue(app.buttons["exercise-guide-bench"].exists)
    again.tap()
    XCTAssertTrue(again.isSelected)
    app.buttons["exercise-picker-cancel"].tap()
    // Cancel asks first; "Keep choosing" keeps the choice.
    let keep = app.buttons["Keep choosing"]
    XCTAssertTrue(keep.waitForExistence(timeout: 10))
    keep.tap()
    XCTAssertTrue(again.isSelected)
    app.buttons["exercise-picker-cancel"].tap()
    let discardChoices = app.buttons["Discard choices"]
    XCTAssertTrue(discardChoices.waitForExistence(timeout: 10))
    discardChoices.tap()
    XCTAssertTrue(app.navigationBars["New routine"].waitForExistence(timeout: 10))
    XCTAssertEqual(
      app.staticTexts.matching(NSPredicate(format: "label == %@", "Barbell bench press")).count, 1,
      "Cancel added nothing")

    app.buttons["Cancel"].tap()
    let discard = app.buttons["Discard changes"]
    XCTAssertTrue(discard.waitForExistence(timeout: 10))
    discard.tap()
  }

  @MainActor
  func testLibraryFiltersAreTogglesAndClearTogether() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    let plan = app.trainingTab("Plan")
    XCTAssertTrue(plan.waitForExistence(timeout: 20))
    plan.tap()
    let libraryLink = app.staticTexts["Exercise library"].firstMatch
    app.revealTrainingControl(libraryLink)
    libraryLink.tap()
    XCTAssertTrue(
      app.descendants(matching: .any).matching(identifier: "exercise-library").firstMatch
        .waitForExistence(timeout: 10))

    let chest = app.buttons["exercise-filter-muscle-Chest"]
    XCTAssertTrue(chest.waitForExistence(timeout: 10))
    XCTAssertFalse(isOn(chest))
    chest.tap()
    XCTAssertTrue(isOn(chest))
    let barbell = app.buttons["exercise-filter-equipment-barbell"]
    XCTAssertTrue(barbell.exists)
    barbell.tap()
    XCTAssertTrue(isOn(barbell))
    XCTAssertTrue(row("bench", in: app).waitForExistence(timeout: 10))

    let clear = app.buttons["exercise-filters-clear"]
    XCTAssertTrue(clear.waitForExistence(timeout: 10))
    clear.tap()
    XCTAssertFalse(isOn(chest))
    XCTAssertFalse(isOn(barbell))
    XCTAssertFalse(clear.exists)
  }

  /// A chip's state. Its accessibility value is "On" or "Off"; with the
  /// toggle trait some iOS versions report a switch's "1" or "0" instead.
  @MainActor
  private func isOn(_ chip: XCUIElement) -> Bool {
    let value = chip.value as? String
    XCTAssertTrue(["On", "Off", "1", "0"].contains(value ?? ""), "chip value \(String(describing: value))")
    return value == "On" || value == "1"
  }

  @MainActor
  private func openPicker(in app: XCUIApplication) {
    let open = app.buttons["Add exercise"]
    app.revealTrainingControl(open)
    XCTAssertTrue(open.exists && open.isHittable)
    open.tap()
    XCTAssertTrue(
      app.descendants(matching: .any).matching(identifier: "exercise-picker").firstMatch
        .waitForExistence(timeout: 10))
  }

  @MainActor
  private func row(_ id: String, in app: XCUIApplication) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: "exercise-row-\(id)").firstMatch
  }
}
