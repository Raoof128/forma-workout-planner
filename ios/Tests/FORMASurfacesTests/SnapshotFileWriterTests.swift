import Foundation
import XCTest

@testable import FORMASurfaces

final class SnapshotFileWriterTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_793_200_000)

  private func fixture() -> TrainingSnapshot {
    TrainingSnapshot(
      epoch: "sample", generatedAt: now, expiresAt: now.addingTimeInterval(3600),
      state: .ready, routine: .init(id: "demo", name: "Sample", exercises: 4, minutes: 35),
      week: .init(sessions: 0, goal: 4, days: Array(repeating: false, count: 7)))
  }

  func testEachSnapshotKeepsItsOwnBackupPolicyWithoutChangingItsParent() async throws {
    let manager = FileManager.default
    let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try manager.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? manager.removeItem(at: directory) }
    let sibling = directory.appendingPathComponent("unrelated")
    let untouched = Data("sibling".utf8)
    try untouched.write(to: sibling, options: .withoutOverwriting)
    func excluded(_ url: URL) throws -> Bool {
      try URL(fileURLWithPath: url.path).resourceValues(forKeys: [.isExcludedFromBackupKey])
        .isExcludedFromBackup == true
    }
    let parentWasExcluded = try excluded(directory)
    let siblingWasExcluded = try excluded(sibling)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let writer = SnapshotFileWriter(url: url)
    for sequence in 1...3 {
      if sequence == 3 {
        try writer.invalidate(epoch: "opt-out", at: now, sequence: UInt64(sequence))
      } else {
        var snapshot = fixture()
        snapshot.revision = sequence
        let published = try await writer.publish(snapshot, sequence: UInt64(sequence))
        XCTAssertTrue(published)
      }
      let saved = try TrainingSnapshot.decode(Data(contentsOf: url), at: now)
      XCTAssertEqual(saved.state, sequence == 3 ? .hidden : .ready)
      XCTAssertEqual(saved.revision, sequence == 3 ? 0 : sequence)
      XCTAssertTrue(try excluded(url))
      XCTAssertEqual(try excluded(directory), parentWasExcluded)
      XCTAssertEqual(try excluded(sibling), siblingWasExcluded)
      XCTAssertEqual(try Data(contentsOf: sibling), untouched)
      #if os(iOS)
        let attributes = try manager.attributesOfItem(atPath: url.path)
        XCTAssertEqual(attributes[.protectionKey] as? FileProtectionType, .complete)
      #endif
    }
  }

  func testFailedPublicationDoesNotRemoveAnUnexpectedDirectory() async throws {
    let manager = FileManager.default
    let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    try manager.createDirectory(at: url, withIntermediateDirectories: true)
    defer { try? manager.removeItem(at: directory) }
    let marker = url.appendingPathComponent("leave-this-file")
    let original = Data("existing".utf8)
    try original.write(to: marker, options: .withoutOverwriting)
    let writer = SnapshotFileWriter(url: url)
    do {
      _ = try await writer.publish(fixture(), sequence: 1)
      XCTFail("Unexpected directory was replaced")
    } catch {
      XCTAssertEqual(try Data(contentsOf: marker), original)
    }
    XCTAssertThrowsError(try writer.invalidate(epoch: "opt-out", at: now, sequence: 2))
    XCTAssertEqual(try Data(contentsOf: marker), original)
  }
}
