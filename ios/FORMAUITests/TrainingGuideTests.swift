import XCTest

final class TrainingGuideTests: XCTestCase {
  @MainActor
  func testGuestCanReadAndCollapseTheTrainingGuideInYou() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    let you = app.trainingTab("You")
    XCTAssertTrue(you.waitForExistence(timeout: 20))
    you.tap()
    XCTAssertTrue(app.navigationBars["You"].waitForExistence(timeout: 10))

    let guide = app.buttons["training-guide"].firstMatch
    app.revealTrainingControl(guide)
    XCTAssertTrue(guide.isHittable)
    let topics = ["Session Cut", "Session Replay"].map { title in
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", title)).firstMatch
    }
    guide.tap()
    for topic in topics {
      app.revealTrainingControl(topic)
      XCTAssertTrue(topic.isHittable)
    }

    app.revealTrainingControl(guide, direction: .down)
    XCTAssertTrue(guide.isHittable)
    guide.tap()
    let collapsed = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "exists == false"), object: topics[0])
    XCTAssertEqual(XCTWaiter.wait(for: [collapsed], timeout: 5), .completed)
    XCTAssertTrue(app.navigationBars["You"].exists)
  }
}
