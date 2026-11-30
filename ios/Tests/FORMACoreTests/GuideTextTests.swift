import Foundation
import XCTest

@testable import FORMACore

/// OPUS-17 F10: 36 bundled guides carry Markdown. They read as text, not symbols.
final class GuideTextTests: XCTestCase {
  private func plain(_ guide: String) -> String {
    String(GuideText.attributed(guide).characters)
  }

  func testHeadingsAndBoldReadWithoutTheirSymbols() {
    let guide =
      "# Single-Leg Balance\n\nStand tall.\n\n## Benefits\n* **Improves Balance:** Standing on one leg.\n- Keep a neutral back."
    let text = plain(guide)
    XCTAssertFalse(text.contains("#"), text)
    XCTAssertFalse(text.contains("**"), text)
    XCTAssertTrue(text.hasPrefix("Single-Leg Balance\n\nStand tall."), text)
    XCTAssertTrue(text.contains("• Improves Balance: Standing on one leg."), text)
    XCTAssertTrue(text.contains("• Keep a neutral back."), text)
  }

  func testBoldAndHeadingsAreStrongText() throws {
    let attributed = GuideText.attributed("## Setup\nGrip the bar **firmly**.")
    let strong = attributed.runs.filter {
      $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true
    }.map { String(attributed[$0.range].characters) }
    XCTAssertEqual(strong, ["Setup", "firmly"])
  }

  func testPlainGuidesAreUnchanged() {
    let guide = "Hold the bar.\nLower it slowly, then press. Keep 2*3 reps? 5 - 3 = 2."
    XCTAssertEqual(plain(guide), guide)
  }

  func testLinksAndImagesNeverBecomeTappable() {
    let attributed = GuideText.attributed("See [this](https://example.com) and ![x](https://example.com/a.png).")
    XCTAssertTrue(attributed.runs.allSatisfy { $0.link == nil })
  }
}
