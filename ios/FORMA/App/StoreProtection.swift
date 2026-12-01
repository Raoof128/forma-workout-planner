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

  /// Puts `directory`, and everything in it at any depth, in `level`. Files
  /// SQLite or Foundation create later inherit the directory's class. Existing
  /// installs made everything `complete`; this moves them on the next launch.
  ///
  /// Best effort and never fatal: a file that can't be changed (a `complete`
  /// file while the iPhone is locked) stays as it was, still protected, and is
  /// tried again at the next launch; the failure is logged without its path.
  /// Returns whether every item is now in `level`.
  @discardableResult
  static func apply(to directory: URL) -> Bool {
    let files = FileManager.default
    var allApplied = true
    for item in [directory] + contents(of: directory) {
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
    return allApplied
  }

  /// Whether the training in `directory` can be opened and saved while the
  /// iPhone is locked: no item is still `complete` (or `completeUnlessOpen`),
  /// and every file can be read now, which also fails before the iPhone's
  /// first unlock after a restart. False when the directory doesn't exist.
  static func opensWhileLocked(_ directory: URL) -> Bool {
    guard FileManager.default.fileExists(atPath: directory.path) else { return false }
    for item in [directory] + contents(of: directory) {
      switch protection(of: item) {
      case .complete?, .completeUnlessOpen?: return false
      default: break
      }
      guard isDirectory(item) || readable(item) else { return false }
    }
    return true
  }

  static func protection(of item: URL) -> FileProtectionType? {
    (try? FileManager.default.attributesOfItem(atPath: item.path))?[.protectionKey]
      as? FileProtectionType
  }

  /// Everything below `directory`, depth first.
  private static func contents(of directory: URL) -> [URL] {
    guard
      let enumerator = FileManager.default.enumerator(
        at: directory, includingPropertiesForKeys: [.isDirectoryKey], options: [],
        errorHandler: { _, _ in true })
    else { return [] }
    return enumerator.compactMap { $0 as? URL }
  }

  private static func isDirectory(_ item: URL) -> Bool {
    (try? item.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
  }

  /// One byte read, or an empty file opened: refused when its class key is gone.
  private static func readable(_ file: URL) -> Bool {
    guard let handle = try? FileHandle(forReadingFrom: file) else { return false }
    defer { try? handle.close() }
    do {
      _ = try handle.read(upToCount: 1)
      return true
    } catch {
      return false
    }
  }
}
