import XCTest

/// Walks the primary screens of a fresh local workspace and attaches a
/// screenshot of each one. It records evidence for design reviews (run once in
/// light and once in dark appearance); the assertions only check that each
/// screen was actually reached, so a screenshot never shows the wrong screen.
final class ScreenshotTourTests: XCTestCase {
  @MainActor
  private func capture(_ app: XCUIApplication, _ name: String) {
    // Let one-time entrances and state animations settle so the screenshot
    // shows the resting state, not a frame mid-transition.
    _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: 1.2)
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testPrimaryScreensTour() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    app.applyReviewAppearance()

    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 30))
    capture(app, "01-today")

    let plan = app.trainingTab("Plan")
    plan.tap()
    let routine = app.staticTexts["Upper body strength"].firstMatch
    XCTAssertTrue(routine.waitForExistence(timeout: 10))
    capture(app, "02-plan")
    routine.tap()
    let startRoutine = app.buttons["start-routine-workout"]
    XCTAssertTrue(startRoutine.waitForExistence(timeout: 10))
    capture(app, "03-routine-detail")

    startRoutine.tap()
    app.continueWorkoutOnIPhone()
    let firstSet = app.buttons["complete-set-0-0"]
    XCTAssertTrue(firstSet.waitForExistence(timeout: 10))
    capture(app, "04-workout")
    firstSet.tap()
    XCTAssertTrue(
      NSPredicate(format: "value == %@", "Completed").evaluate(with: firstSet)
        || firstSet.waitForValue("Completed", timeout: 10))
    capture(app, "05-set-completed-rest")

    app.buttons["finish-workout"].firstMatch.tap()
    let confirm = app.alerts.buttons["finish-confirm"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 10))
    confirm.tap()
    let receipt = app.descendants(matching: .any).matching(identifier: "receipt-screen").firstMatch
    XCTAssertTrue(receipt.waitForExistence(timeout: 10))
    capture(app, "06-receipt")
    app.buttons["receipt-done"].firstMatch.tap()

    let progress = app.trainingTab("Progress")
    XCTAssertTrue(progress.waitForExistence(timeout: 10))
    progress.tap()
    XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.descendants(matching: .any).matching(identifier: "lifting-volume-chart")
        .firstMatch.waitForExistence(timeout: 10))
    capture(app, "07-progress")

    app.trainingTab("You").tap()
    XCTAssertTrue(app.navigationBars["You"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["account-sign-in"].waitForExistence(timeout: 10))
    capture(app, "08-you")

    app.trainingTab("Today").tap()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 10))
    capture(app, "09-today-after-workout")
  }

  @MainActor
  func testLibrarySearchAndTechniqueGuideTour() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    app.applyReviewAppearance()
    let plan = app.trainingTab("Plan")
    XCTAssertTrue(plan.waitForExistence(timeout: 20))
    plan.tap()
    let libraryLink = app.staticTexts["Exercise library"].firstMatch
    app.revealTrainingControl(libraryLink)
    XCTAssertTrue(libraryLink.exists && libraryLink.isHittable)
    libraryLink.tap()
    XCTAssertTrue(app.navigationBars["Exercise library"].waitForExistence(timeout: 10))
    let library = app.descendants(matching: .any).matching(identifier: "exercise-library")
      .firstMatch
    XCTAssertTrue(library.waitForExistence(timeout: 10))
    capture(app, "10-library")

    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Barbell bench press")
    // A row is one element (name, muscle, equipment), so it is found by its ID.
    let result = app.descendants(matching: .any).matching(identifier: "exercise-row-bench")
      .firstMatch
    XCTAssertTrue(result.waitForExistence(timeout: 10))
    capture(app, "11-library-search")
    result.tap()
    XCTAssertTrue(app.navigationBars["Barbell bench press"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Barbell bench press"].waitForExistence(timeout: 10))
    capture(app, "12-technique-guide")
  }

  @MainActor
  func testTimedHoldTour() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    app.applyReviewAppearance()
    let plan = app.trainingTab("Plan")
    XCTAssertTrue(plan.waitForExistence(timeout: 20))
    plan.tap()
    let routine = app.staticTexts["Lower body foundation"].firstMatch
    app.revealTrainingControl(routine)
    XCTAssertTrue(routine.exists && routine.isHittable)
    routine.tap()
    let start = app.buttons["start-routine-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    app.continueWorkoutOnIPhone()
    let choose = app.buttons.matching(
      NSPredicate(format: "label CONTAINS %@", "Choose exercise")
    ).firstMatch
    XCTAssertTrue(choose.waitForExistence(timeout: 10))
    choose.tap()
    // Each entry also names its progress ("6. Forearm plank · 0/3").
    let plank = app.buttons.matching(
      NSPredicate(format: "label BEGINSWITH %@", "6. Forearm plank")
    ).firstMatch
    XCTAssertTrue(plank.waitForExistence(timeout: 10))
    plank.tap()
    let holdStart = app.buttons["hold-start"]
    app.revealTrainingControl(holdStart)
    XCTAssertTrue(holdStart.exists && holdStart.isHittable)
    capture(app, "13-hold-ready")
    holdStart.tap()
    let pause = app.buttons["hold-toggle"]
    XCTAssertTrue(pause.waitForExistence(timeout: 10))
    XCTAssertEqual(pause.label, "Pause hold timer")
    let remaining = app.descendants(matching: .any).matching(identifier: "hold-remaining")
      .firstMatch
    XCTAssertTrue(remaining.exists)
    capture(app, "14-hold-running")
    pause.tap()
    XCTAssertTrue(pause.waitForValueLabel("Resume hold timer", timeout: 10))
    capture(app, "15-hold-paused")
    app.buttons["hold-cancel"].tap()
    XCTAssertTrue(holdStart.waitForExistence(timeout: 10))
    let firstSet = app.buttons["complete-set-5-0"]
    app.revealTrainingControl(firstSet)
    XCTAssertTrue(firstSet.exists)
    XCTAssertEqual(firstSet.value as? String, "Not completed")
  }

  @MainActor
  func testSessionCutTour() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.openPinnedSessionCut()
    capture(app, "18-cut-pinned-exercise")

    // The six movements retain 3, 2, 2, 1, 1, 1 sets. With the row done
    // on each side, 360 s of work and nine 90 s rests round up to 20 min.
    let estimate = app.descendants(matching: .any).matching(identifier: "cut-summary").firstMatch
    app.scrollViews.firstMatch.swipeDown()
    app.revealSessionControl(estimate, direction: .down)
    let value = estimate.value as? String ?? ""
    XCTAssertTrue(value.contains("about 20 minutes"), value)
    XCTAssertTrue(value.contains("10 sets kept out of 18"), value)
    capture(app, "19-session-cut")

    let start = app.buttons["cut-start"]
    app.revealSessionControl(start)
    XCTAssertTrue(start.isEnabled)
    start.tap()
    app.continueWorkoutOnIPhone()
    let map = app.buttons["workout-set-map"]
    XCTAssertTrue(map.waitForValue("0 of 10 sets done", timeout: 10))
    let firstSet = app.buttons["complete-set-0-0"]
    app.revealSessionControl(firstSet)
    firstSet.tap()
    XCTAssertTrue(firstSet.waitForValue("Completed", timeout: 10))
    XCTAssertTrue(map.waitForValue("1 of 10 sets done", timeout: 10))
    app.revealSessionControl(map, direction: .down)
    map.tap()
    let bench = app.buttons["workout-map-0"]
    XCTAssertTrue(bench.waitForExistence(timeout: 10))
    XCTAssertTrue((bench.value as? String)?.hasPrefix("1 of 3 sets done") == true)
    let row = app.buttons["workout-map-1"]
    app.revealSessionControl(row)
    capture(app, "20-workout-set-map")
    row.tap()
    XCTAssertTrue(app.buttons["complete-set-1-0"].waitForExistence(timeout: 10))

    app.buttons["finish-workout"].firstMatch.tap()
    let confirm = app.alerts.buttons["finish-confirm"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 10))
    confirm.tap()
    let replay = app.buttons["receipt-replay"]
    XCTAssertTrue(replay.waitForExistence(timeout: 10))
    XCTAssertEqual(replay.value as? String, "1 of 10 sets completed")
    app.revealSessionControl(replay)
    replay.tap()
    let summary = app.descendants(matching: .any).matching(identifier: "session-replay-summary")
      .firstMatch
    XCTAssertTrue(summary.waitForExistence(timeout: 10))
    XCTAssertEqual(summary.value as? String, "1 of 10 sets completed")
    capture(app, "21-session-replay")

    let printButton = app.buttons["session-print-open"]
    app.revealSessionControl(printButton)
    printButton.tap()
    let share = app.buttons["session-print-share"]
    XCTAssertTrue(share.waitForExistence(timeout: 12))
    let poster = app.descendants(matching: .any).matching(identifier: "session-print-preview")
      .firstMatch
    XCTAssertTrue((poster.value as? String)?.contains("1 of 10 sets completed") == true)
    capture(app, "24-session-print")
    let ice = app.buttons["session-print-ice"]
    XCTAssertTrue(ice.waitForExistence(timeout: 8))
    ice.tap()
    XCTAssertTrue(ice.isSelected)
    XCTAssertTrue(share.waitForExistence(timeout: 12))
    capture(app, "25-session-print-ice")
    let right = app.buttons["session-print-right"]
    app.revealSessionControl(right)
    XCTAssertEqual(right.value as? String, "View 1 of 8")
    right.tap()
    XCTAssertTrue(right.waitForValue("View 2 of 8", timeout: 5))
    XCTAssertTrue(share.waitForExistence(timeout: 12))
    XCTAssertTrue((poster.value as? String)?.contains("Ice. View 2 of 8") == true)
    capture(app, "27-session-print-turned")
    let left = app.buttons["session-print-left"]
    left.tap()
    XCTAssertTrue(left.waitForValue("View 1 of 8", timeout: 5))
    let ember = app.buttons["session-print-ember"]
    ember.tap()
    XCTAssertTrue(share.waitForExistence(timeout: 12))
    XCTAssertTrue((poster.value as? String)?.contains("Ember. View 1 of 8") == true)
    // Exercise the entire preview without invoking the system share sheet.
    app.buttons["session-print-done"].tap()
    XCTAssertTrue(summary.waitForExistence(timeout: 10))

    app.trainingTab("Plan").tap()
    let original = app.staticTexts["Upper body strength"].firstMatch
    XCTAssertTrue(original.waitForExistence(timeout: 10))
    original.tap()
    let totals = app.staticTexts["routine-blueprint-totals"]
    XCTAssertTrue(totals.waitForExistence(timeout: 10))
    XCTAssertEqual(totals.label, "18 sets · 6 exercises")
    capture(app, "22-original-routine")
  }
}

extension XCUIElement {
  /// Waits until the element's accessibility value equals `expected`.
  fileprivate func waitForValue(_ expected: String, timeout: TimeInterval) -> Bool {
    let predicate = NSPredicate(format: "value == %@", expected)
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
    return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
  }

  fileprivate func waitForValueLabel(_ expected: String, timeout: TimeInterval) -> Bool {
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "label == %@", expected), object: self)
    return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
  }
}
