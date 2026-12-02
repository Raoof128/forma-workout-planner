import Foundation
import XCTest

@testable import FORMACore

/// The second channel between the iPhone and the Watch: the iPhone's end
/// request, the Watch's note that a recording ended, and the rules that keep
/// the Watch's sets page in step with the iPhone.
final class WatchEndMessagesTests: XCTestCase {
  private let id = UUID()
  private let other = UUID()
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  // MARK: - End request

  func testAnEndRequestReadsBackFromThePropertyList() throws {
    let request = WatchEndRequest(recordingID: id, save: false, requestedAt: start)
    let info = request.userInfo
    XCTAssertTrue(PropertyListSerialization.propertyList(info, isValidFor: .binary))
    XCTAssertEqual(WatchEndRequest(userInfo: info), request)

    let unnamed = WatchEndRequest(recordingID: nil, save: true, requestedAt: start)
    XCTAssertNil(unnamed.userInfo["recordingID"])
    XCTAssertEqual(WatchEndRequest(userInfo: unnamed.userInfo), unnamed)
  }

  func testAnEndRequestNeverReadsAnythingElseOrGuessesTheSaveChoice() {
    var info = WatchEndRequest(recordingID: id, save: true, requestedAt: start).userInfo
    info["save"] = nil
    XCTAssertNil(WatchEndRequest(userInfo: info), "No save choice is never read as one")
    XCTAssertNil(WatchEndRequest(userInfo: [:]))
    XCTAssertNil(WatchEndRequest(userInfo: ["pendingRoutineName": "Legs"]))
    XCTAssertNil(WatchEndRequest(userInfo: WatchDiscardNotice(recordingID: id, start: nil)!.userInfo))
    XCTAssertNil(
      WatchEndRequest(userInfo: [
        "formaNotice": "endRecording", "save": true, "requestedAt": Double.nan,
      ]))
  }

  /// A request that waited in the queue must never end a later workout.
  func testAnEndRequestIsForItsOwnRecordingAndNoOtherByIdentifier() {
    let request = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    XCTAssertTrue(request.isFor(recordingID: id, startedAt: start.addingTimeInterval(-600)))
    // The identifier decides, whatever the times say.
    XCTAssertFalse(request.isFor(recordingID: other, startedAt: start.addingTimeInterval(-600)))
    XCTAssertFalse(request.isFor(recordingID: other, startedAt: start.addingTimeInterval(10)))
  }

  func testWithoutAnIdentifierOnlyARecordingRunningWhenAskedIsEnded() {
    let unnamed = WatchEndRequest(recordingID: nil, save: false, requestedAt: start)
    XCTAssertTrue(unnamed.isFor(recordingID: other, startedAt: start.addingTimeInterval(-60)))
    XCTAssertTrue(
      unnamed.isFor(recordingID: nil, startedAt: start.addingTimeInterval(3)),
      "A few seconds of clock difference between the devices is allowed")
    XCTAssertFalse(
      unnamed.isFor(recordingID: other, startedAt: start.addingTimeInterval(60)),
      "A recording that started after the request can't be the one it was for")
    // A restored recording without its identifier is matched by time too.
    let named = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    XCTAssertTrue(named.isFor(recordingID: nil, startedAt: start.addingTimeInterval(-60)))
    XCTAssertFalse(named.isFor(recordingID: nil, startedAt: start.addingTimeInterval(60)))
  }

  func testTheWatchsReplyRoundTrips() {
    for reply in [
      WatchEndRequest.Reply.accepted, .notThisRecording, .nothingRecording, .held,
    ] {
      XCTAssertEqual(WatchEndRequest.reply(from: WatchEndRequest.replyInfo(reply)), reply)
    }
    XCTAssertNil(WatchEndRequest.reply(from: [:]))
    XCTAssertNil(WatchEndRequest.reply(from: ["formaReply": "somethingNewer"]))
  }

  // MARK: - Ended notice

  func testAnEndedNoticeCarriesTheNumbersOfARecordingThatWasKept() throws {
    let notice = try XCTUnwrap(
      WatchEndedNotice(
        recordingID: id, start: start, discarded: false, elapsed: 3_100, averageHeartRate: 121.4,
        maxHeartRate: 160, activeEnergy: 340))
    XCTAssertNil(notice.start, "An identifier is enough; no time is sent with it")
    let info = notice.userInfo
    XCTAssertTrue(PropertyListSerialization.propertyList(info, isValidFor: .binary))
    XCTAssertEqual(WatchEndedNotice(userInfo: info), notice)
    XCTAssertEqual(info["discarded"] as? Bool, false)
  }

  func testADiscardedRecordingsNoticeCarriesNoNumbers() throws {
    let notice = try XCTUnwrap(
      WatchEndedNotice(
        recordingID: id, start: nil, discarded: true, elapsed: 3_100, averageHeartRate: 121,
        maxHeartRate: 160, activeEnergy: 340))
    XCTAssertEqual(Set(notice.userInfo.keys), ["formaNotice", "discarded", "recordingID"])
    XCTAssertNil(notice.elapsed)
    XCTAssertNil(notice.activeEnergy)
  }

  func testAnEndedNoticeIsNeverGuessed() throws {
    // Without the discard flag it could finish a workout for a discarded recording.
    var info = try XCTUnwrap(WatchEndedNotice(recordingID: id, start: nil, discarded: false)).userInfo
    info["discarded"] = nil
    XCTAssertNil(WatchEndedNotice(userInfo: info))
    XCTAssertNil(WatchEndedNotice(recordingID: nil, start: nil, discarded: false))
    XCTAssertNil(WatchEndedNotice(userInfo: ["formaNotice": "recordingEnded", "discarded": false]))
    XCTAssertNil(WatchEndedNotice(userInfo: [:]))

    let unnamed = try XCTUnwrap(WatchEndedNotice(recordingID: nil, start: start, discarded: false))
    XCTAssertEqual(WatchEndedNotice(userInfo: unnamed.userInfo), unnamed)

    let odd = try XCTUnwrap(
      WatchEndedNotice(
        recordingID: id, start: nil, discarded: false, elapsed: .infinity,
        averageHeartRate: .nan, maxHeartRate: 150))
    XCTAssertNil(odd.elapsed)
    XCTAssertNil(odd.averageHeartRate)
    XCTAssertEqual(odd.maxHeartRate, 150)
  }

  func testTheThreeNoticesNeverReadAsEachOther() throws {
    let request = WatchEndRequest(recordingID: id, save: true, requestedAt: start).userInfo
    let ended = try XCTUnwrap(WatchEndedNotice(recordingID: id, start: nil, discarded: true)).userInfo
    let discard = try XCTUnwrap(WatchDiscardNotice(recordingID: id, start: nil)).userInfo
    XCTAssertNil(WatchEndedNotice(userInfo: request))
    XCTAssertNil(WatchEndedNotice(userInfo: discard))
    XCTAssertNil(WatchDiscardNotice(userInfo: ended))
    XCTAssertNil(WatchDiscardNotice(userInfo: request))
    XCTAssertNil(WatchEndRequest(userInfo: ended))
  }

  // MARK: - Ordering, clock, freshness

  func testAnOlderSetMessageDeliveredLateIsDropped() {
    var ordering = WatchSetOrdering()
    XCTAssertTrue(ordering.accept(start))
    XCTAssertTrue(ordering.accept(start.addingTimeInterval(5)))
    XCTAssertFalse(ordering.accept(start.addingTimeInterval(2)), "A retry behind a newer send")
    XCTAssertEqual(ordering.newest, start.addingTimeInterval(5))
    XCTAssertTrue(ordering.accept(start.addingTimeInterval(5)), "The same moment is a repeat")
    ordering.reset()
    XCTAssertTrue(ordering.accept(start), "A new recording starts afresh")
  }

  func testEverySetMessageIsLaterThanTheLastEvenWhenTheClockStandsStillOrGoesBack() {
    var clock = WatchSetClock()
    let first = clock.next(at: start)
    let same = clock.next(at: start)
    let back = clock.next(at: start.addingTimeInterval(-3))
    let later = clock.next(at: start.addingTimeInterval(10))
    XCTAssertLessThan(first, same)
    XCTAssertLessThan(same, back)
    XCTAssertEqual(later, start.addingTimeInterval(10))

    var ordering = WatchSetOrdering()
    for moment in [first, same, back, later] { XCTAssertTrue(ordering.accept(moment)) }
    XCTAssertFalse(ordering.accept(same), "None of them can tie or pass a later one")
  }

  func testTheSetsPageIsStaleOnlyOnceAnAskWentUnansweredForAWhile() {
    var freshness = WatchSetFreshness()
    XCTAssertFalse(freshness.isStale(at: start), "Never asked is not stale")
    freshness.asked(at: start)
    XCTAssertFalse(freshness.isStale(at: start.addingTimeInterval(74)))
    XCTAssertTrue(freshness.isStale(at: start.addingTimeInterval(75)))
    // Asking again doesn't restart the wait: the first unanswered ask counts.
    freshness.asked(at: start.addingTimeInterval(60))
    XCTAssertTrue(freshness.isStale(at: start.addingTimeInterval(80)))
    // Any word from the iPhone ends it.
    freshness.heard(at: start.addingTimeInterval(81))
    XCTAssertFalse(freshness.isStale(at: start.addingTimeInterval(500)))
    freshness.asked(at: start.addingTimeInterval(100))
    freshness.reset()
    XCTAssertFalse(freshness.isStale(at: start.addingTimeInterval(500)))
  }
}
