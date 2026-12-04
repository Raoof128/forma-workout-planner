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
    // A request with a known UUID cannot turn into an unnamed end.
    let named = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    XCTAssertFalse(named.isFor(recordingID: nil, startedAt: start.addingTimeInterval(-60)))
    XCTAssertFalse(named.isFor(recordingID: nil, startedAt: start.addingTimeInterval(60)))
  }

  func testAnEndForAKnownStartNeverFallsBackToTheRequestTime() throws {
    let request = WatchEndRequest(
      recordingID: nil, recordingStart: start, save: false,
      requestedAt: start.addingTimeInterval(600))
    let decoded = try XCTUnwrap(WatchEndRequest(userInfo: request.userInfo))
    XCTAssertEqual(decoded, request)
    XCTAssertTrue(decoded.isFor(recordingID: nil, startedAt: start.addingTimeInterval(0.5)))
    XCTAssertFalse(decoded.isFor(recordingID: other, startedAt: start.addingTimeInterval(120)))
    var invalid = request.userInfo
    invalid["recordingStart"] = nil
    XCTAssertNil(WatchEndRequest(userInfo: invalid))
    invalid = request.userInfo
    invalid["recordingID"] = "malformed"
    XCTAssertNil(WatchEndRequest(userInfo: invalid))
  }

  func testAConfirmedDiscardSurvivesRelaunchAndOnlyMatchesItsOwnRecording() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("discard-intent.json")
    let store = WatchDiscardIntentStore(url: url)
    XCTAssertNil(try store.load())

    for fromPhone in [false, true] {
      let consent = WatchDiscardIntent(recordingID: id, startedAt: start, fromPhone: fromPhone)
      try store.save(consent)
      let restoredStore = WatchDiscardIntentStore(url: url)
      let restored = try XCTUnwrap(try restoredStore.load())
      XCTAssertEqual(restored, consent)
      XCTAssertTrue(restored.isFor(recordingID: id, startedAt: start))
      XCTAssertTrue(restored.isFor(recordingID: id, startedAt: nil))
      XCTAssertTrue(restored.isFor(recordingID: nil, startedAt: start.addingTimeInterval(0.5)))
      XCTAssertFalse(restored.isFor(recordingID: other, startedAt: start))
      XCTAssertFalse(restored.isFor(recordingID: nil, startedAt: nil))
      XCTAssertFalse(restored.isFor(recordingID: nil, startedAt: start.addingTimeInterval(60)))
    }
    try store.clear()
    XCTAssertNil(try store.load())
  }

  func testTheWatchsReplyRoundTrips() {
    for reply in [
      WatchEndRequest.Reply.accepted, .notThisRecording, .nothingRecording, .held, .alreadySaving,
    ] {
      XCTAssertEqual(WatchEndRequest.reply(from: WatchEndRequest.replyInfo(reply)), reply)
    }
    XCTAssertNil(WatchEndRequest.reply(from: [:]))
    XCTAssertNil(WatchEndRequest.reply(from: ["formaReply": "somethingNewer"]))
  }

  func testRecoveryChoosesTheMatchingDiscardRegardlessOfRequestOrder() {
    let discard = WatchEndRequest(recordingID: id, recordingStart: start, save: false, requestedAt: start)
    let finish = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    let unrelated = WatchEndRequest(recordingID: other, save: true, requestedAt: start)
    for ordering in [[discard, unrelated, finish], [finish, unrelated, discard]] {
      var candidates = WatchPendingEndRequests()
      for request in ordering { candidates.hold(request) }
      XCTAssertEqual(candidates.take(recordingID: id, startedAt: start), discard)
      XCTAssertNil(candidates.take(recordingID: id, startedAt: start))

      for request in ordering { candidates.hold(request) }
      XCTAssertEqual(candidates.take(recordingID: nil, startedAt: start), discard)
    }
  }

  // MARK: - Ended notice

  func testAnEndedNoticeCarriesTheNumbersOfARecordingThatWasKept() throws {
    let notice = try XCTUnwrap(
      WatchEndedNotice(
        recordingID: id, start: start, discarded: false, elapsed: 3_100, averageHeartRate: 121.4,
        maxHeartRate: 160, activeEnergy: 340))
    XCTAssertEqual(notice.start, start, "The start travels too, to match an end that never had the id")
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

  func testOnlyAnExplicitConfirmationEstablishesTheTerminalDisposition() throws {
    let modern = try XCTUnwrap(WatchEndedNotice(
      recordingID: id, start: start, discarded: true, confirmedDisposition: true))
    var notice = modern.userInfo
    var reply = WatchEndRequest.replyInfo(
      .nothingRecording, endedRecording: id, endedDiscarded: true, confirmedDisposition: true)
    XCTAssertEqual(WatchEndedNotice(userInfo: notice), modern)
    XCTAssertEqual(WatchEndRequest.endedRecording(from: reply)?.confirmedDisposition, true)

    for oldOrFalse in [nil, false] as [Bool?] {
      notice["confirmedDisposition"] = oldOrFalse
      reply["confirmedDisposition"] = oldOrFalse
      let oldNotice = try XCTUnwrap(WatchEndedNotice(userInfo: notice))
      let oldReply = try XCTUnwrap(WatchEndRequest.endedRecording(from: reply))
      XCTAssertTrue(oldNotice.discarded, "Privacy decisions still read the legacy outcome")
      XCTAssertTrue(oldReply.discarded)
      XCTAssertFalse(oldNotice.confirmedDisposition)
      XCTAssertFalse(oldReply.confirmedDisposition)
    }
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

  func testSetMessagesStaySeparatedWhenTheClockAdvancesLessThanAMillisecond() throws {
    var clock = WatchSetClock()
    let unavailable = WatchSetMessage.unavailable(
      sentAt: clock.next(at: start), reason: .iPhoneLocked)
    let cleared = WatchSetMessage.cleared(sentAt: clock.next(at: start.addingTimeInterval(0.0001)))

    guard
      case .unavailable(let earlier, _)? = WatchSetMessage(data: try unavailable.encoded()),
      case .cleared(let later)? = WatchSetMessage(data: try cleared.encoded())
    else {
      return XCTFail("Both set messages must decode")
    }
    XCTAssertGreaterThanOrEqual(later.timeIntervalSince(earlier), 0.0005)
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

  // MARK: - Round 2

  /// A request for a recording that is already over can be settled by the
  /// iPhone from what the Watch says it ended last, instead of staying owed.
  func testAReplyCanSayWhichRecordingTheWatchEndedLast() throws {
    let info = WatchEndRequest.replyInfo(
      .nothingRecording, endedRecording: id, endedDiscarded: true)
    XCTAssertEqual(WatchEndRequest.reply(from: info), .nothingRecording)
    let ended = try XCTUnwrap(WatchEndRequest.endedRecording(from: info))
    XCTAssertEqual(ended.id, id)
    XCTAssertTrue(ended.discarded)
    XCTAssertTrue(PropertyListSerialization.propertyList(info, isValidFor: .binary))
    // Without both halves it says nothing.
    XCTAssertNil(WatchEndRequest.endedRecording(from: WatchEndRequest.replyInfo(.held)))
    XCTAssertNil(
      WatchEndRequest.endedRecording(from: WatchEndRequest.replyInfo(.held, endedRecording: id)))
  }

  func testStoppedRecoveryNeedsANamedRequestAndUsesTheRecordedIdentity() {
    var held = WatchPendingEndRequests()
    for save in [true, false] {
      held.hold(WatchEndRequest(recordingID: nil, save: save, requestedAt: start))
    }
    held.hold(
      WatchEndRequest(recordingID: other, recordingStart: start, save: false, requestedAt: start))
    XCTAssertNil(held.take(recordingID: id, startedAt: start, requiresPositiveIdentity: true))

    let finish = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    held.hold(finish)
    XCTAssertEqual(
      held.take(recordingID: id, startedAt: nil, requiresPositiveIdentity: true), finish)

    let startOnly = WatchEndRequest(
      recordingID: nil, recordingStart: start, save: true, requestedAt: start)
    held.hold(startOnly)
    XCTAssertNil(held.take(recordingID: id, startedAt: nil, requiresPositiveIdentity: true))
  }

  func testStoppedRecoverySelectsMatchedDiscardEvenWithAConflictingUUIDAndStart() {
    let discard = WatchEndRequest(
      recordingID: nil, recordingStart: start, save: false, requestedAt: start)
    let conflicting = WatchEndRequest(
      recordingID: other, recordingStart: start, save: true, requestedAt: start)
    let finish = WatchEndRequest(recordingID: id, save: true, requestedAt: start)
    for ordering in [[conflicting, discard, finish], [finish, discard, conflicting]] {
      var held = WatchPendingEndRequests()
      for request in ordering { held.hold(request) }
      XCTAssertEqual(
        held.take(recordingID: id, startedAt: start, requiresPositiveIdentity: true), discard)
    }
  }

  func testNearbyHeldStartsStayDistinctUntilTheyCanBeMatched() {
    var held = WatchPendingEndRequests()
    let finish = WatchEndRequest(
      recordingID: nil, recordingStart: start, save: true, requestedAt: start)
    let discard = WatchEndRequest(
      recordingID: nil, recordingStart: start.addingTimeInterval(0.75), save: false,
      requestedAt: start)
    held.hold(finish)
    held.hold(discard)
    XCTAssertEqual(
      held.take(
        recordingID: nil, startedAt: start.addingTimeInterval(1.5), requiresPositiveIdentity: true),
      discard)
  }

  /// The ended note's start lets an owed end that never learned its
  /// recording's identifier settle against the recording running when asked.
  func testAnOwedEndWithoutAnIdentifierSettlesAgainstTheNotesStart() throws {
    let owed = PendingWatchEnd(
      recording: .unknown, save: true, requestedAt: start.addingTimeInterval(120))
    let withStart = try XCTUnwrap(WatchEndedNotice(recordingID: id, start: start, discarded: false))
    let key = WatchRecordingKey(id: withStart.recordingID, start: withStart.start)
    XCTAssertEqual(owed.onEnded(key), .over)
    let idOnly = WatchRecordingKey(id: id)
    XCTAssertEqual(owed.onEnded(idOnly), .wait, "Why the note now carries its start")
    // A later recording ending means the owed one ended before it, but never
    // as that recording's own end (it was asked about before that one started).
    let later = WatchRecordingKey(id: other, start: start.addingTimeInterval(600))
    XCTAssertEqual(owed.onEnded(later), .over)
    XCTAssertEqual(owed.isOwed(by: later), false)
  }

  func testTheEndedRecordingIsKeptInTheMarkerWithoutAnyMeasurement() throws {
    var record = WatchRecordingRecord(
      session: "watched", recording: WatchRecordingKey(id: id, start: start),
      endedRecording: WatchRecordingKey(id: id, start: start), endedDiscarded: false)
    let stored = try XCTUnwrap(record.stored())
    let read = try XCTUnwrap(WatchRecordingRecord(stored: stored))
    XCTAssertEqual(read.endedRecording, WatchRecordingKey(id: id))
    XCTAssertEqual(read.endedDiscarded, false)
    XCTAssertFalse(stored.contains("elapsed"))
    XCTAssertFalse(stored.contains("heartRate"))

    // Earlier builds' markers have none of it and still read.
    record.endedRecording = nil
    record.endedDiscarded = nil
    let old = try XCTUnwrap(WatchRecordingRecord(stored: try XCTUnwrap(record.stored())))
    XCTAssertNil(old.endedRecording)
    XCTAssertEqual(old.session, "watched")
    // A damaged field never loses the rest.
    let damaged = #"{"session":"watched","endedRecording":"nonsense","endedDiscarded":true}"#
    let lenient = try XCTUnwrap(WatchRecordingRecord(stored: damaged))
    XCTAssertEqual(lenient.session, "watched")
    XCTAssertNil(lenient.endedRecording)
  }

  func testTheHandledMarkRoundTripsAndEarlierMarkersReadAsNotHandled() throws {
    let record = WatchRecordingRecord(
      session: "watched", endedRecording: WatchRecordingKey(id: id), endedDiscarded: false,
      endedHandled: true)
    let read = try XCTUnwrap(WatchRecordingRecord(stored: try XCTUnwrap(record.stored())))
    XCTAssertEqual(read.endedHandled, true)
    let earlier = #"{"session":"watched","endedRecording":{"id":"\#(id.uuidString)"}}"#
    XCTAssertNil(try XCTUnwrap(WatchRecordingRecord(stored: earlier)).endedHandled)
  }
}
