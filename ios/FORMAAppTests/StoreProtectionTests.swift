import Foundation
import XCTest

@testable import FORMA

/// The training files' data protection class (owner decision, 2 December
/// 2026): readable and writable while the iPhone is locked after its first
/// unlock, so the Watch and the Lock Screen can log sets. Attributes are real
/// only on a device; run these on the iPhone.
final class StoreProtectionTests: XCTestCase {
  private func requireProtectionAttributes() throws {
    #if targetEnvironment(simulator)
      throw XCTSkip("File protection classes require a physical iPhone. Run the device suite.")
    #endif
  }

  private func directory() throws -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    return directory
  }

  func testTheTrainingIsProtectedUntilFirstUnlockNotCompletely() {
    XCTAssertEqual(StoreProtection.level, .completeUntilFirstUserAuthentication)
    XCTAssertNotEqual(StoreProtection.level, .complete)
    XCTAssertTrue(
      StoreProtection.writing.contains(.completeFileProtectionUntilFirstUserAuthentication))
  }

  /// An earlier build's Complete-protected store, side files and member
  /// folder move to the new class at launch.
  func testLaunchMovesAnEarlierBuildsCompleteFiles() throws {
    try requireProtectionAttributes()
    let root = try directory()
    let member = root.appendingPathComponent("account-test", isDirectory: true)
    try FileManager.default.createDirectory(at: member, withIntermediateDirectories: true)
    let files = [
      root.appendingPathComponent("workspace.sqlite"),
      root.appendingPathComponent("workspace.sqlite-wal"),
      root.appendingPathComponent("workspace.sqlite-shm"),
      root.appendingPathComponent("workspace.sqlite.recovery-1.json"),
      member.appendingPathComponent("member-x.sqlite"),
    ]
    for file in files {
      try Data("x".utf8).write(to: file, options: .completeFileProtection)
      XCTAssertEqual(StoreProtection.protection(of: file), .complete)
    }
    XCTAssertFalse(StoreProtection.opensWhileLocked(root), "Complete files close when locked")

    AppModel.protectFiles(in: root)
    for item in files + [root, member] {
      XCTAssertEqual(
        StoreProtection.protection(of: item), StoreProtection.level, item.lastPathComponent)
    }
    XCTAssertTrue(StoreProtection.opensWhileLocked(root))
  }

  func testAMissingDirectoryNeverOpensWhileLocked() {
    let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    XCTAssertFalse(StoreProtection.opensWhileLocked(missing))
  }

  func testAnInvalidProbeDoesNotAuthorizeLockedAccess() throws {
    let root = try directory()
    let probe = root.appendingPathComponent(StoreProtection.probeName)
    try Data("invalid".utf8).write(to: probe, options: [.atomic, StoreProtection.writing])
    XCTAssertFalse(StoreProtection.opensWhileLocked(root))
    XCTAssertFalse(StoreProtection.apply(to: probe), "A regular file is not a store directory")
  }

  /// Review L2: an existing directory that no pass has marked (empty, or an
  /// earlier build's) is never taken as open while locked; a pass that moved
  /// everything writes the probe in the same class.
  func testOnlyAMarkedDirectoryOpensWhileLocked() throws {
    try requireProtectionAttributes()
    let root = try directory()
    XCTAssertFalse(StoreProtection.opensWhileLocked(root), "no probe, nothing known")
    XCTAssertTrue(StoreProtection.apply(to: root))
    let probe = root.appendingPathComponent(StoreProtection.probeName)
    XCTAssertEqual(StoreProtection.protection(of: probe), StoreProtection.level)
    XCTAssertTrue(StoreProtection.opensWhileLocked(root))
    try FileManager.default.removeItem(at: probe)
    XCTAssertFalse(StoreProtection.opensWhileLocked(root))
  }

  func testFilesWrittenBesideTheStoreKeepTheNewClass() throws {
    try requireProtectionAttributes()
    let root = try directory()
    AppModel.protectFiles(in: root)
    let ledger = root.appendingPathComponent("account-deletion-requests.json")
    try Data("{}".utf8).write(to: ledger, options: [.atomic, StoreProtection.writing])
    XCTAssertEqual(StoreProtection.protection(of: ledger), StoreProtection.level)
  }

  func testAnEarlierProbeDoesNotCertifyTheCurrentStore() throws {
    try requireProtectionAttributes()
    let root = try directory()
    XCTAssertTrue(StoreProtection.apply(to: root))
    let probe = root.appendingPathComponent(StoreProtection.probeName)
    try Data("1".utf8).write(to: probe, options: [.atomic, StoreProtection.writing])
    XCTAssertFalse(StoreProtection.opensWhileLocked(root))
  }

  func testAPreviousPassDoesNotCertifyANewCompleteProtectedSidecar() throws {
    try requireProtectionAttributes()
    let root = try directory()
    XCTAssertTrue(StoreProtection.apply(to: root))
    let wal = root.appendingPathComponent("workspace.sqlite-wal")
    try Data("fixture".utf8).write(to: wal, options: .completeFileProtection)
    XCTAssertFalse(StoreProtection.opensWhileLocked(root))

    XCTAssertTrue(StoreProtection.apply(to: root))
    XCTAssertEqual(StoreProtection.protection(of: wal), StoreProtection.level)
    XCTAssertTrue(StoreProtection.opensWhileLocked(root))
  }

  func testAnUnverifiedItemInvalidatesThePreviousProbe() throws {
    try requireProtectionAttributes()
    let root = try directory()
    XCTAssertTrue(StoreProtection.apply(to: root))
    let otherDirectory = try directory()
    let link = root.appendingPathComponent("unexpected-store")
    let probe = root.appendingPathComponent(StoreProtection.probeName)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: otherDirectory)

    XCTAssertFalse(StoreProtection.opensWhileLocked(root))
    XCTAssertFalse(StoreProtection.apply(to: root))
    XCTAssertFalse(FileManager.default.fileExists(atPath: probe.path))
  }
}
