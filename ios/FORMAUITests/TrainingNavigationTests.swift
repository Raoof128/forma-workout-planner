import XCTest

final class TrainingNavigationTests: XCTestCase {
  @MainActor
  private func keepFrame(_ app: XCUIApplication, name: String) {
    _ = XCTWaiter.wait(for: [XCTestExpectation(description: "finish tab animation")], timeout: 0.7)
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  private func checkTargets(in app: XCUIApplication, selected: String) {
    var previous: CGRect?
    for name in ["today", "plan", "progress", "you"] {
      let tab = app.buttons["tab-\(name)"]
      XCTAssertTrue(tab.waitForExistence(timeout: 10))
      XCTAssertTrue(tab.isHittable, "\(name) is unreachable")
      XCTAssertEqual(tab.isSelected, name == selected)
      XCTAssertGreaterThanOrEqual(tab.frame.height, 44)
      XCTAssertGreaterThanOrEqual(tab.frame.width, 44)
      if let previous {
        XCTAssertLessThanOrEqual(tab.frame.intersection(previous).width, 1)
      }
      previous = tab.frame
    }
  }

  @MainActor
  func testSavedSetProgressTravelsWithTheBarAndResumesOnPlan() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launchForReview()
    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 20))
    start.tap()
    app.continueWorkoutOnIPhone()
    let first = app.buttons["complete-set-0-0"]
    first.tap()
    let completed = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value == %@", "Completed"), object: first)
    XCTAssertEqual(XCTWaiter.wait(for: [completed], timeout: 12), .completed)
    app.buttons["Save & close"].tap()
    let resume = app.buttons["resume-workout-accessory"]
    XCTAssertTrue(resume.waitForExistence(timeout: 15))
    app.trainingTab("Plan").tap()
    checkTargets(in: app, selected: "plan")
    XCTAssertEqual(resume.label, "Resume Upper body strength")
    XCTAssertEqual(resume.value as? String, "1 of 18 sets completed")
    XCTAssertGreaterThanOrEqual(resume.frame.height, 44)
    XCTAssertLessThanOrEqual(resume.frame.maxY, app.buttons["tab-plan"].frame.minY)
    keepFrame(app, name: "28-resume-workout")
    resume.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    XCTAssertEqual(first.value as? String, "Completed")
    app.buttons["Save & close"].tap()
    XCTAssertTrue(resume.waitForExistence(timeout: 15))
    XCTAssertTrue(app.buttons["tab-plan"].isSelected)
  }

  @MainActor
  func testAllTabsRemainReachableAfterCollapseAndSelectionStaysCorrect() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launchForReview()
    let today = app.trainingTab("Today")
    XCTAssertTrue(today.waitForExistence(timeout: 20))
    XCTAssertFalse(app.tabBars.firstMatch.exists, "Only the app's glass bar should be visible")
    XCTAssertTrue(today.isSelected)
    checkTargets(in: app, selected: "today")

    app.trainingTab("You").tap()
    let you = app.buttons["tab-you"]
    XCTAssertTrue(you.isSelected)
    app.collectionViews.firstMatch.swipeUp()
    let expand = app.buttons["expand-training-tabs"]
    XCTAssertTrue(expand.waitForExistence(timeout: 5))
    XCTAssertTrue(expand.isHittable)
    XCTAssertEqual(expand.value as? String, "You selected")
    XCTAssertGreaterThanOrEqual(expand.frame.height, 44)
    XCTAssertEqual(expand.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 4)
    keepFrame(app, name: "29-compact-tabs")
    expand.tap()
    let plan = app.trainingTab("Plan")
    XCTAssertTrue(plan.waitForExistence(timeout: 5))
    plan.tap()
    XCTAssertTrue(plan.isSelected)
    let create = app.buttons["create-routine"]
    app.revealTrainingControl(create)
    XCTAssertTrue(create.exists)
    app.trainingTab("Progress").tap()
    XCTAssertTrue(app.buttons["tab-progress"].isSelected)
    XCTAssertTrue(
      app.otherElements["progress-empty"].exists
        || app.staticTexts["No workouts yet"].exists)
  }
}

extension XCUIApplication {
  @MainActor
  func revealTrainingControl(_ element: XCUIElement, direction: TrainingScrollDirection = .up) {
    // Forms use shorter pans; retain the existing bound for ordinary scroll views.
    let attempts = collectionViews.firstMatch.exists ? 16 : 8
    for _ in 0..<attempts {
      let list = collectionViews.firstMatch
      if !list.exists {
        if element.exists && element.isHittable { return }
        let scroll = scrollViews.firstMatch
        if direction == .up { scroll.swipeUp() } else { scroll.swipeDown() }
        continue
      }
      let frame = list.frame.intersection(self.frame)
      let top = frame.minY + 80
      let bottom = min(
        frame.maxY - 100,
        keyboards.firstMatch.exists
          ? keyboards.firstMatch.frame.minY : frame.maxY)
      if element.exists && element.isHittable
        && element.frame.minY >= top && element.frame.maxY <= bottom
      {
        return
      }
      let distance = min(180, max(40, (bottom - top) * 0.6))
      var upward = direction == .up
      if element.exists {
        if element.frame.minY < top { upward = false }
        if element.frame.maxY > bottom { upward = true }
      }
      // Short drags reveal lazy rows without flinging past a whole section on SE.
      let origin = coordinate(withNormalizedOffset: .zero)
      let upper = origin.withOffset(CGVector(dx: frame.midX, dy: top))
      let lower = upper.withOffset(CGVector(dx: 0, dy: distance))
      (upward ? lower : upper).press(
        forDuration: 0.05, thenDragTo: upward ? upper : lower,
        withVelocity: .slow, thenHoldForDuration: 0.05)
    }
  }

  enum TrainingScrollDirection { case up, down }

  /// The app owns its glass navigation controls so their symbols can animate.
  /// Expand the scroll-collapsed capsule before choosing another tab.
  @MainActor
  func trainingTab(_ title: String) -> XCUIElement {
    let expand = buttons["expand-training-tabs"]
    if expand.exists { expand.tap() }
    return buttons["tab-\(title.lowercased())"]
  }
}
