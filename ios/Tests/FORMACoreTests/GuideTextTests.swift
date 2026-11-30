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

/// Review R-02: some imported guides are one line that starts with a heading and carries its
/// numbered steps and bullets inline. The heading is only the heading words.
final class FlattenedGuideTextTests: XCTestCase {
  private let flattened =
    "### **Execution** 1. **Hold Position:** * Lower the dumbbells **a few inches above your chest** — about the **midpoint** of a normal incline press. * This is where your upper chest is under maximum tension. 2. **Static Hold:** * Hold the position for **20–45 seconds** while keeping the chest tight."

  private func strongCharacters(_ text: AttributedString) -> Int {
    text.runs.filter { $0.inlinePresentationIntent?.contains(.stronglyEmphasized) == true }
      .reduce(0) { $0 + text[$1.range].characters.count }
  }

  func testAOneLineHeadingGuideSplitsIntoAHeadingStepsAndBullets() {
    let text = GuideText.attributed(flattened)
    let plain = String(text.characters)
    XCTAssertFalse(plain.contains("*"), plain)
    XCTAssertFalse(plain.contains("#"), plain)
    XCTAssertTrue(plain.hasPrefix("Execution\n1. Hold Position:\n  • Lower the dumbbells"), plain)
    XCTAssertTrue(plain.contains("\n2. Static Hold:\n  • Hold the position"), plain)
    // Bold stays on the heading and the guide's own emphasis, not the whole guide.
    XCTAssertLessThan(strongCharacters(text), plain.count / 2)
  }

  func testAnOrdinaryHeadingWithANumberIsNotSplit() {
    XCTAssertEqual(String(GuideText.attributed("## Step 1. Set up").characters), "Step 1. Set up")
  }

  func testNoBundledGuideRendersAsAWallOfBoldOrStraySymbols() throws {
    let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let catalog = try JSONDecoder().decode(
      [Exercise].self,
      from: Data(contentsOf: project.appendingPathComponent("FORMA/Resources/catalog.json")))
    var checked = 0
    for exercise in catalog where exercise.selectable && exercise.guide.hasPrefix("#") {
      checked += 1
      let text = GuideText.attributed(exercise.guide)
      let plain = String(text.characters)
      XCTAssertFalse(plain.contains(" * "), exercise.id)
      XCTAssertFalse(plain.contains("**"), exercise.id)
      XCTAssertLessThan(strongCharacters(text), plain.count / 2, exercise.id)
    }
    XCTAssertGreaterThanOrEqual(checked, 4)
  }
}
