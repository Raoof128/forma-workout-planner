import CryptoKit
import Foundation

/// Repointing a development build at staging must not send the production
/// session there or reuse its unsent training. Keep the original production
/// paths for existing installs; every other origin gets its own namespace.
struct AccountStorage: Sendable {
  let root: URL
  let origin: URL

  private var originalProduction: Bool {
    origin.absoluteString == "https://forma.raoufabedini.dev"
  }

  var keychainAccount: String {
    originalProduction ? "session" : "session:" + origin.absoluteString
  }

  var directory: URL {
    guard !originalProduction else { return root }
    let digest = SHA256.hash(data: Data(origin.absoluteString.utf8))
      .map { String(format: "%02x", $0) }.joined()
    return root.appendingPathComponent("account-\(digest)", isDirectory: true)
  }
}

#if DEBUG
  /// Hosted unit tests launch the real app as their host. Without this, that
  /// launch would restore the owner's Keychain session for the production
  /// account origin and could sync with it (OPUS-20 F1). Under XCTest the
  /// account uses a reserved, unroutable origin (`.invalid` never resolves),
  /// its own directory and an in-memory session, so no test run on a device
  /// can read or change a real member's account. Debug builds only.
  enum AccountTestIsolation {
    static let origin = URL(string: "https://account.xctest.invalid")!
    static let directoryName = "account-xctest"

    /// One detector for the whole app: `LaunchIsolation` (AppModel.swift)
    /// decides, so the account and the workspace store can never disagree
    /// about whether this launch is a hosted test (RA-04).
    static func isHostedTest() -> Bool { LaunchIsolation.current == .hostedTests }

    static func isHostedTest(arguments: [String], environment: [String: String]) -> Bool {
      LaunchIsolation.resolve(arguments: arguments, environment: environment) == .hostedTests
    }
  }
#endif

/// Remembers, on this iPhone only, that a member asked to delete their account
/// and when, so Privacy & account can say a request is outstanding. It is never
/// taken as proof that the deletion happened: only the account's answer to the
/// confirmation (`AccountModel.confirmDeletion`) is. The file holds opaque
/// member references and times, never an address or a password.
enum AccountDeletionLedger {
  /// How long a request is treated as outstanding: the emailed link and code
  /// expire after an hour (`deleteTokenExpiresIn` in server/auth.ts).
  static let window: TimeInterval = 60 * 60
  static let filename = "account-deletion-requests.json"

  private static func url(_ directory: URL) -> URL {
    directory.appendingPathComponent(filename, isDirectory: false)
  }

  private static func read(_ directory: URL) -> [String: Double] {
    guard let data = try? Data(contentsOf: url(directory)),
      let table = try? JSONDecoder().decode([String: Double].self, from: data)
    else { return [:] }
    return table
  }

  private static func write(_ table: [String: Double], to directory: URL) {
    let location = url(directory)
    if table.isEmpty {
      try? FileManager.default.removeItem(at: location)
      return
    }
    guard let data = try? JSONEncoder().encode(table) else { return }
    try? data.write(to: location, options: [.atomic, .completeFileProtection])
  }

  static func record(member: String, in directory: URL, now: Date = .now) {
    var table = read(directory)
    table[member] = now.timeIntervalSince1970
    write(table, to: directory)
  }

  /// When the member asked, or nil when they have not (or it was long ago).
  static func requestedAt(member: String, in directory: URL, now: Date = .now) -> Date? {
    guard let stamp = read(directory)[member] else { return nil }
    let date = Date(timeIntervalSince1970: stamp)
    // Compare in the stored unit: the round trip through a Date can land a
    // fraction of a microsecond after `now` and reject a request made just now.
    let age = now.timeIntervalSince1970 - stamp
    return age >= 0 && age <= window ? date : nil
  }

  static func clear(member: String, in directory: URL) {
    var table = read(directory)
    guard table.removeValue(forKey: member) != nil else { return }
    write(table, to: directory)
  }
}
