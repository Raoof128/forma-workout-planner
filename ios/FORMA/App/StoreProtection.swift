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
  private static let probeContents = Data("FORMA store protection 2\n".utf8)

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
    guard let attributes = try? files.attributesOfItem(atPath: directory.path),
      attributes[.type] as? FileAttributeType == .typeDirectory
    else { return false }
    let probe = directory.appendingPathComponent(probeName)
    // An interrupted migration must leave no positive marker for the old pass.
    do {
      try files.removeItem(at: probe)
    } catch {
      let code = (error as? CocoaError)?.code
      guard code == .fileNoSuchFile || code == .fileReadNoSuchFile else {
        log.error("Protection probe not reset: \(error.localizedDescription, privacy: .private)")
        return false
      }
    }
    guard inspect(directory, excluding: probe, updating: true) else { return false }
    do {
      try probeContents.write(to: probe, options: [.atomic, writing])
      return hasExpectedProtection(probe, type: .typeRegular)
    } catch {
      log.error("Protection probe not written: \(error.localizedDescription, privacy: .private)")
      return false
    }
  }

  /// Whether the training in `directory` opens and saves on a locked iPhone:
  /// the probe exists (every item was in `level` at the last pass) and reads
  /// now (the iPhone has been unlocked since it restarted). False when there
  /// is no probe, so an empty or unknown directory is never taken as open.
  /// Rechecks current attributes in case a file has appeared or the marker
  /// could not be invalidated. Never opens the store or its side files.
  static func opensWhileLocked(_ directory: URL) -> Bool {
    let probe = directory.appendingPathComponent(probeName)
    guard hasExpectedProtection(probe, type: .typeRegular),
      let handle = try? FileHandle(forReadingFrom: probe)
    else { return false }
    defer { try? handle.close() }
    do {
      guard try handle.read(upToCount: probeContents.count + 1) == probeContents else {
        return false
      }
      return inspect(directory, excluding: probe, updating: false)
    } catch {
      return false
    }
  }

  static func protection(of item: URL) -> FileProtectionType? {
    (try? FileManager.default.attributesOfItem(atPath: item.path))?[.protectionKey]
      as? FileProtectionType
  }

  private static func hasExpectedProtection(_ item: URL, type: FileAttributeType) -> Bool {
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: item.path),
      attributes[.type] as? FileAttributeType == type
    else { return false }
    return attributes[.protectionKey] as? FileProtectionType == level
  }

  private static func inspect(_ directory: URL, excluding probe: URL, updating: Bool) -> Bool {
    let files = FileManager.default
    func inspectItem(_ item: URL, requiringDirectory: Bool = false) -> Bool {
      do {
        let attributes = try files.attributesOfItem(atPath: item.path)
        guard let type = attributes[.type] as? FileAttributeType,
          type == .typeDirectory || (!requiringDirectory && type == .typeRegular)
        else { return false }
        if attributes[.protectionKey] as? FileProtectionType == level { return true }
        guard updating else { return false }
        try files.setAttributes([.protectionKey: level], ofItemAtPath: item.path)
        return hasExpectedProtection(item, type: type)
      } catch {
        if updating {
          log.error(
            "Data protection could not be verified: \(error.localizedDescription, privacy: .private)"
          )
        }
        return false
      }
    }

    // Change the directory first so files created by a later writer inherit its class.
    guard inspectItem(directory, requiringDirectory: true) else { return false }
    var fullyEnumerated = true
    guard
      let enumerator = files.enumerator(
        at: directory, includingPropertiesForKeys: nil, options: [],
        errorHandler: { _, error in
          fullyEnumerated = false
          if updating {
            log.error(
              "Data protection inspection incomplete: \(error.localizedDescription, privacy: .private)"
            )
          }
          return true
        })
    else { return false }
    var allVerified = true
    for entry in enumerator {
      guard let item = entry as? URL else {
        allVerified = false
        continue
      }
      if item.path != probe.path, !inspectItem(item) { allVerified = false }
    }
    return fullyEnumerated && allVerified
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
