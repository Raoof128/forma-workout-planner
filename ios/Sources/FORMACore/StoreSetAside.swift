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
  static let noticeSuffix = ".set-aside-notice"
  private static let lock = NSLock()

  public enum MemberNotice: String, Codable, Sendable {
    case possible, confirmed
  }

  private struct Intent: Codable {
    let version: Int
    let stamp: Int
    let suffixes: [String]
    let memberNotice: MemberNotice?
  }

  /// Records which files belong to the archive before moving any of them.
  /// Stop all connections before calling. A subsequent open finishes any
  /// interrupted move before SQLite sees a database without its side files.
  public static func setAside(_ store: URL, stamp: Int, memberNotice: MemberNotice? = nil) throws {
    guard store.isFileURL else { throw FormaError.storage("A local file URL is required.") }
    try lock.withLock {
      try finishPendingUnlocked(for: store)
      guard stamp >= 0 else { throw FormaError.storage("Invalid recovery archive timestamp.") }
      let intent = Intent(
        version: 1, stamp: stamp,
        suffixes: try sqliteSuffixes.filter { try regularFileExists(file(for: store, suffix: $0)) },
        memberNotice: memberNotice)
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
      try move(targets, store: store, intent: intent, rollBackOnFailure: true)
    }
  }

  static func finishPending(for store: URL) throws {
    try lock.withLock { try finishPendingUnlocked(for: store) }
  }

  /// Copies the original SQLite family, including files already moved by an
  /// interrupted archive, under their normal names in a private destination.
  /// The caller must keep the original closed and supply a fresh directory.
  public static func copyForRecovery(_ store: URL, to copy: URL) throws -> [URL] {
    guard store.isFileURL, copy.isFileURL,
      store.deletingLastPathComponent().resolvingSymlinksInPath()
        != copy.deletingLastPathComponent().resolvingSymlinksInPath()
    else { throw FormaError.storage("A separate local recovery directory is required.") }
    return try lock.withLock {
      let originals: [(suffix: String, source: URL)]
      if let intent = try readIntent(for: store) {
        originals = try pendingFiles(for: store, intent: intent).map { entry in
          (entry.suffix, entry.atSource ? entry.from : entry.to)
        }
      } else {
        let canonical = try existingFiles(for: store, marker: "")
        // A completed archive can be the only copy when the next open failed
        // before it created a replacement. Never mix it with canonical files.
        if canonical.isEmpty, let stamp = try latestArchiveStamp(for: store) {
          originals = try existingFiles(for: store, marker: ".unreadable-\(stamp)")
        } else {
          originals = canonical
        }
      }
      return try originals.map { entry in
        let destination = file(for: copy, suffix: entry.suffix)
        let data = try Data(contentsOf: entry.source, options: [.mappedIfSafe])
        #if os(iOS)
          try data.write(to: destination, options: [.completeFileProtection, .withoutOverwriting])
        #else
          try data.write(to: destination, options: [.withoutOverwriting])
        #endif
        return destination
      }
    }
  }

  private static func existingFiles(for store: URL, marker: String) throws
    -> [(suffix: String, source: URL)]
  {
    try sqliteSuffixes.compactMap { suffix in
      let original = file(for: store, suffix: suffix + marker)
      return try regularFileExists(original) ? (suffix, original) : nil
    }
  }

  private static func latestArchiveStamp(for store: URL) throws -> Int? {
    let prefix = store.lastPathComponent + ".unreadable-"
    return try archivedFiles(for: store).compactMap { url in
      let name = url.lastPathComponent
      guard name.hasPrefix(prefix) else { return nil }
      return Int(name.dropFirst(prefix.count))
    }.max()
  }

  private static func finishPendingUnlocked(for store: URL) throws {
    guard let intent = try readIntent(for: store) else { return }
    let remaining = try pendingFiles(for: store, intent: intent)
      .filter(\.atSource).map { (from: $0.from, to: $0.to) }
    try move(remaining, store: store, intent: intent, rollBackOnFailure: false)
  }

  private static func readIntent(for store: URL) throws -> Intent? {
    let pending = file(for: store, suffix: pendingSuffix)
    guard try regularFileExists(pending) else { return nil }
    let handle = try FileHandle(forReadingFrom: pending)
    defer { try? handle.close() }
    let limit = 512
    guard let data = try handle.read(upToCount: limit + 1), data.count <= limit,
      let intent = try? JSONDecoder().decode(Intent.self, from: data), intent.version == 1,
      intent.stamp >= 0, !intent.suffixes.isEmpty,
      intent.suffixes == sqliteSuffixes.filter({ intent.suffixes.contains($0) })
    else { throw FormaError.storage("The interrupted recovery archive could not be read.") }
    return intent
  }

  private static func pendingFiles(for store: URL, intent: Intent) throws
    -> [(suffix: String, from: URL, to: URL, atSource: Bool)]
  {
    let targets = moves(for: store, intent: intent)
    let entries = try zip(intent.suffixes, targets).map { suffix, target in
      let sourceExists = try regularFileExists(target.from)
      let destinationExists = try regularFileExists(target.to)
      guard sourceExists != destinationExists else {
        throw FormaError.storage("The interrupted recovery archive is incomplete.")
      }
      return (suffix, target.from, target.to, sourceExists)
    }
    // A newly appearing side file means another writer used the canonical
    // path during recovery. Refuse to pair those bytes with a different store.
    for suffix in sqliteSuffixes where !intent.suffixes.contains(suffix) {
      guard try !regularFileExists(file(for: store, suffix: suffix)) else {
        throw FormaError.storage("The interrupted recovery archive has unexpected files.")
      }
    }
    return entries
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
    _ moves: [(from: URL, to: URL)], store: URL, intent: Intent, rollBackOnFailure: Bool
  ) throws {
    let files = FileManager.default
    let pending = file(for: store, suffix: pendingSuffix)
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
    // The replacement may open on this or a later launch. Keep the warning
    // independently of the marker that is about to be cleared.
    if let notice = intent.memberNotice {
      let url = file(for: store, suffix: noticeSuffix)
      let value: MemberNotice = try readNotice(at: url) == .confirmed ? .confirmed : notice
      #if os(iOS)
        try Data(value.rawValue.utf8).write(
          to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
      #else
        try Data(value.rawValue.utf8).write(to: url, options: [.atomic])
      #endif
    }
    try files.removeItem(at: pending)
  }

  public static func memberNotice(for store: URL) throws -> MemberNotice? {
    try lock.withLock { try readNotice(at: file(for: store, suffix: noticeSuffix)) }
  }

  public static func acknowledgeMemberNotice(for store: URL) throws {
    try lock.withLock {
      let url = file(for: store, suffix: noticeSuffix)
      guard try regularFileExists(url) else { return }
      try FileManager.default.removeItem(at: url)
    }
  }

  private static func readNotice(at url: URL) throws -> MemberNotice? {
    guard try regularFileExists(url) else { return nil }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    guard let data = try handle.read(upToCount: 10), let value = String(data: data, encoding: .utf8)
    else { return nil }
    return MemberNotice(rawValue: value)
  }

  /// Every set-aside copy of this store: the renamed database and side files,
  /// and copies renamed by an earlier build (`<store>.unreadable-<stamp>.recovery-…`).
  public static func setAsideFiles(for store: URL) -> [URL] {
    (try? archivedFiles(for: store)) ?? []
  }

  private static func archivedFiles(for store: URL) throws -> [URL] {
    try FileManager.default.contentsOfDirectory(
      at: store.deletingLastPathComponent(), includingPropertiesForKeys: nil
    ).filter { isArchive($0, for: store) }
  }

  static func isArchive(_ file: URL, for store: URL) -> Bool {
    let name = file.lastPathComponent
    return sqliteSuffixes.contains { suffix in
      let prefix = store.lastPathComponent + suffix + ".unreadable-"
      guard name.hasPrefix(prefix) else { return false }
      let tail = name.dropFirst(prefix.count)
      let stamp = tail.prefix { $0.asciiValue.map { (48...57).contains($0) } ?? false }
      guard Int(stamp) != nil else { return false }
      let remainder = tail.dropFirst(stamp.count)
      if remainder.isEmpty { return true }
      let legacyPrefix = ".recovery-"
      guard remainder.hasPrefix(legacyPrefix), remainder.hasSuffix(".json") else { return false }
      return UUID(uuidString: String(remainder.dropFirst(legacyPrefix.count).dropLast(5))) != nil
    }
  }

  /// Deletes every set-aside copy of this store, for Delete local data.
  public static func removeSetAside(for store: URL) throws {
    try lock.withLock {
      let targets = try archivedFiles(for: store).filter { try regularFileExists($0) }
      for file in targets {
        do { try FileManager.default.removeItem(at: file) } catch {
          let error = error as NSError
          guard error.domain == NSCocoaErrorDomain, error.code == NSFileNoSuchFileError else {
            throw error
          }
        }
      }
    }
  }
}
