import Foundation

/// A store that can't be opened is set aside, never deleted: "Start with empty
/// training" renames it so a new store can open at the same path.
///
/// The names it produces are the ones `WorkspaceStore.isLocalArtifact` owns
/// (`<store>.unreadable-<stamp>`, `<store>-wal.unreadable-<stamp>`,
/// `<store>-shm.unreadable-<stamp>`), so removing a member's saved copy removes
/// them too. The store's preserved snapshot copies (`<store>.recovery-<UUID>.json`)
/// keep their names: the new store treats them as its own, so Delete local
/// data (`WorkspaceStore.reset`) and member removal delete them. A guest's
/// Delete local data also calls `removeSetAside(for:)` for the renamed database.
public enum StoreSetAside {
  /// Renames the database and its SQLite side files, all or nothing. The side
  /// files move first and every completed move is undone if a later one fails,
  /// so a new store can never open beside an old store's write-ahead log.
  public static func setAside(_ store: URL, stamp: Int) throws {
    let files = FileManager.default
    let mark = ".unreadable-\(stamp)"
    var moves: [(from: URL, to: URL)] = []
    for suffix in ["-wal", "-shm", ""] where files.fileExists(atPath: store.path + suffix) {
      let from = URL(fileURLWithPath: store.path + suffix)
      moves.append((from, URL(fileURLWithPath: store.path + suffix + mark)))
    }
    var done: [(from: URL, to: URL)] = []
    do {
      for move in moves {
        try files.moveItem(at: move.from, to: move.to)
        done.append(move)
      }
    } catch {
      for move in done.reversed() { try? files.moveItem(at: move.to, to: move.from) }
      throw error
    }
  }

  /// Every set-aside copy of this store: the renamed database and side files,
  /// and copies renamed by an earlier build (`<store>.unreadable-<stamp>.recovery-…`).
  public static func setAsideFiles(for store: URL) -> [URL] {
    let directory = store.deletingLastPathComponent()
    let name = store.lastPathComponent
    let prefixes = [name, name + "-wal", name + "-shm"].map { $0 + ".unreadable-" }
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
