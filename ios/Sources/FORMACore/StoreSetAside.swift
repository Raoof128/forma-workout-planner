import Foundation

/// A store that can't be opened is set aside, never deleted: "Start with empty
/// training" renames it so a new store can open at the same path.
///
/// The names it produces are the ones `WorkspaceStore.isLocalArtifact` owns
/// (`<store>.unreadable-<stamp>` and its renamed SQLite side files), so removing
/// a member's saved copy removes them too. Preserved snapshot copies (`<store>.recovery-<UUID>.json`)
/// keep their names: the new store treats them as its own, so Delete local
/// data (`WorkspaceStore.reset`) and member removal delete them. A guest's
/// Delete local data also calls `removeSetAside(for:)` for the renamed database.
public enum StoreSetAside {
  // Schema creation and the legacy schema upgrade can leave a rollback journal
  // before SQLite switches the connection to write-ahead logging.
  public static let sqliteSuffixes = ["-wal", "-shm", "-journal", ""]
  static let pendingSuffix = ".set-aside-pending.json"
  private static let lock = NSLock()

  private struct Intent: Codable {
    let version: Int
    let stamp: Int
    let suffixes: [String]
  }

  /// Records which files belong to the archive before moving any of them.
  /// Stop all connections before calling. A subsequent open finishes any
  /// interrupted move before SQLite sees a database without its side files.
  public static func setAside(_ store: URL, stamp: Int) throws {
    guard store.isFileURL else { throw FormaError.storage("A local file URL is required.") }
    try lock.withLock {
      try finishPendingUnlocked(for: store)
      guard stamp >= 0 else { throw FormaError.storage("Invalid recovery archive timestamp.") }
      let intent = Intent(
        version: 1, stamp: stamp,
        suffixes: try sqliteSuffixes.filter { try regularFileExists(file(for: store, suffix: $0)) })
      guard !intent.suffixes.isEmpty else { return }
      let targets = moves(for: store, intent: intent)
      for target in targets where try regularFileExists(target.to) {
        throw FormaError.storage("A recovery archive already exists at that timestamp.")
      }
      let pending = file(for: store, suffix: pendingSuffix)
      let data = try JSONEncoder().encode(intent)
      #if os(iOS)
        try data.write(
          to: pending, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
      #else
        try data.write(to: pending, options: [.atomic])
      #endif
      try move(targets, pending: pending, rollBackOnFailure: true)
    }
  }

  static func finishPending(for store: URL) throws {
    try lock.withLock { try finishPendingUnlocked(for: store) }
  }

  private static func finishPendingUnlocked(for store: URL) throws {
    let pending = file(for: store, suffix: pendingSuffix)
    guard try regularFileExists(pending) else { return }
    let handle = try FileHandle(forReadingFrom: pending)
    defer { try? handle.close() }
    let limit = 512
    guard let data = try handle.read(upToCount: limit + 1), data.count <= limit,
      let intent = try? JSONDecoder().decode(Intent.self, from: data), intent.version == 1,
      intent.stamp >= 0, !intent.suffixes.isEmpty,
      intent.suffixes == sqliteSuffixes.filter({ intent.suffixes.contains($0) })
    else { throw FormaError.storage("The interrupted recovery archive could not be read.") }

    var remaining: [(from: URL, to: URL)] = []
    for target in moves(for: store, intent: intent) {
      let sourceExists = try regularFileExists(target.from)
      let destinationExists = try regularFileExists(target.to)
      guard sourceExists != destinationExists else {
        throw FormaError.storage("The interrupted recovery archive is incomplete.")
      }
      if sourceExists { remaining.append(target) }
    }
    // A newly appearing side file means another writer used the canonical
    // path during recovery. Refuse to pair those bytes with a different store.
    for suffix in sqliteSuffixes where !intent.suffixes.contains(suffix) {
      guard try !regularFileExists(file(for: store, suffix: suffix)) else {
        throw FormaError.storage("The interrupted recovery archive has unexpected files.")
      }
    }
    try move(remaining, pending: pending, rollBackOnFailure: false)
  }

  private static func moves(for store: URL, intent: Intent) -> [(from: URL, to: URL)] {
    intent.suffixes.map { suffix in
      (
        file(for: store, suffix: suffix),
        file(for: store, suffix: suffix + ".unreadable-\(intent.stamp)")
      )
    }
  }

  private static func file(for store: URL, suffix: String) -> URL {
    store.deletingLastPathComponent().appendingPathComponent(store.lastPathComponent + suffix)
  }

  private static func regularFileExists(_ url: URL) throws -> Bool {
    do {
      let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
      guard attributes[.type] as? FileAttributeType == .typeRegular else {
        throw FormaError.storage("A recovery archive item is not a regular file.")
      }
      return true
    } catch let error as CocoaError
      where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile
    {
      return false
    }
  }

  private static func move(
    _ moves: [(from: URL, to: URL)], pending: URL, rollBackOnFailure: Bool
  ) throws {
    let files = FileManager.default
    var done: [(from: URL, to: URL)] = []
    do {
      for target in moves {
        try files.moveItem(at: target.from, to: target.to)
        done.append(target)
      }
    } catch {
      if rollBackOnFailure {
        // Keep the intent if rollback itself fails. The next open can then
        // determine which files still need to be moved.
        for target in done.reversed() { try files.moveItem(at: target.to, to: target.from) }
        try files.removeItem(at: pending)
      }
      throw error
    }
    try files.removeItem(at: pending)
  }

  /// Every set-aside copy of this store: the renamed database and side files,
  /// and copies renamed by an earlier build (`<store>.unreadable-<stamp>.recovery-…`).
  public static func setAsideFiles(for store: URL) -> [URL] {
    let directory = store.deletingLastPathComponent()
    let prefixes = sqliteSuffixes.map { store.lastPathComponent + $0 + ".unreadable-" }
    let listed =
      (try? FileManager.default.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: nil)) ?? []
    return listed.filter { file in
      prefixes.contains { file.lastPathComponent.hasPrefix($0) }
    }
  }

  /// Deletes every set-aside copy of this store, for Delete local data.
  public static func removeSetAside(for store: URL) throws {
    for file in setAsideFiles(for: store) {
      do { try FileManager.default.removeItem(at: file) } catch {
        let error = error as NSError
        guard error.domain == NSCocoaErrorDomain, error.code == NSFileNoSuchFileError else {
          throw error
        }
      }
    }
  }
}
