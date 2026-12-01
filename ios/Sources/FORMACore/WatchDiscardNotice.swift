import Foundation

/// The Watch's note that it discarded a recording, sent with
/// `WCSession.transferUserInfo`. WatchConnectivity queues it and delivers it
/// even after the workout session has ended, which a message on the mirrored
/// session can't promise (review R5-01). It holds the recording's identifier
/// only, or its start when the Watch gave it no identifier: never a
/// measurement, never anything about the FORMA workout.
///
/// A build that predates it ignores it: an older iPhone has no handler for
/// user info, and an older Watch never sends it. Compiled into the Watch app
/// as well (`project.yml`), which does not link FORMACore.
public struct WatchDiscardNotice: Equatable, Sendable {
  public static let kindKey = "formaNotice"
  public static let kind = "recordingDiscarded"
  static let identifierKey = "recordingID"
  static let startKey = "recordingStart"

  public let recordingID: UUID?
  /// Seconds since 1970 on the Watch's clock; only without an identifier.
  public let start: Date?

  /// Nil when nothing names the recording.
  public init?(recordingID: UUID?, start: Date?) {
    guard recordingID != nil || start != nil else { return nil }
    self.recordingID = recordingID
    self.start = recordingID == nil ? start : nil
  }

  /// Property-list values only, as `transferUserInfo` requires.
  public var userInfo: [String: Any] {
    var info: [String: Any] = [Self.kindKey: Self.kind]
    if let recordingID { info[Self.identifierKey] = recordingID.uuidString }
    if let start { info[Self.startKey] = start.timeIntervalSince1970 }
    return info
  }

  /// Nil for any other user info, or a notice that names no recording.
  public init?(userInfo: [String: Any]) {
    guard userInfo[Self.kindKey] as? String == Self.kind else { return nil }
    let identifier = (userInfo[Self.identifierKey] as? String).flatMap(UUID.init(uuidString:))
    let seconds = (userInfo[Self.startKey] as? Double).flatMap { $0.isFinite ? $0 : nil }
    self.init(recordingID: identifier, start: seconds.map(Date.init(timeIntervalSince1970:)))
  }
}
