import Foundation
import XCTest

@testable import FORMACore

/// O9-05 to O9-08: typed or pasted measurements that used to save as something else.
final class MeasurementInputHardeningTests: XCTestCase {
  private let australia = Locale(identifier: "en_AU")
  private let germany = Locale(identifier: "de_DE")

  func testGroupingShapedInputIsRejectedRatherThanReadAsADecimal() {
    // In en_AU a pasted "1,500" m is fifteen hundred metres, never 1.5.
    XCTAssertNil(MeasurementNumberInput.parse("1,500", locale: australia))
    XCTAssertNil(MeasurementNumberInput.parse("12,345", locale: australia))
    XCTAssertNil(MeasurementNumberInput.parse("-1,500", locale: australia))
    // German groups with a point.
    XCTAssertNil(MeasurementNumberInput.parse("1.500", locale: germany))
    // The locale's own separator, fewer or more decimals, or a zero whole part stay decimals.
    XCTAssertEqual(MeasurementNumberInput.parse("1.500", locale: australia), 1.5)
    XCTAssertEqual(MeasurementNumberInput.parse("1,500", locale: germany), 1.5)
    XCTAssertEqual(MeasurementNumberInput.parse("1,5", locale: australia), 1.5)
    XCTAssertEqual(MeasurementNumberInput.parse("1,25", locale: australia), 1.25)
    XCTAssertEqual(MeasurementNumberInput.parse("1,2500", locale: australia), 1.25)
    XCTAssertEqual(MeasurementNumberInput.parse("0,500", locale: australia), 0.5)
    XCTAssertEqual(MeasurementNumberInput.parse(",500", locale: australia), 0.5)
  }

  func testExponentsAndAPlusSignAreRejected() {
    for input in ["1e3", "1E3", "1.25e-7", "2e0", "+2.5", "+0"] {
      XCTAssertNil(MeasurementNumberInput.parse(input, locale: australia), input)
    }
    XCTAssertNil(MeasurementNumberInput.parse("١٫٢٥e-٧", locale: Locale(identifier: "ar_EG")))
  }

  func testMinusZeroIsStoredAndShownAsZero() throws {
    let zero = try XCTUnwrap(MeasurementNumberInput.parse("-0", locale: australia))
    XCTAssertEqual(zero.sign, .plus)
    XCTAssertEqual(MeasurementNumberInput.parse("-0,0", locale: australia)?.sign, .plus)
    XCTAssertEqual(MeasurementNumberInput.display(-0.0, locale: australia), "0")
    var draft = MeasurementDraft(LoggedSet(weight: 20, reps: 8), locale: australia)
    draft.weight = "-0"
    XCTAssertEqual(try draft.value(from: LoggedSet(weight: 20, reps: 8)).weight.sign, .plus)
    // A negative number still parses, so its field can be named as out of range.
    XCTAssertEqual(MeasurementNumberInput.parse("-2.5", locale: australia), -2.5)
  }

  func testDisplayNeverWritesAnExponentTheInputWouldRefuse() {
    XCTAssertEqual(MeasurementNumberInput.display(1e-20, locale: australia), "0.00000000000000000001")
    XCTAssertEqual(MeasurementNumberInput.display(1e20, locale: australia), "100000000000000000000")
    XCTAssertEqual(MeasurementNumberInput.display(1.25e-7, locale: germany), "0,000000125")
    XCTAssertEqual(MeasurementNumberInput.display(-1.5e-5, locale: australia), "-0.000015")
    for value in [1e-20, 1e20, 1.25e-7, 123_456.789, 0.1] {
      let text = MeasurementNumberInput.display(value, locale: australia)
      XCTAssertEqual(MeasurementNumberInput.parse(text, locale: australia), value, text)
    }
  }

  func testOutOfRangeValuesNameTheirField() {
    let set = LoggedSet(weight: 60, reps: 8, durationSeconds: 30, distanceMeters: 100)
    var draft = MeasurementDraft(set, locale: australia)
    XCTAssertNil(draft.invalidField(for: set))
    draft.weight = "1500"
    XCTAssertEqual(draft.invalidField(for: set), "weight")
    XCTAssertThrowsError(try draft.value(from: set)) { error in
      XCTAssertEqual(error.localizedDescription, "Weight must be from 0 to 1,000 kg.")
    }
    draft.weight = "-5"
    XCTAssertEqual(draft.invalidField(for: set), "weight")
    draft.weight = "60"
    draft.seconds = "90000"
    XCTAssertEqual(draft.invalidField(for: set), "seconds")
    XCTAssertThrowsError(try draft.value(from: set))
    draft.seconds = "30"
    draft.distance = "2000000"
    XCTAssertEqual(draft.invalidField(for: set), "distance")
    XCTAssertThrowsError(try draft.value(from: set))
    draft.distance = "-1"
    XCTAssertEqual(draft.invalidField(for: set), "distance")
    draft.distance = "1000000"
    XCTAssertNil(draft.invalidField(for: set))
    XCTAssertEqual(try draft.value(from: set).distanceMeters, 1_000_000)
  }

  func testEachSideIsCappedAtFiftyLikeTheWebsite() {
    let set = LoggedSet(weight: 12, reps: 16, sides: SetSides(left: 8, right: 8))
    var draft = MeasurementDraft(set, locale: australia)
    draft.left = "60"
    draft.right = "30"
    XCTAssertThrowsError(try draft.value(from: set))
    XCTAssertEqual(draft.invalidField(for: set), "left")
    draft.left = "50"
    draft.right = "51"
    XCTAssertEqual(draft.invalidField(for: set), "right")
    draft.right = "50"
    XCTAssertNil(draft.invalidField(for: set))
    XCTAssertEqual(try draft.value(from: set).reps, 100)
  }

  func testASavedSideAboveFiftyStaysEditableWhileUnchanged() throws {
    // The shared schema accepts it, so an older or imported set must still save its weight.
    let set = LoggedSet(weight: 12, reps: 100, sides: SetSides(left: 60, right: 40))
    var draft = MeasurementDraft(set, locale: australia)
    draft.weight = "15"
    XCTAssertNil(draft.invalidField(for: set))
    XCTAssertEqual(try draft.value(from: set).weight, 15)
    draft.left = "59"
    XCTAssertEqual(draft.invalidField(for: set), "left")
    XCTAssertThrowsError(try draft.value(from: set))
  }

  func testTheNamedFieldAgreesWithTheFirstFailureInReadingOrder() {
    let set = LoggedSet(weight: 20, reps: 16, sides: SetSides(left: 8, right: 8))
    var draft = MeasurementDraft(set, locale: australia)
    draft.right = "x"
    XCTAssertEqual(draft.invalidField(for: set), "right")
    draft.right = "8"
    draft.left = "0"
    XCTAssertEqual(draft.invalidField(for: set), "left")
    draft.left = "8"
    draft.weight = "1,000"
    XCTAssertEqual(draft.invalidField(for: set), "weight")
    // A caller may name the locale explicitly, as the workout screen does.
    XCTAssertEqual(draft.invalidField(for: set, locale: australia), "weight")
  }
}
