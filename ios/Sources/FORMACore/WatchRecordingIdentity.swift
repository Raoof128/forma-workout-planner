import Foundation

/// Which Apple Watch recording something belongs to: its start date. The
/// iPhone sees the same start as the Watch (the date the Watch passed to
/// `startActivity`, carried by the mirrored session and every snapshot), give
/// or take rounding, so two starts within a second are one recording. An
/// unknown start never matches anything: nothing is sent or stored blind.
public enum WatchRecordingIdentity {
  public static let tolerance: TimeInterval = 1

  public static func matches(_ first: Date?, _ second: Date?) -> Bool {
    guard let first, let second else { return false }
    return abs(first.timeIntervalSince(second)) <= tolerance
  }
}

/// A Finish (save) or Discard the Watch didn't get, tied to the recording it
/// was meant for. Only that recording may ever receive it: a later recording
/// must never be ended, or thrown away, by an old request.
public struct PendingWatchEnd: Equatable, Sendable {
  public var recordingStart: Date?
  public var save: Bool

  public init(recordingStart: Date?, save: Bool) {
    self.recordingStart = recordingStart
    self.save = save
  }

  public enum Reconnect: Equatable, Sendable {
    /// The same recording is back: send it its own end now.
    case resend
    /// A different recording: the one this was for has ended, because a Watch
    /// records one workout at a time. Nothing is owed any more.
    case drop
    /// Which recording this is can't be told: never send; keep telling the person.
    case keep
  }

  /// The Watch mirrored a recording that started at `start` while this was owed.
  public func onFollow(recordingStart start: Date?) -> Reconnect {
    guard recordingStart != nil, start != nil else { return .keep }
    return WatchRecordingIdentity.matches(recordingStart, start) ? .resend : .drop
  }
}

/// The finished FORMA workout a Watch recording's final reading belongs to,
/// and in whose store it is. The reading is stored only on that workout, and
/// only when it came from that recording.
public struct WatchSummaryTarget: Equatable, Sendable {
  public var sessionID: String
  public var owner: String
  public var recordingStart: Date

  public init(sessionID: String, owner: String, recordingStart: Date) {
    self.sessionID = sessionID
    self.owner = owner
    self.recordingStart = recordingStart
  }

  /// Whether a final reading from the recording that started at `start` is this workout's.
  public func accepts(recordingStart start: Date?) -> Bool {
    WatchRecordingIdentity.matches(recordingStart, start)
  }
}
