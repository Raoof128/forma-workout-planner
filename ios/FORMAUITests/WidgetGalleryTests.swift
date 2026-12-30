import XCTest

/// System-hosted gallery evidence, distinct from the shared-view render matrix.
final class WidgetGalleryTests: XCTestCase {
  /// A hosted unit test uses a temporary directory. Exercise the containing
  /// app's write to its own App Group without editing the Home Screen.
  @MainActor
  func testFreshGuestHasNoWidgetWriteWarning() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["--ui-testing", "--reset-workspace"]
    app.launch()
    app.prepareReviewViewport()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 20))
    app.trainingTab("You").tap()
    let sharing = app.switches["widget-sharing"]
    app.revealTrainingControl(sharing)
    XCTAssertTrue(sharing.waitForExistence(timeout: 10))
    XCTAssertTrue(sharing.isHittable)
    XCTAssertEqual(sharing.value as? String, "0")
    let warning = app.staticTexts["widget-status"]
    XCTAssertFalse(warning.waitForExistence(timeout: 2))
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = "31-widget-privacy"
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  @MainActor
  func testSystemWidgetGallery() throws {
    #if !targetEnvironment(simulator)
      // This fixture edits Home Screen placement and captures its contents.
      // Keep those operations off a person's physical phone.
      try XCTSkipIf(true, "The Home Screen gallery fixture requires an isolated Simulator.")
    #endif
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = [
      "--ui-testing", "--reset-workspace", "-UIPreferredContentSizeCategoryName",
      "UICTContentSizeCategoryL",
    ]
    app.launch()
    app.prepareReviewViewport()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 20))
    app.trainingTab("You").tap()
    let sharing = app.switches["widget-sharing"]
    app.revealTrainingControl(sharing)
    XCTAssertTrue(sharing.waitForExistence(timeout: 10))
    if sharing.value as? String == "0" {
      // The native switch thumb is at the trailing edge of the semantic row.
      sharing.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
    }
    let enabled = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value == %@", "1"), object: sharing)
    XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 5), .completed)
    XCUIDevice.shared.press(.home)
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let icon = springboard.icons["FORMA"].firstMatch
    XCTAssertTrue(icon.waitForExistence(timeout: 10))
    // WidgetKit requires a containing-app launch before gallery discovery.
    // A fresh simulator can purge descriptors after the test-host install;
    // activate the running app through Home so SpringBoard records that launch.
    icon.tap()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
    XCTAssertEqual(
      sharing.value as? String, "1", "Home activation must retain the opted-in test space")
    XCUIDevice.shared.press(.home)
    icon.press(forDuration: 1.5)
    let edit = springboard.buttons["Edit Home Screen"]
    XCTAssertTrue(edit.waitForExistence(timeout: 10))
    edit.tap()
    let attachment = XCTAttachment(screenshot: springboard.screenshot())
    attachment.name = "widget-system-home-edit"
    attachment.lifetime = .keepAlways
    add(attachment)
    springboard.buttons["Edit"].tap()
    let addWidget = springboard.buttons.matching(
      NSPredicate(format: "label IN %@", ["Add Widget", "Add Widgets"])
    ).firstMatch
    XCTAssertTrue(addWidget.waitForExistence(timeout: 10))
    addWidget.tap()
    let search = springboard.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("FORMA")
    // Select the system's provider row. Its text child is exposed by the
    // remote gallery AX host even when that child has no tappable hit point.
    let provider = springboard.cells.matching(NSPredicate(format: "label == %@", "FORMA"))
      .firstMatch
    XCTAssertTrue(provider.waitForExistence(timeout: 10))
    provider.tap()
    XCTAssertTrue(springboard.staticTexts["Training at a glance"].waitForExistence(timeout: 10))
    capture(springboard, "widget-system-small-gallery")
    springboard.swipeLeft()
    capture(springboard, "widget-system-medium-gallery")
    let install = springboard.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS[c] %@", "Add Widget")
    ).firstMatch
    if install.waitForExistence(timeout: 3) {
      install.tap()
    } else {
      // iOS27's remote gallery AX host sometimes omits this visible system control.
      // On modern portrait iPhones, the observed48pt control sits84pt above the bottom.
      // Keep a strict viewport guard; older layouts must expose the semantic control.
      XCTAssertGreaterThanOrEqual(springboard.frame.height, 800)
      XCTAssertGreaterThan(springboard.frame.height, springboard.frame.width)
      XCTAssertTrue(springboard.staticTexts["Training at a glance"].exists)
      springboard.coordinate(
        withNormalizedOffset: CGVector(
          dx: 0.5, dy: (springboard.frame.height - 84) / springboard.frame.height)
      ).tap()
    }
    let done = springboard.buttons["Done"].firstMatch
    if done.waitForExistence(timeout: 5) {
      done.tap()
    } else {
      // Home-button phones finish editing with Home instead of an onscreen Done.
      XCUIDevice.shared.press(.home)
    }
    let routine = springboard.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS %@", "Upper body strength")
    ).firstMatch
    XCTAssertTrue(routine.waitForExistence(timeout: 15))
    capture(springboard, "widget-system-home-installed")
    routine.tap()
    XCTAssertTrue(app.buttons["start-routine-workout"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.navigationBars["Upper body strength"].exists)
    XCTAssertFalse(
      app.buttons["complete-set-0-0"].exists, "Opening a widget must not start a workout")
  }

  @MainActor
  private func capture(_ app: XCUIApplication, _ name: String) {
    _ = XCTWaiter.wait(
      for: [XCTestExpectation(description: "gallery animation settles")], timeout: 1.2)
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
