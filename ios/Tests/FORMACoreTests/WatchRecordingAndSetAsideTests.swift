import Foundation
import XCTest

@testable import FORMACore

/// Review rounds 2 and 3 (RN-01..RN-04, RN2-01, RN2-02, RN2-07, RN2-11): Watch
/// requests and readings are tied to the recording they belong to, as the
/// Watch names it, and a set-aside store is removable.
final class WatchRecordingIdentityTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)
  private let one = UUID()
  private let two = UUID()

  func testOneRecordingIsOneStartGiveOrTakeRounding() {
    XCTAssertTrue(WatchRecordingIdentity.matches(start, start.addingTimeInterval(0.6)))
    XCTAssertFalse(WatchRecordingIdentity.matches(start, start.addingTimeInterval(90)))
    XCTAssertFalse(WatchRecordingIdentity.matches(nil, start), "Unknown never matches")
    XCTAssertFalse(WatchRecordingIdentity.matches(nil, nil))
  }

  func testDeviceLocalSaveVetoPersistsOnlyRecordingIdentityAcrossReopen() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("save-vetoes.json")
    let first = WatchSaveVetoStore(url: url)
    let recording = WatchRecordingKey(id: one, start: start)
    XCTAssertTrue(try first.load().isEmpty)
    try first.save([recording, .unknown])

    let reopened = WatchSaveVetoStore(url: url)
    XCTAssertEqual(try reopened.load(), [recording])
    let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [[String: Any]])
    XCTAssertEqual(raw.map { Set($0.keys) }, [Set(["id", "start"])])
    try reopened.save([])
    XCTAssertTrue(try first.load().isEmpty)
  }

  /// RN2-01: the Watch's own identifier decides, whatever the dates say.
  func testTheWatchsIdentifierDecidesBeforeAnyDate() {
    let recording = WatchRecordingKey(id: one, start: start)
    XCTAssertEqual(
      recording.relation(to: WatchRecordingKey(id: one, start: start.addingTimeInterval(30))), .same,
      "One identifier is one recording, even if a start was reported differently")
    XCTAssertEqual(
      recording.relation(to: WatchRecordingKey(id: two, start: start)), .different,
      "Two identifiers are two recordings, even with the same start")
    // A Watch build that sends no identifier, or a recording restored without
    // one: the Watch's start dates decide.
    XCTAssertEqual(recording.relation(to: WatchRecordingKey(start: start.addingTimeInterval(0.4))), .same)
    XCTAssertEqual(recording.relation(to: WatchRecordingKey(start: start.addingTimeInterval(600))), .different)
    XCTAssertEqual(recording.relation(to: .unknown), .unknown)
    XCTAssertEqual(WatchRecordingKey(id: one).relation(to: WatchRecordingKey(start: start)), .unknown)
  }

  /// RN-01: an old Discard must never reach a new recording.
  func testAnUnsentEndGoesOnlyToItsOwnRecording() {
    let discard = PendingWatchEnd(
      recording: WatchRecordingKey(id: one, start: start), save: false,
      requestedAt: start.addingTimeInterval(900))
    XCTAssertEqual(discard.onLive(WatchRecordingKey(id: one, start: start)), .resend)
    XCTAssertEqual(
      discard.onLive(WatchRecordingKey(id: two, start: start.addingTimeInterval(1_800))), .over,
      "A different recording is live: the owed one has ended, and the new one is left alone")
    XCTAssertEqual(discard.onLive(.unknown), .wait, "Can't tell: never send")
    let onlyID = PendingWatchEnd(
      recording: WatchRecordingKey(id: one), save: false,
      requestedAt: start.addingTimeInterval(900))
    XCTAssertEqual(onlyID.onLive(WatchRecordingKey(start: start)), .wait)
  }

  /// RN2-07: an end asked for before the Watch said which recording it was
  /// belongs to the recording that was already running then, and to no later one.
  func testAnEndWithNoIdentityBelongsToTheRecordingRunningWhenItWasAsked() {
    let asked = start.addingTimeInterval(900)
    let discard = PendingWatchEnd(recording: .unknown, save: false, requestedAt: asked)
    XCTAssertEqual(discard.onLive(WatchRecordingKey(id: one, start: start)), .resend)
    XCTAssertEqual(
      discard.onLive(WatchRecordingKey(id: two, start: asked.addingTimeInterval(120))), .over,
      "Started after the request: not the recording the person ended")
    XCTAssertEqual(discard.isOwed(by: WatchRecordingKey(id: one, start: start)), true)
  }

  /// RN2-11: only the owed recording's end, or a later recording's, settles it.
  func testOnlyTheOwedRecordingOrALaterOneEndingSettlesAnEnd() {
    let owed = PendingWatchEnd(
      recording: WatchRecordingKey(id: one, start: start), save: false,
      requestedAt: start.addingTimeInterval(900))
    XCTAssertEqual(owed.onEnded(WatchRecordingKey(id: one, start: start)), .over)
    XCTAssertEqual(
      owed.onEnded(WatchRecordingKey(id: two, start: start.addingTimeInterval(3_600))), .over,
      "A later recording ended, so the owed one ended first")
    XCTAssertEqual(
      owed.onEnded(WatchRecordingKey(id: two, start: start.addingTimeInterval(-3_600))), .wait,
      "A late report from an earlier recording says nothing about this one")
  }

  /// RN-02, RN2-01: a later recording's numbers never land on an earlier
  /// workout, and a recording the Watch hadn't named yet is matched by the
  /// session it was finished alongside.
  func testAFinalReadingBelongsOnlyToTheWorkoutItMeasured() {
    let session = UUID()
    let target = WatchSummaryTarget(
      sessionID: "done", owner: "guest", recording: WatchRecordingKey(id: one, start: start),
      instance: session)
    XCTAssertEqual(target.outcome(for: WatchRecordingKey(id: one, start: start), instance: nil), .store)
    XCTAssertEqual(
      target.outcome(for: WatchRecordingKey(id: two, start: start.addingTimeInterval(3_600)), instance: nil),
      .superseded)
    XCTAssertEqual(
      target.outcome(for: WatchRecordingKey(id: two, start: start.addingTimeInterval(-3_600)), instance: nil),
      .ignore, "An earlier recording's late reading leaves this workout waiting for its own")

    let unnamed = WatchSummaryTarget(
      sessionID: "done", owner: "guest", recording: .unknown, instance: session)
    XCTAssertEqual(unnamed.outcome(for: WatchRecordingKey(id: one, start: start), instance: session), .store)
    XCTAssertEqual(
      unnamed.outcome(for: WatchRecordingKey(id: one, start: start), instance: UUID()), .ignore)
    XCTAssertEqual(unnamed.outcome(for: WatchRecordingKey(id: one, start: start), instance: nil), .ignore)
  }

  /// RN2-02: what the app keeps between launches, including an end the Watch
  /// never got, reads back; values an earlier build wrote still read.
  func testTheStoredRecordReadsBackAndReadsEarlierFormats() throws {
    let discard = OwedWatchEnd(
      pending: PendingWatchEnd(
        recording: WatchRecordingKey(id: one, start: start), save: false,
        requestedAt: start.addingTimeInterval(60)),
      acknowledged: true)
    let finish = OwedWatchEnd(
      pending: PendingWatchEnd(recording: .unknown, save: true, requestedAt: start),
      acknowledged: false)
    let record = WatchRecordingRecord(
      session: "s", recording: WatchRecordingKey(id: one, start: start), ends: [discard, finish],
      discardReportUnread: true)
    let stored = try XCTUnwrap(record.stored())
    let read = try XCTUnwrap(WatchRecordingRecord(stored: stored))
    XCTAssertEqual(read.session, "s")
    XCTAssertEqual(read.recording, WatchRecordingKey(id: one, start: start))
    XCTAssertEqual(read.ends, [discard, finish], "RN3-02: every owed end, oldest first")
    XCTAssertEqual(read.discardReportUnread, true, "RN3-04: an unread report is kept")
    XCTAssertEqual(read.ends.first?.pending.isOwed(by: WatchRecordingKey(start: start)), true)
    let noIdentifier = WatchRecordingRecord(session: "s", recording: WatchRecordingKey(start: start))
    XCTAssertEqual(
      WatchRecordingRecord(stored: try XCTUnwrap(noIdentifier.stored())), noIdentifier,
      "A recording from a Watch that sends no identifier keeps its start")

    XCTAssertNil(WatchRecordingRecord().stored(), "Nothing to keep is no value at all")
    XCTAssertNotNil(
      WatchRecordingRecord(discardReportUnread: true).stored(), "An unread report alone is kept")

    XCTAssertEqual(WatchRecordingRecord(stored: "old-session"), WatchRecordingRecord(session: "old-session"))
    XCTAssertEqual(
      WatchRecordingRecord(stored: "s\n\(start.timeIntervalSince1970)"),
      WatchRecordingRecord(session: "s", recording: WatchRecordingKey(start: start)))
    XCTAssertNil(WatchRecordingRecord(stored: ""))
    XCTAssertNil(WatchRecordingRecord(stored: "{not json"))
  }

  /// The first JSON form kept one end as `unsentEnd`; it still reads, and one
  /// unreadable field or end never loses the rest (RN3-06).
  func testAnEarlierOrPartlyUnreadableRecordKeepsWhatItCan() throws {
    let pending = PendingWatchEnd(
      recording: WatchRecordingKey(id: one), save: false, requestedAt: start)
    let encoder = JSONEncoder()
    let pendingJSON = String(decoding: try encoder.encode(pending), as: UTF8.self)
    let first = try XCTUnwrap(
      WatchRecordingRecord(
        stored: #"{"session":"s","unsentEnd":"# + pendingJSON + #","unsentEndAcknowledged":true}"#))
    XCTAssertEqual(first.ends, [OwedWatchEnd(pending: pending, acknowledged: true)])

    let partly = try XCTUnwrap(
      WatchRecordingRecord(
        stored: #"{"session":42,"owedEnds":[{"pending":"#
          + pendingJSON + #","acknowledged":false},{"pending":{"save":"no"}}]}"#))
    XCTAssertNil(partly.session, "The unreadable field alone is lost")
    XCTAssertEqual(partly.ends, [OwedWatchEnd(pending: pending, acknowledged: false)])
  }
}

final class StoreSetAsideTests: XCTestCase {
  private func directory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  private func names(in directory: URL) throws -> Set<String> {
    Set(try FileManager.default.contentsOfDirectory(atPath: directory.path))
  }

  /// RN-08: a failed rename leaves every file where it was, so a new store
  /// never opens next to the old store's write-ahead log.
  func testSettingAsideIsAllOrNothing() throws {
    let directory = try directory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    for suffix in ["", "-wal", "-shm"] {
      try Data("old\(suffix)".utf8).write(to: URL(fileURLWithPath: store.path + suffix))
    }
    // Something already holds one of the target names, so that move fails.
    try Data("blocker".utf8).write(to: URL(fileURLWithPath: store.path + "-wal.unreadable-42"))

    XCTAssertThrowsError(try StoreSetAside.setAside(store, stamp: 42))
    for suffix in ["", "-wal", "-shm"] {
      XCTAssertEqual(
        try Data(contentsOf: URL(fileURLWithPath: store.path + suffix)), Data("old\(suffix)".utf8),
        "\(suffix) is back where it was")
    }
    XCTAssertFalse(FileManager.default.fileExists(atPath: store.path + ".unreadable-42"))
  }

  /// The last destination is already occupied, so the side files stay put.
  func testAnOccupiedLastDestinationDoesNotMoveAnySideFile() throws {
    let directory = try directory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    for suffix in ["", "-wal", "-shm"] {
      try Data("old\(suffix)".utf8).write(to: URL(fileURLWithPath: store.path + suffix))
    }
    try Data("blocker".utf8).write(to: URL(fileURLWithPath: store.path + ".unreadable-42"))

    XCTAssertThrowsError(try StoreSetAside.setAside(store, stamp: 42))
    for suffix in ["", "-wal", "-shm"] {
      XCTAssertEqual(
        try Data(contentsOf: URL(fileURLWithPath: store.path + suffix)), Data("old\(suffix)".utf8),
        "\(suffix) is back where it was")
    }
    XCTAssertEqual(
      try names(in: directory),
      ["workspace.sqlite", "workspace.sqlite-wal", "workspace.sqlite-shm", "workspace.sqlite.unreadable-42"],
      "No side file is left set aside")
  }

  func testOpeningCompletesAnInterruptedSetAsideBeforeItTouchesSQLite() throws {
    let root = try directory()
    let suffixes = ["-wal", "-shm", "-journal", ""]
    // The app can stop before the first move, between moves, or after the
    // last move and before the recovery intent has been removed.
    for movedCount in 0...suffixes.count {
      let folder = root.appendingPathComponent(String(movedCount), isDirectory: true)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let store = folder.appendingPathComponent("workspace.sqlite")
      let pending = folder.appendingPathComponent("workspace.sqlite.set-aside-pending.json")
      try Data(#"{"version":1,"stamp":42,"suffixes":["-wal","-shm","-journal",""]}"#.utf8)
        .write(to: pending)
      for (index, suffix) in suffixes.enumerated() {
        let archive = index < movedCount ? ".unreadable-42" : ""
        try Data("original\(suffix)".utf8).write(
          to: folder.appendingPathComponent("workspace.sqlite" + suffix + archive))
      }

      _ = try WorkspaceStore(url: store, catalog: Fixtures.catalog)

      XCTAssertTrue(FileManager.default.fileExists(atPath: store.path))
      XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
      for suffix in suffixes {
        let archived = folder.appendingPathComponent("workspace.sqlite" + suffix + ".unreadable-42")
        XCTAssertEqual(try Data(contentsOf: archived), Data("original\(suffix)".utf8))
      }
    }
  }

  func testAnInconsistentInterruptedSetAsidePreservesBothCopies() throws {
    let folder = try directory()
    let store = folder.appendingPathComponent("workspace.sqlite")
    let wal = folder.appendingPathComponent("workspace.sqlite-wal")
    let archive = folder.appendingPathComponent("workspace.sqlite-wal.unreadable-42")
    let pending = folder.appendingPathComponent("workspace.sqlite.set-aside-pending.json")
    try Data(#"{"version":1,"stamp":42,"suffixes":["-wal",""]}"#.utf8).write(to: pending)
    try Data("one".utf8).write(to: wal)
    try Data("two".utf8).write(to: archive)

    XCTAssertThrowsError(try WorkspaceStore(url: store, catalog: Fixtures.catalog))
    XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: pending.path))
    XCTAssertEqual(try Data(contentsOf: wal), Data("one".utf8))
    XCTAssertEqual(try Data(contentsOf: archive), Data("two".utf8))
  }

  func testCopyForRecoveryReadsBothSidesOfTheIntentWithoutResumingIt() throws {
    let folder = try directory()
    let store = folder.appendingPathComponent("workspace.sqlite")
    let pending = folder.appendingPathComponent("workspace.sqlite.set-aside-pending.json")
    let journal = folder.appendingPathComponent("workspace.sqlite-journal.unreadable-42")
    let intent = Data(#"{"version":1,"stamp":42,"suffixes":["-journal",""]}"#.utf8)
    try intent.write(to: pending)
    try Data("database".utf8).write(to: store)
    try Data("journal".utf8).write(to: journal)
    let destination = try directory().appendingPathComponent("copy.sqlite")

    let copies = try StoreSetAside.copyForRecovery(store, to: destination)

    XCTAssertEqual(copies.map(\.lastPathComponent), ["copy.sqlite-journal", "copy.sqlite"])
    XCTAssertEqual(try Data(contentsOf: copies[0]), Data("journal".utf8))
    XCTAssertEqual(try Data(contentsOf: copies[1]), Data("database".utf8))
    XCTAssertEqual(try Data(contentsOf: pending), intent)
    XCTAssertEqual(try names(in: folder), Set([store, pending, journal].map(\.lastPathComponent)))
  }

  func testAnInterruptedMemberRecoveryKeepsItsNoticeAfterReopening() throws {
    let folder = try directory()
    let store = WorkspaceStore.memberStoreURL(directory: folder, memberReference: "original")
    let other = WorkspaceStore.memberStoreURL(directory: folder, memberReference: "other")
    let pending = folder.appendingPathComponent(store.lastPathComponent + ".set-aside-pending.json")
    let intent = Data(#"{"version":1,"stamp":42,"suffixes":[""],"memberNotice":"confirmed"}"#.utf8)
    try intent.write(to: pending)
    try Data("original".utf8).write(to: store)

    _ = try WorkspaceStore(url: store, catalog: Fixtures.catalog)

    XCTAssertFalse(FileManager.default.fileExists(atPath: pending.path))
    XCTAssertNil(try StoreSetAside.memberNotice(for: other))
    XCTAssertEqual(try StoreSetAside.memberNotice(for: store), .confirmed)
    try StoreSetAside.acknowledgeMemberNotice(for: store)
    XCTAssertNil(try StoreSetAside.memberNotice(for: store))
  }

  func testGuestArchiveRemovalRequiresAnOwnedFileAndPreservesOtherNames() throws {
    let folder = try directory()
    let store = folder.appendingPathComponent("workspace.sqlite")
    let legacy = folder.appendingPathComponent(
      "workspace.sqlite.unreadable-42.recovery-\(UUID()).json")
    let unowned = folder.appendingPathComponent("workspace.sqlite-journal.unreadable-keep")
    let unexpectedDirectory = folder.appendingPathComponent("workspace.sqlite.unreadable-43")
    try Data().write(to: legacy)
    try Data().write(to: unowned)
    try FileManager.default.createDirectory(
      at: unexpectedDirectory, withIntermediateDirectories: false)

    XCTAssertThrowsError(try StoreSetAside.removeSetAside(for: store))
    XCTAssertTrue(FileManager.default.fileExists(atPath: legacy.path))
    try FileManager.default.removeItem(at: unexpectedDirectory)
    try StoreSetAside.removeSetAside(for: store)
    XCTAssertEqual(try names(in: folder), Set([unowned.lastPathComponent]))
  }

  /// RN-03: removing the store removes everything set aside with it, preserved
  /// snapshot copies included.
  func testRemovingTheStoreLeavesNoSetAsideCopy() throws {
    let directory = try directory()
    let store = directory.appendingPathComponent("member-abc.sqlite")
    try Data("db".utf8).write(to: store)
    try Data("wal".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))
    try Data("journal".utf8).write(to: URL(fileURLWithPath: store.path + "-journal"))
    try Data(#"{"snapshot":1}"#.utf8).write(
      to: directory.appendingPathComponent("member-abc.sqlite.recovery-\(UUID().uuidString).json"))
    let other = directory.appendingPathComponent("member-other.sqlite")
    try Data("other".utf8).write(to: other)

    try StoreSetAside.setAside(store, stamp: 1_764_500_000)
    let journal = URL(fileURLWithPath: store.path + "-journal.unreadable-1764500000")
    XCTAssertEqual(try Data(contentsOf: journal), Data("journal".utf8))
    try WorkspaceStore.removeLocalFiles(at: store)
    let left = try names(in: directory)
    XCTAssertTrue(
      left.allSatisfy { !$0.hasPrefix("member-abc.sqlite") }, "Left behind: \(left.sorted())")
    XCTAssertTrue(left.contains("member-other.sqlite"), "Another member's copy is not touched")
  }

  /// RN-03: a guest's Delete local data also removes the set-aside database,
  /// and copies an earlier build renamed.
  func testDeletingTheGuestsDataRemovesTheSetAsideDatabase() throws {
    let directory = try directory()
    let store = directory.appendingPathComponent("workspace.sqlite")
    try Data("db".utf8).write(to: store)
    try StoreSetAside.setAside(store, stamp: 7)
    let legacy = directory.appendingPathComponent(
      "workspace.sqlite.unreadable-6.recovery-\(UUID().uuidString).json")
    try Data("{}".utf8).write(to: legacy)
    try Data("new".utf8).write(to: store)
    try Data("unrelated".utf8).write(to: directory.appendingPathComponent("presentation.json"))

    XCTAssertEqual(StoreSetAside.setAsideFiles(for: store).count, 2)
    try StoreSetAside.removeSetAside(for: store)
    XCTAssertEqual(try names(in: directory), ["workspace.sqlite", "presentation.json"])
  }
}
