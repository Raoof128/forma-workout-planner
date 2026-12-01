import XCTest

@testable import FORMACore

/// App Review 5.1.2(i): every coach token shares training with a third party,
/// so the iPhone confirms both scopes, and what is confirmed is frozen at
/// Create so the dialog and any password step-up act on that exact request.
final class CoachTokenRequestTests: XCTestCase {
  func testFreezesTheTrimmedNameAndTheChosenScope() {
    XCTAssertEqual(
      CoachTokenRequest.freeze(label: "  Claude coach ", full: false),
      CoachTokenRequest(label: "Claude coach", full: false))
    XCTAssertEqual(
      CoachTokenRequest.freeze(label: "Planner", full: true),
      CoachTokenRequest(label: "Planner", full: true))
  }

  func testABlankNameFreezesNothing() {
    for label in ["", "   ", "\t"] {
      XCTAssertNil(CoachTokenRequest.freeze(label: label, full: false), label)
    }
  }

  func testTheNameIsBoundedLikeTheForm() {
    let frozen = CoachTokenRequest.freeze(
      label: String(repeating: "a", count: 80), full: false)
    XCTAssertEqual(frozen?.label.count, CoachTokenRequest.longestLabel)
  }

  /// The server counts code points, not characters: a name of 30 family
  /// emoji (7 scalars each) is 30 characters but 210 code points, which the
  /// server would refuse. The bound keeps whole characters within 60 scalars.
  func testTheNameIsBoundedInTheServersUnits() {
    let family = "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466}"
    XCTAssertEqual(family.unicodeScalars.count, 7)
    let frozen = CoachTokenRequest.freeze(
      label: String(repeating: family, count: 30), full: false)
    XCTAssertEqual(frozen?.label, String(repeating: family, count: 8))
    XCTAssertLessThanOrEqual(
      frozen?.label.unicodeScalars.count ?? .max, CoachTokenRequest.longestLabel)
    // A name that fits stays whole.
    let fits = "Coach " + family
    XCTAssertEqual(CoachTokenRequest.freeze(label: fits, full: true)?.label, fits)
  }

  func testAFrozenRequestDoesNotFollowLaterEdits() {
    var label = "Read coach"
    var full = false
    let frozen = CoachTokenRequest.freeze(label: label, full: full)
    label = "Something else"
    full = true
    XCTAssertEqual(frozen, CoachTokenRequest(label: "Read coach", full: false))
    XCTAssertNotEqual(frozen, CoachTokenRequest.freeze(label: label, full: full))
  }
}
