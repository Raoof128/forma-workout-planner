import Foundation

/// The iPhone's request that the Watch end its recording, sent over
/// WatchConnectivity (`sendMessage` when the Watch is reachable, otherwise the
/// queued `transferUserInfo`). It is the second channel beside
/// `WatchWorkoutMessage.end` on the mirrored workout session: the mirrored
/// session is gone whenever the iPhone app was suspended, relaunched or
/// disconnected, and then Finish or Discard on the iPhone had no way to reach
/// a Watch that went on recording.
///
/// Both channels carry the same request and are idempotent together: the Watch
/// ends a recording once (a second request for a recording that is already
/// ending changes nothing), and ignores a request meant for another recording.
///
/// Property-list values only, as `transferUserInfo` requires. Older builds
/// ignore it both ways. Compiled into the Watch app as well (`project.yml`),
/// which does not link FORMACore: keep it Foundation-only.
public struct WatchEndRequest: Equatable, Sendable {
  public static let kindKey = "formaNotice"
  public static let kind = "endRecording"
  private static let identifiedKind = "endIdentifiedRecording"
  static let identifierKey = "recordingID"
  private static let recordingStartKey = "recordingStart"
  static let saveKey = "save"
  static let requestedAtKey = "requestedAt"

  /// The recording the end is meant for, when the iPhone knows it.
  public let recordingID: UUID?
  /// The Watch's start of that recording, for recovery without a UUID.
  public let recordingStart: Date?
  /// Finish saves the recording to Health; Discard throws it away.
  public let save: Bool
  /// When the person asked, on the iPhone's clock. Decides, only when an
  /// identifier can't, whether the request is for the recording now running:
  /// a request made before that recording started can't be for it.
  public let requestedAt: Date

  /// Both devices keep time from the network, so a few seconds cover any
  /// difference between them.
  public static let clockTolerance: TimeInterval = 5

  public init(
    recordingID: UUID?, recordingStart: Date? = nil, save: Bool, requestedAt: Date
  ) {
    self.recordingID = recordingID
    self.recordingStart = recordingStart
    self.save = save
    self.requestedAt = requestedAt
  }

  public var userInfo: [String: Any] {
    var info: [String: Any] = [
      Self.kindKey: recordingStart == nil ? Self.kind : Self.identifiedKind, Self.saveKey: save,
      Self.requestedAtKey: requestedAt.timeIntervalSince1970,
    ]
    if let recordingID { info[Self.identifierKey] = recordingID.uuidString }
    if let recordingStart { info[Self.recordingStartKey] = recordingStart.timeIntervalSince1970 }
    return info
  }

  /// Nil for any other message, or one that doesn't say whether to save.
  public init?(userInfo: [String: Any]) {
    guard let kind = userInfo[Self.kindKey] as? String,
      kind == Self.kind || kind == Self.identifiedKind,
      let save = userInfo[Self.saveKey] as? Bool,
      let seconds = userInfo[Self.requestedAtKey] as? Double, seconds.isFinite
    else { return nil }
    let identifier = (userInfo[Self.identifierKey] as? String).flatMap(UUID.init(uuidString:))
    guard userInfo[Self.identifierKey] == nil || identifier != nil else { return nil }
    let recordingStart: Date?
    if kind == Self.identifiedKind {
      // Older Watch versions must ignore this kind. They could otherwise use
      // the request time to end a different recording when one UUID is absent.
      guard let start = userInfo[Self.recordingStartKey] as? Double, start.isFinite else { return nil }
      recordingStart = Date(timeIntervalSince1970: start)
    } else {
      recordingStart = nil
    }
    self.init(
      recordingID: identifier, recordingStart: recordingStart, save: save,
      requestedAt: Date(timeIntervalSince1970: seconds))
  }

  /// Whether this request is for the recording the Watch has now, which has
  /// `recordingID` (nil when a relaunch restored it without one) and started
  /// at `startedAt`. A known target needs a positive UUID or start match.
  public func isFor(recordingID own: UUID?, startedAt: Date) -> Bool {
    if recordingID != nil || recordingStart != nil {
      return matchesRecording(recordingID: own, startedAt: startedAt)
    }
    return requestedAt.timeIntervalSince(startedAt) >= -Self.clockTolerance
  }

  /// A stopped recording needs positive identification before an end may settle it.
  public func matchesRecording(recordingID own: UUID?, startedAt: Date?) -> Bool {
    if let recordingID, let own { return recordingID == own }
    guard let recordingStart, let startedAt else { return false }
    return sameWatchStart(recordingStart, startedAt)
  }

  /// What the Watch answers to a `sendMessage` request.
  public enum Reply: String, Sendable {
    /// The recording is ending now or already was: nothing more to send.
    case accepted
    /// The Watch records something else, so this request names nothing here.
    case notThisRecording
    /// The Watch has no recording open.
    case nothingRecording
    /// The recording is still starting, restoring, or waiting for the discard to settle.
    case held
    /// A Discard arrived while the Watch was already saving to Health. The
    /// recording has no terminal outcome yet.
    case alreadySaving
  }

  public static let replyKey = "formaReply"
  static let endedIdentifierKey = "endedRecordingID"
  static let endedDiscardedKey = "endedDiscarded"
  fileprivate static let confirmedDispositionKey = "confirmedDisposition"

  /// `endedRecording`: the recording the Watch ended last, and whether it
  /// threw it away, so a request for a recording that is already over can be
  /// settled by the iPhone instead of staying owed.
  public static func replyInfo(
    _ reply: Reply, endedRecording: UUID? = nil, endedDiscarded: Bool? = nil,
    confirmedDisposition: Bool = false
  ) -> [String: Any] {
    var info: [String: Any] = [replyKey: reply.rawValue]
    if let endedRecording, let endedDiscarded {
      info[endedIdentifierKey] = endedRecording.uuidString
      info[endedDiscardedKey] = endedDiscarded
      if confirmedDisposition { info[confirmedDispositionKey] = true }
    }
    return info
  }

  /// The recording the Watch last ended, from a reply that says so.
  public static func endedRecording(from info: [String: Any]) -> (
    id: UUID, discarded: Bool, confirmedDisposition: Bool
  )? {
    guard let id = (info[endedIdentifierKey] as? String).flatMap(UUID.init(uuidString:)),
      let discarded = info[endedDiscardedKey] as? Bool
    else { return nil }
    return (id, discarded, info[confirmedDispositionKey] as? Bool == true)
  }

  public static func reply(from info: [String: Any]) -> Reply? {
    (info[replyKey] as? String).flatMap(Reply.init(rawValue:))
  }
}

/// End requests can reach the Watch before HealthKit restores the recording's
/// identity. Keep distinct candidates until the Watch can match them.
public struct WatchPendingEndRequests: Sendable {
  private static let limit = 8
  private var requests: [WatchEndRequest] = []

  public init() {}

  public mutating func hold(_ request: WatchEndRequest) {
    if let index = requests.firstIndex(where: { current in
      // A start-only directive must remain available if a UUID-and-start directive conflicts
      // with the recording's restored UUID.
      if current.recordingID != nil || request.recordingID != nil {
        return current.recordingID == request.recordingID
          && (current.recordingStart == nil || request.recordingStart == nil
            || current.recordingStart == request.recordingStart)
      }
      if let start = current.recordingStart, let other = request.recordingStart {
        return start == other
      }
      return current.recordingID == nil && request.recordingID == nil
        && current.recordingStart == nil && request.recordingStart == nil
        && current.requestedAt == request.requestedAt
    }) {
      // A later Finish for the same recording cannot override a Discard.
      let current = requests[index]
      requests[index] = WatchEndRequest(
        recordingID: current.recordingID ?? request.recordingID,
        recordingStart: current.recordingStart ?? request.recordingStart,
        save: current.save && request.save, requestedAt: min(current.requestedAt, request.requestedAt))
      return
    }
    requests.append(request)
    if requests.count > Self.limit {
      requests.remove(at: requests.firstIndex(where: \.save) ?? 0)
    }
  }

  public mutating func take(
    recordingID: UUID?, startedAt: Date?, requiresPositiveIdentity: Bool = false
  ) -> WatchEndRequest? {
    defer { requests.removeAll() }
    let matches = requests.filter { request in
      if !requiresPositiveIdentity, let startedAt {
        return request.isFor(recordingID: recordingID, startedAt: startedAt)
      }
      return request.matchesRecording(recordingID: recordingID, startedAt: startedAt)
    }
    return matches.first(where: { !$0.save }) ?? matches.first
  }
}

private func sameWatchStart(_ first: Date, _ second: Date) -> Bool {
  abs(first.timeIntervalSince(second)) <= 1
}

/// The Watch's confirmed choice to discard. HealthKit can restore a stopped
/// session without preserving the choice that stopped it.
public struct WatchDiscardIntent: Codable, Equatable, Sendable {
  public let recordingID: UUID?
  public let startedAt: Date
  public let fromPhone: Bool

  public init(recordingID: UUID?, startedAt: Date, fromPhone: Bool) {
    self.recordingID = recordingID
    self.startedAt = startedAt
    self.fromPhone = fromPhone
  }

  public func isFor(recordingID own: UUID?, startedAt start: Date?) -> Bool {
    if let recordingID, let own { return recordingID == own }
    guard let start else { return false }
    return sameWatchStart(startedAt, start)
  }
}

public struct WatchDiscardIntentStore: Sendable {
  private let url: URL

  public init(url: URL) { self.url = url }

  /// Write before stopping the workout. A crash leaves either the previous
  /// recording's intent or the complete intent for this one.
  public func save(_ intent: WatchDiscardIntent) throws {
    let directory = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true)
    #if os(watchOS)
      // The folder inherits backup exclusion across atomic replacement of the intent.
      var localOnly = directory
      var resourceValues = URLResourceValues()
      resourceValues.isExcludedFromBackup = true
      try localOnly.setResourceValues(resourceValues)
      try JSONEncoder().encode(intent).write(
        to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    #else
    try JSONEncoder().encode(intent).write(to: url, options: .atomic)
    #endif
  }

  public func load() throws -> WatchDiscardIntent? {
    do {
      return try JSONDecoder().decode(WatchDiscardIntent.self, from: Data(contentsOf: url))
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return nil
    }
  }

  public func clear() throws {
    do {
      try FileManager.default.removeItem(at: url)
    } catch let error as CocoaError where error.code == .fileNoSuchFile {
      return
    }
  }
}

/// The Watch's note that a recording ended, sent with `transferUserInfo` for
/// every end (saved or discarded, from either device), so an iPhone whose
/// mirrored session had gone away still learns of it, even when the iPhone
/// app was suspended or relaunched: WatchConnectivity queues it and delivers
/// it when the iPhone app next runs. It is what lets the iPhone finish the
/// FORMA workout when the person ended the Watch recording, and settle an end
/// it asked for that the mirrored session never confirmed.
///
/// It names the recording, says whether it was discarded, and, only for a
/// recording that was not discarded, carries the summary numbers the iPhone
/// stores with the finished workout (the same ones the mirrored session's
/// final reading carries). A discarded recording carries none.
///
/// Compiled into the Watch app as well: keep it Foundation-only.
public struct WatchEndedNotice: Equatable, Sendable {
  public static let kindKey = "formaNotice"
  public static let kind = "recordingEnded"
  static let identifierKey = "recordingID"
  static let startKey = "recordingStart"
  static let discardedKey = "discarded"
  static let elapsedKey = "elapsed"
  static let averageKey = "averageHeartRate"
  static let maximumKey = "maxHeartRate"
  static let energyKey = "activeEnergy"

  public let recordingID: UUID?
  /// Seconds since 1970 on the Watch's clock. Sent with the identifier too, so
  /// an owed end that never learned its recording's identifier can still be
  /// matched to the recording that was running when it was asked.
  public let start: Date?
  public let discarded: Bool
  /// Older Watches sent a discard notice when a discard failed. A confirmed
  /// disposition says the Watch finished the HealthKit save or discard.
  public let confirmedDisposition: Bool
  public let elapsed: TimeInterval?
  public let averageHeartRate: Double?
  public let maxHeartRate: Double?
  public let activeEnergy: Double?

  /// Nil when nothing names the recording. The numbers are dropped for a
  /// discarded recording and when they are not finite.
  public init?(
    recordingID: UUID?, start: Date?, discarded: Bool, elapsed: TimeInterval? = nil,
    averageHeartRate: Double? = nil, maxHeartRate: Double? = nil, activeEnergy: Double? = nil,
    confirmedDisposition: Bool = false
  ) {
    guard recordingID != nil || start != nil else { return nil }
    func finite(_ value: Double?) -> Double? {
      guard !discarded, let value, value.isFinite else { return nil }
      return value
    }
    self.recordingID = recordingID
    self.start = start
    self.discarded = discarded
    self.confirmedDisposition = confirmedDisposition
    self.elapsed = finite(elapsed)
    self.averageHeartRate = finite(averageHeartRate)
    self.maxHeartRate = finite(maxHeartRate)
    self.activeEnergy = finite(activeEnergy)
  }

  public var userInfo: [String: Any] {
    var info: [String: Any] = [Self.kindKey: Self.kind, Self.discardedKey: discarded]
    if let recordingID { info[Self.identifierKey] = recordingID.uuidString }
    if let start { info[Self.startKey] = start.timeIntervalSince1970 }
    if let elapsed { info[Self.elapsedKey] = elapsed }
    if let averageHeartRate { info[Self.averageKey] = averageHeartRate }
    if let maxHeartRate { info[Self.maximumKey] = maxHeartRate }
    if let activeEnergy { info[Self.energyKey] = activeEnergy }
    if confirmedDisposition { info[WatchEndRequest.confirmedDispositionKey] = true }
    return info
  }

  /// Nil for any other user info, a notice that names no recording, or one
  /// that doesn't say whether the recording was discarded: it is never
  /// guessed, because a guess could finish a workout for a discarded one.
  public init?(userInfo: [String: Any]) {
    guard userInfo[Self.kindKey] as? String == Self.kind,
      let discarded = userInfo[Self.discardedKey] as? Bool
    else { return nil }
    let identifier = (userInfo[Self.identifierKey] as? String).flatMap(UUID.init(uuidString:))
    let seconds = (userInfo[Self.startKey] as? Double).flatMap { $0.isFinite ? $0 : nil }
    self.init(
      recordingID: identifier, start: seconds.map(Date.init(timeIntervalSince1970:)),
      discarded: discarded, elapsed: userInfo[Self.elapsedKey] as? Double,
      averageHeartRate: userInfo[Self.averageKey] as? Double,
      maxHeartRate: userInfo[Self.maximumKey] as? Double,
      activeEnergy: userInfo[Self.energyKey] as? Double,
      confirmedDisposition: userInfo[WatchEndRequest.confirmedDispositionKey] as? Bool == true)
  }
}

/// What the iPhone's set messages to the Watch are ordered by. Every message
/// carries the moment the iPhone described the workout; the newest one wins on
/// the Watch, so a send that arrives late (after the iPhone app was suspended,
/// or behind a retry) can never put an older set or rest back on screen. The
/// iPhone makes each moment later than the last (`WatchSetClock`), so no two
/// messages tie.
public struct WatchSetOrdering: Equatable, Sendable {
  public private(set) var newest: Date?

  public init() {}

  /// Whether a message sent at `sentAt` is the newest so far; remembers it if so.
  public mutating func accept(_ sentAt: Date) -> Bool {
    if let newest, sentAt < newest { return false }
    newest = sentAt
    return true
  }

  /// A new recording starts afresh: nothing of the last one orders it.
  public mutating func reset() { newest = nil }
}

/// The iPhone's side of `WatchSetOrdering`: a moment for each set message that
/// is later than the one before, even when the clock hasn't moved on or was
/// set back a little.
public struct WatchSetClock: Equatable, Sendable {
  public private(set) var last: Date?

  public init() {}

  public mutating func next(at now: Date) -> Date {
    var moment = now
    if let last, moment <= last { moment = last.addingTimeInterval(0.001) }
    last = moment
    return moment
  }
}

/// Whether the Watch's sets page may be out of date. The Watch asks the iPhone
/// for the workout's state while its screen is on, and the iPhone answers each
/// time; an answer that doesn't come means the page may be behind.
public struct WatchSetFreshness: Equatable, Sendable {
  /// Two asked-for answers missed, with room to spare.
  public static let staleAfter: TimeInterval = 75

  public private(set) var heardAt: Date?
  /// When the Watch first started waiting for an answer it hasn't had.
  public private(set) var askedAt: Date?

  public init() {}

  /// A set message from the iPhone arrived.
  public mutating func heard(at date: Date) {
    heardAt = date
    askedAt = nil
  }

  /// The Watch asked the iPhone for the workout's state.
  public mutating func asked(at date: Date) {
    if askedAt == nil { askedAt = date }
  }

  public mutating func reset() {
    heardAt = nil
    askedAt = nil
  }

  /// Stale once an ask has gone unanswered for `staleAfter` seconds.
  public func isStale(at date: Date) -> Bool {
    guard let askedAt else { return false }
    return date.timeIntervalSince(askedAt) >= Self.staleAfter
  }
}
