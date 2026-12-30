import Darwin
import Foundation
import os

/// Only the containing app constructs this writer. The extension has no mutation intent.
public actor SnapshotFileWriter {
  private let latest = OSAllocatedUnfairLock(initialState: UInt64(0))
  private let url: URL
  private let write: @Sendable (TrainingSnapshot, URL) throws -> Void

  public init(url: URL) {
    self.init(url: url, write: Self.writeSnapshot)
  }

  init(url: URL, write: @escaping @Sendable (TrainingSnapshot, URL) throws -> Void) {
    self.url = url
    self.write = write
  }

  @discardableResult
  public func publish(_ snapshot: TrainingSnapshot, sequence: UInt64) throws -> Bool {
    try ordered(sequence) { try write(snapshot, url) }
  }

  /// Finish invalidating the disk snapshot before the app reports opt-out. Hold the same lock as
  /// publication so a queued write for the previous owner cannot recreate it after removal.
  public nonisolated func invalidate(epoch: String, at now: Date = .now, sequence: UInt64) throws {
    let revoked = try ordered(sequence) {
      let hidden = TrainingSnapshot(epoch: epoch, generatedAt: now, expiresAt: now, state: .hidden)
      do {
        try write(hidden, url)
      } catch {
        try Self.removeSnapshot(url)
      }
    }
    guard revoked else { throw CocoaError(.fileWriteUnknown) }
  }

  @discardableResult
  private nonisolated func ordered(
    _ sequence: UInt64, _ operation: @Sendable () throws -> Void
  ) throws -> Bool {
    try latest.withLock { latest in
      guard sequence > latest else { return false }
      latest = sequence
      try operation()
      return true
    }
  }

  private static func removeSnapshot(_ url: URL) throws {
    do {
      let values = try url.resourceValues(forKeys: [.isRegularFileKey])
      guard values.isRegularFile == true else { throw CocoaError(.fileWriteNoPermission) }
      try FileManager.default.removeItem(at: url)
    } catch let error as CocoaError
      where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile
    {
      // A missing snapshot is already inaccessible.
    }
  }

  private static func writeSnapshot(_ snapshot: TrainingSnapshot, _ url: URL) throws {
    let manager = FileManager.default
    let directory = url.deletingLastPathComponent()
    #if os(iOS)
      let attributes: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
    #else
      let attributes: [FileAttributeKey: Any] = [:]
    #endif
    try manager.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: attributes)
    // iOS owns the App Group root. Changing its backup attributes fails on
    // device and would also affect unrelated files. Stage a new file on the
    // same volume so the widget can only open the old or the finished version.
    let scratch = try manager.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: directory, create: true)
    defer { try? manager.removeItem(at: scratch) }
    var pending = scratch.appendingPathComponent(url.lastPathComponent)
    let data = try JSONEncoder().encode(snapshot)
    #if os(iOS)
      try data.write(to: pending, options: [.withoutOverwriting, .completeFileProtection])
    #else
      try data.write(to: pending, options: .withoutOverwriting)
    #endif
    // Apply after writing, since replacing file contents can reset the flag.
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try pending.setResourceValues(values)
    // rename installs the staged inode with its own protection and backup
    // metadata. The same atomic operation handles first write and revocation.
    guard Darwin.rename(pending.path, url.path) == 0 else {
      throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }
  }
}
