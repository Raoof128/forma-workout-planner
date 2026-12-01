import Foundation
import XCTest

@testable import FORMACore

/// Review R5-01: the Watch's discard notice carries only which recording, and
/// reads back from the property list WatchConnectivity delivers.
final class WatchDiscardNoticeTests: XCTestCase {
  private let id = UUID()
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  func testANoticeNamesItsRecordingAndNothingElse() throws {
    let notice = try XCTUnwrap(WatchDiscardNotice(recordingID: id, start: start))
    XCTAssertNil(notice.start, "An identifier is enough; no time is sent with it")
    let info = notice.userInfo
    XCTAssertEqual(Set(info.keys), ["formaNotice", "recordingID"])
    XCTAssertEqual(WatchDiscardNotice(userInfo: info), notice)
    XCTAssertTrue(PropertyListSerialization.propertyList(info, isValidFor: .binary))

    let unnamed = try XCTUnwrap(WatchDiscardNotice(recordingID: nil, start: start))
    XCTAssertEqual(Set(unnamed.userInfo.keys), ["formaNotice", "recordingStart"])
    XCTAssertEqual(WatchDiscardNotice(userInfo: unnamed.userInfo), unnamed)
    XCTAssertNil(WatchDiscardNotice(recordingID: nil, start: nil))
  }

  /// Anything else in user info, or a notice naming no recording, is ignored.
  func testOtherUserInfoIsIgnored() {
    XCTAssertNil(WatchDiscardNotice(userInfo: [:]))
    XCTAssertNil(WatchDiscardNotice(userInfo: ["pendingRoutineName": "Legs"]))
    XCTAssertNil(WatchDiscardNotice(userInfo: ["formaNotice": "somethingNewer", "recordingID": id.uuidString]))
    XCTAssertNil(WatchDiscardNotice(userInfo: ["formaNotice": "recordingDiscarded"]))
    XCTAssertNil(
      WatchDiscardNotice(userInfo: ["formaNotice": "recordingDiscarded", "recordingID": "not-a-uuid"]))
    // A later Watch may add fields; they are ignored, not refused.
    XCTAssertEqual(
      WatchDiscardNotice(
        userInfo: ["formaNotice": "recordingDiscarded", "recordingID": id.uuidString, "version": 2]),
      WatchDiscardNotice(recordingID: id, start: nil))
  }
}
