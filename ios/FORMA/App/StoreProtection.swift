import Foundation
import os

/// The data protection class of FORMA's training data: the app's data
/// directory (`AppModel.dataDirectory`), every store in it (guest and member
/// SQLite databases with their `-wal` and `-shm` files, preserved recovery
/// copies, set-aside copies) and the small files beside them (presentation
/// preferences, the account directory and its ledgers).
///
/// Owner decision, 2 December 2026: `completeUntilFirstUserAuthentication`
/// rather than `complete`, so a set ticked on the Apple Watch, or with the Lock
/// Screen's Complete set, is saved while the iPhone is locked. The files stay
/// encrypted until the iPhone is first unlocked after a restart, and are
/// excluded from backups as before. The widget snapshot in the App Group keeps
/// `complete` (its extension is Complete by entitlement, so locked widgets show
/// nothing), and exports the person makes keep `complete`.
enum StoreProtection {
  static let level: FileProtectionType = .completeUntilFirstUserAuthentication
  /// For `Data.write(to:options:)`.
  static let writing: Data.WritingOptions = .completeFileProtectionUntilFirstUserAuthentication

  private static let log = Logger(subsystem: "dev.raoufabedini.forma", category: "storage")

  /// A tiny file written with `level` once every item in the directory is in
  /// `level`. Reading it is how the app tells, without touching SQLite's own
  /// files, that its training opens on a locked iPhone: it can't be read
  /// before the first unlock after a restart, and it is absent while any item
  /// still has an earlier build's `complete` class.
  static let probeName = ".protection-probe"

  /// Puts `directory`, and everything in it at any depth, in `level`. Files
  /// SQLite or Foundation create later inherit the directory's class. Existing
  /// installs made everything `complete`; this moves them on the next launch.
  ///
  /// Best effort and never fatal: a file that can't be changed (a `complete`
  /// file while the iPhone is locked) stays as it was, still protected, and is
  /// tried again at the next launch; the failure is logged without its path.
  /// No writer in the data directory uses a weaker class than `level` (they
  /// inherit it or write with `writing`), so an item left unchanged is never
  /// less protected than the rest. Writes the probe when every item is in
  /// `level` and removes it otherwise. Returns whether every item is.
  @discardableResult
  static func apply(to directory: URL) -> Bool {
    let files = FileManager.default
    let probe = directory.appendingPathComponent(probeName)
    var allApplied = true
    // The probe (here or in a member folder) is rewritten below, never changed in place.
    for item in [directory] + contents(of: directory) where item.lastPathComponent != probeName {
      do {
        if protection(of: item) != level {
          try files.setAttributes([.protectionKey: level], ofItemAtPath: item.path)
        }
      } catch {
        allApplied = false
        log.error(
          "Data protection unchanged for one item: \(error.localizedDescription, privacy: .private)"
        )
      }
    }
    if allApplied {
      do {
        try Data("1".utf8).write(to: probe, options: [.atomic, writing])
      } catch {
        allApplied = false
        log.error("Protection probe not written: \(error.localizedDescription, privacy: .private)")
      }
    }
    if !allApplied { try? files.removeItem(at: probe) }
    return allApplied
  }

  /// Whether the training in `directory` opens and saves on a locked iPhone:
  /// the probe exists (every item was in `level` at the last pass) and reads
  /// now (the iPhone has been unlocked since it restarted). False when there
  /// is no probe, so an empty or unknown directory is never taken as open.
  /// Reads one small file; never opens the store or its side files.
  static func opensWhileLocked(_ directory: URL) -> Bool {
    let probe = directory.appendingPathComponent(probeName)
    guard let handle = try? FileHandle(forReadingFrom: probe) else { return false }
    defer { try? handle.close() }
    do {
      return try handle.read(upToCount: 1)?.isEmpty == false
    } catch {
      return false
    }
  }

  static func protection(of item: URL) -> FileProtectionType? {
    (try? FileManager.default.attributesOfItem(atPath: item.path))?[.protectionKey]
      as? FileProtectionType
  }

  /// Everything below `directory`, depth first.
  private static func contents(of directory: URL) -> [URL] {
    guard
      let enumerator = FileManager.default.enumerator(
        at: directory, includingPropertiesForKeys: nil, options: [],
        errorHandler: { _, _ in true })
    else { return [] }
    return enumerator.compactMap { $0 as? URL }
  }
}

/// `StoreProtection.opensWhileLocked` for the app's data directory, read once
/// and kept until the iPhone locks or unlocks or launch moves the files, so a
/// Watch check on a locked iPhone doesn't read from disk each time.
@MainActor
final class LockedAccessProbe {
  static let shared = LockedAccessProbe()
  private var cached: Bool?

  func opensWhileLocked() -> Bool {
    if let cached { return cached }
    let value = AppModel.dataDirectoryLocation().map(StoreProtection.opensWhileLocked) ?? false
    cached = value
    return value
  }

  func invalidate() { cached = nil }
}
