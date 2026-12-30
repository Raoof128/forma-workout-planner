import XCTest

extension XCUIApplication {
  /// Choose the app's own appearance for a fresh test workspace. Do this
  /// before the first frame instead of racing system UI to a settings menu.
  @MainActor
  func launchForReview() {
    let environment = ProcessInfo.processInfo.environment
    if let appearance = environment["FORMA_REVIEW_APPEARANCE"]
      ?? environment["TEST_RUNNER_FORMA_REVIEW_APPEARANCE"]
    {
      XCTAssertTrue(["Light", "Dark"].contains(appearance))
      XCTAssertTrue(launchArguments.contains("--ui-testing"))
      XCTAssertTrue(launchArguments.contains("--reset-workspace"))
      launchEnvironment["FORMA_REVIEW_APPEARANCE"] = appearance
      print("FORMA_REVIEW_APPEARANCE_REQUESTED=\(appearance)")
    }
    launch()
    prepareReviewViewport()
  }

  /// A paired Watch presents a choice before the workout opens. Exercise the
  /// real iPhone-only action so hardware journeys never start a Health workout
  /// on the person's Watch or depend on their pairing configuration.
  @MainActor
  func continueWorkoutOnIPhone(file: StaticString = #filePath, line: UInt = #line) {
    let phone = buttons["start-on-iphone"]
    let firstSet = buttons["complete-set-0-0"]
    let ready = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in phone.exists || firstSet.exists }, object: self)
    XCTAssertEqual(
      XCTWaiter.wait(for: [ready], timeout: 15), .completed,
      "Starting must reach the workout or the paired-Watch choice", file: file, line: line)
    if phone.exists {
      // The start sheet opens at its content height, so its actions are on
      // screen; a reveal swipe would resize the sheet instead of scrolling.
      if !phone.isHittable { revealTrainingControl(phone) }
      XCTAssertTrue(phone.isHittable, file: file, line: line)
      phone.tap()
    }
    XCTAssertTrue(
      firstSet.waitForExistence(timeout: 15),
      "The iPhone-only workout must open", file: file, line: line)
  }

  /// Orientation changes are asynchronous. A landscape case must not contaminate later journeys.
  @MainActor
  func prepareReviewViewport(file: StaticString = #filePath, line: UInt = #line) {
    XCUIDevice.shared.orientation = .portrait
    let portrait = NSPredicate { _, _ in self.frame.height > self.frame.width }
    let expectation = XCTNSPredicateExpectation(predicate: portrait, object: self)
    XCTAssertEqual(
      XCTWaiter.wait(for: [expectation], timeout: 8), .completed,
      "Review journey must start in portrait", file: file, line: line)
  }
}
