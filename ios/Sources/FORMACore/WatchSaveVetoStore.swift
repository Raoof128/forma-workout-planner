import Foundation

/// Device-local recording identities that a previous committed Discard bars
/// this iPhone from saving. They authorize no command or replay.
public struct WatchSaveVetoStore: Sendable {
  private let url: URL

  public init(url: URL) { self.url = url }

  public func load() throws -> [WatchRecordingKey] {
    do {
      let data = try Data(contentsOf: url)
      return try JSONDecoder().decode([WatchRecordingKey].self, from: data)
        .filter(\.isKnown)
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return []
    }
  }

  public func save(_ recordings: [WatchRecordingKey]) throws {
    let parent = url.deletingLastPathComponent()
    let files = FileManager.default
    #if os(iOS)
      var directory = parent
      try files.createDirectory(
        at: directory, withIntermediateDirectories: true,
        attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
      var resources = URLResourceValues()
      resources.isExcludedFromBackup = true
      try directory.setResourceValues(resources)
      let options: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
    #else
      try files.createDirectory(at: parent, withIntermediateDirectories: true)
      let options: Data.WritingOptions = .atomic
    #endif
    let data = try JSONEncoder().encode(recordings.filter(\.isKnown))
    try data.write(to: url, options: options)
  }
}
