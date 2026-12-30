import XCTest

final class SessionCutUITests: XCTestCase {
  @MainActor
  func testUnavailableBarbellBlocksPinnedBenchUntilUnpinned() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.openPinnedSessionCut()

    let barbell = app.buttons["cut-equipment-0"]
    app.revealCutOption(barbell, direction: .down)
    XCTAssertTrue(barbell.label.contains("Barbell"))
    barbell.tap()
    XCTAssertTrue(barbell.isSelected)

    let issue = app.descendants(matching: .any).matching(identifier: "cut-issue").firstMatch
    XCTAssertTrue(issue.waitForExistence(timeout: 10))
    XCTAssertTrue(issue.label.localizedCaseInsensitiveContains("pinned"))
    XCTAssertTrue(issue.label.localizedCaseInsensitiveContains("equipment"))
    let start = app.buttons["cut-start"]
    XCTAssertTrue(start.exists)
    XCTAssertFalse(start.isEnabled)
    let conflict = XCTAttachment(screenshot: app.screenshot())
    conflict.name = "26-equipment-conflict"
    conflict.lifetime = .keepAlways
    add(conflict)

    // Keep the equipment unavailable. Recovery must omit the bench, even when
    // the start flow refreshes the saved routine before opening the workout.
    let bench = app.buttons["cut-pin-0"]
    app.revealCutOption(bench)
    XCTAssertLessThan(bench.frame.midY, start.frame.minY)
    bench.tap()
    XCTAssertFalse(bench.isSelected)
    app.revealSessionControl(start)
    XCTAssertTrue(start.isEnabled)
    XCTAssertFalse(issue.exists)
    start.tap()
    app.continueWorkoutOnIPhone()
    XCTAssertTrue(app.staticTexts["One-arm dumbbell row"].waitForExistence(timeout: 10))
    // Check the actual workout, including all five retained movements in order.
    // SwiftUI applies the uppercase display style to the exercise counter.
    let counter = app.staticTexts.matching(
      NSPredicate(format: "label ==[c] %@", "Exercise 1 of 5")
    ).firstMatch
    XCTAssertTrue(counter.waitForExistence(timeout: 5))
    let map = app.buttons["workout-set-map"]
    app.revealSessionControl(map, direction: .down)
    map.tap()
    let movements = [
      "One-arm dumbbell row", "Dumbbell shoulder press", "Lat pulldown",
      "Dumbbell biceps curl", "Cable triceps pushdown",
    ]
    XCTAssertTrue(app.buttons["workout-map-0"].waitForExistence(timeout: 5))
    for (index, movement) in movements.enumerated() {
      XCTAssertEqual(app.buttons["workout-map-\(index)"].label, "\(index + 1). \(movement)")
    }
    XCTAssertFalse(app.buttons["workout-map-5"].exists)
  }
}

extension XCUIApplication {
  /// Both journeys start independently, including when XCTest randomizes test order.
  @MainActor
  func openPinnedSessionCut() {
    launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    launch()
    prepareReviewViewport()
    applyReviewAppearance()
    XCTAssertTrue(buttons["start-workout"].waitForExistence(timeout: 30))
    let cut = buttons["today-session-cut"]
    revealSessionControl(cut)
    cut.tap()

    // Start away from the default, so a disconnected time control can't pass.
    let shorter = buttons["cut-minutes-10"]
    XCTAssertTrue(shorter.waitForExistence(timeout: 10))
    revealSessionControl(shorter)
    shorter.tap()
    XCTAssertTrue(shorter.isSelected)
    let twenty = buttons["cut-minutes-20"]
    twenty.tap()
    XCTAssertTrue(twenty.isSelected)
    let bench = buttons["cut-pin-0"]
    revealCutOption(bench)
    bench.tap()
    XCTAssertTrue(bench.isSelected)
  }

  /// SwiftUI can report a cell behind the navigation bar as hittable. A tap
  /// there scrolls to the top instead. Use short, bounded drags until the
  /// whole option is between the header and the fixed action or its warning.
  @MainActor
  func revealCutOption(
    _ option: XCUIElement, direction: TrainingScrollDirection = .up,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    let header = navigationBars.firstMatch
    let action = buttons["cut-start"]
    let warning = descendants(matching: .any).matching(identifier: "cut-issue").firstMatch
    let viewport = frame
    let origin = coordinate(withNormalizedOffset: .zero)
    for _ in 0..<10 {
      let top = max(header.exists ? header.frame.maxY : 0, viewport.minY + 108) + 8
      let lowerEdge =
        warning.exists
        ? warning.frame.minY : (action.exists ? action.frame.minY : viewport.maxY - 100)
      let bottom = min(viewport.maxY - 100, lowerEdge) - 12
      guard bottom - top >= 80 else { break }
      var upward = direction == .up
      if option.exists {
        let target = option.frame
        if target.minY >= top, target.maxY <= bottom, option.isHittable { return }
        upward = target.midY > (top + bottom) / 2
      }
      let distance = min(164, (bottom - top) * 0.46)
      let mid = (top + bottom) / 2
      let upper = origin.withOffset(CGVector(dx: viewport.midX, dy: mid - distance / 2))
      let lower = upper.withOffset(CGVector(dx: 0, dy: distance))
      (upward ? lower : upper).press(
        forDuration: 0.05, thenDragTo: upward ? upper : lower,
        withVelocity: .slow, thenHoldForDuration: 0.1)
    }
    XCTFail("Could not bring the entire Session Cut option into view", file: file, line: line)
  }

  @MainActor
  func revealSessionControl(
    _ element: XCUIElement, direction: TrainingScrollDirection = .up,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    if !element.exists || !element.isHittable {
      revealTrainingControl(element, direction: direction)
    }
    XCTAssertTrue(element.exists && element.isHittable, file: file, line: line)
  }
}
