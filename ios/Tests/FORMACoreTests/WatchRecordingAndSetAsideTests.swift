import Foundation
import XCTest

@testable import FORMACore

/// Review round 2 (RN-01..RN-04, RN-03, RN-08): Watch requests and readings are
/// tied to the recording they belong to, and a set-aside store is removable.
final class WatchRecordingIdentityTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)

  func testOneRecordingIsOneStartGiveOrTakeRounding() {
    XCTAssertTrue(WatchRecordingIdentity.matches(start, start.addingTimeInterval(0.6)))
    XCTAssertFalse(WatchRecordingIdentity.matches(start, start.addingTimeInterval(90)))
    XCTAssertFalse(WatchRecordingIdentity.matches(nil, start), "Unknown never matches")
    XCTAssertFalse(WatchRecordingIdentity.matches(nil, nil))
  }

  /// RN-01: an old Discard must never reach a new recording.
  func testAnUnsentEndGoesOnlyToItsOwnRecording() {
    let discard = PendingWatchEnd(recordingStart: start, save: false)
    XCTAssertEqual(discard.onFollow(recordingStart: start.addingTimeInterval(0.4)), .resend)
    XCTAssertEqual(
      discard.onFollow(recordingStart: start.addingTimeInterval(600)), .drop,
      "A different recording: the old one has ended, and the new one is left alone")
    XCTAssertEqual(discard.onFollow(recordingStart: nil), .keep, "Can't tell: never send")
    let unknown = PendingWatchEnd(recordingStart: nil, save: true)
    XCTAssertEqual(unknown.onFollow(recordingStart: start), .keep)
  }

  /// RN-02: a later recording's numbers never land on an earlier workout.
  func testAFinalReadingBelongsOnlyToTheWorkoutItMeasured() {
    let target = WatchSummaryTarget(sessionID: "done", owner: "guest", recordingStart: start)
    XCTAssertTrue(target.accepts(recordingStart: start.addingTimeInterval(0.5)))
    XCTAssertFalse(target.accepts(recordingStart: start.addingTimeInterval(3_600)))
    XCTAssertFalse(target.accepts(recordingStart: nil))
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

  /// RN2-10: the last move fails after both side files moved, and both moves
  /// are undone.
  func testAFailedLastMoveUndoesTheMovesBeforeIt() throws {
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

  /// RN-03: removing the store removes everything set aside with it, preserved
  /// snapshot copies included.
  func testRemovingTheStoreLeavesNoSetAsideCopy() throws {
    let directory = try directory()
    let store = directory.appendingPathComponent("member-abc.sqlite")
    try Data("db".utf8).write(to: store)
    try Data("wal".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))
    try Data(#"{"snapshot":1}"#.utf8).write(
      to: directory.appendingPathComponent("member-abc.sqlite.recovery-\(UUID().uuidString).json"))
    let other = directory.appendingPathComponent("member-other.sqlite")
    try Data("other".utf8).write(to: other)

    try StoreSetAside.setAside(store, stamp: 1_764_500_000)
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
