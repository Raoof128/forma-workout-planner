import XCTest

@testable import FORMA

@MainActor
final class YouTrainingDaysTests: XCTestCase {
  private let short = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

  func testScheduleUsesMondayFirstForBothVisibleAndSpokenNames() {
    let long = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    let days = [6, 0, 2]
    XCTAssertEqual(YouView.daySummary(days, symbols: short), "Mon, Wed, Sun")
    XCTAssertEqual(YouView.daySummary(days, symbols: long), "Monday, Wednesday, Sunday")
  }

  func testEmptyAndFullSchedulesHaveShortLabels() {
    XCTAssertEqual(YouView.daySummary([], symbols: short), "None selected")
    XCTAssertEqual(YouView.daySummary(Array(0...6), symbols: short), "Every day")
  }
}
