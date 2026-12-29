import XCTest

final class SessionRotationTests: XCTestCase {
  @MainActor
  func testChooseAnotherSessionUpdatesTodayAndOpensLowerBodyCut() throws {
    #if !DEBUG
      throw XCTSkip("Session rotation requires the isolated Debug workspace.")
    #else
      continueAfterFailure = false
      let app = XCUIApplication()
      app.launchArguments = [
        "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
        "UICTContentSizeCategoryL",
      ]
      app.launch()
      app.prepareReviewViewport()
      let start = app.buttons["start-workout"]
      XCTAssertTrue(start.waitForExistence(timeout: 30))
      XCTAssertEqual(start.label, "Start workout")
      app.applyReviewAppearance()

      let cut = app.buttons["today-session-cut"]
      requirePreview(app, name: "Upper body strength", detail: "10 of 18 sets in about 20 min")
      let choose = app.buttons["choose-next-session"]
      XCTAssertTrue(choose.waitForExistence(timeout: 10))
      XCTAssertEqual(choose.label, "Choose another session")
      XCTAssertTrue(choose.isHittable)
      choose.tap()
      let lower = "Lower body foundation"
      let option = app.buttons[lower].firstMatch
      XCTAssertTrue(option.waitForExistence(timeout: 10))
      option.tap()

      // The lower plan includes lunges on each side and the original timed
      // plank. The retained nine sets take 370 s plus eight 90 s rests.
      requirePreview(app, name: lower, detail: "9 of 18 sets in about 19 min")
      XCTAssertTrue(start.isHittable)
      _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Settle Today")], timeout: 1.2)
      let attachment = XCTAttachment(screenshot: app.screenshot())
      attachment.name = "23-today-lower"
      attachment.lifetime = .keepAlways
      add(attachment)

      // The artwork is decorative for VoiceOver. Use its neighbouring controls
      // as anchors so this also checks the real horizontal gesture on a phone.
      let topLeft = app.coordinate(withNormalizedOffset: .zero)
      let y = (choose.frame.midY + start.frame.minY) * 0.5 - app.frame.minY
      let left = topLeft.withOffset(CGVector(dx: app.frame.width * 0.28, dy: y))
      let right = topLeft.withOffset(CGVector(dx: app.frame.width * 0.72, dy: y))
      left.press(forDuration: 0.07, thenDragTo: right)
      requirePreview(app, name: "Upper body strength", detail: "10 of 18 sets in about 20 min")
      right.press(forDuration: 0.07, thenDragTo: left)
      requirePreview(app, name: lower, detail: "9 of 18 sets in about 19 min")
      app.revealSessionControl(cut)
      cut.tap()
      let summary = app.descendants(matching: .any).matching(identifier: "cut-summary").firstMatch
      XCTAssertTrue(summary.waitForExistence(timeout: 10))
      let value = summary.value as? String ?? ""
      XCTAssertTrue(value.hasPrefix("\(lower), about 19 minutes"), value)
      XCTAssertTrue(value.contains("9 sets kept out of 18"), value)
      XCTAssertTrue(app.buttons["cut-minutes-20"].isSelected)
    #endif
  }

  @MainActor
  private func requirePreview(_ app: XCUIApplication, name: String, detail: String) {
    // Routine names also appear in the list. Only the combined heading
    // identifies the routine the Start button will use.
    let heading = app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS[c] 'Next session' AND label CONTAINS %@", name)
    ).firstMatch
    XCTAssertTrue(heading.waitForExistence(timeout: 10), name)
    let ready = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value CONTAINS %@", detail),
      object: app.buttons["today-session-cut"])
    XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed, detail)
  }
}
