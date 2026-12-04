import Foundation

/// Which set the Watch is showing, exactly: the FORMA workout, the exercise
/// entry, the set's position in it, and a token of that set's state when the
/// iPhone described it. The iPhone ticks a set from the Watch only when all
/// four still match, so a second tap, a set already ticked on the iPhone, or a
/// target edited since is ignored rather than ticking the wrong set.
public struct WatchSetIdentity: Codable, Hashable, Sendable {
  public var sessionID: String
  public var entryID: String
  /// Zero-based position of the set in its exercise.
  public var setIndex: Int
  /// A digest of the set as the iPhone saw it (`WatchSetIdentity.token`).
  public var token: String

  public init(sessionID: String, entryID: String, setIndex: Int, token: String) {
    self.sessionID = sessionID
    self.entryID = entryID
    self.setIndex = setIndex
    self.token = token
  }

  var isValid: Bool {
    WatchSetLimits.fits(sessionID, WatchSetLimits.identifier)
      && WatchSetLimits.fits(entryID, WatchSetLimits.identifier)
      && (0..<WatchSetLimits.sets).contains(setIndex)
      && WatchSetLimits.fits(token, WatchSetLimits.token)
  }

  /// FNV-1a (64 bit) over `parts`. Stable across launches and devices,
  /// unlike `Hasher`, so a token made before a relaunch still compares.
  public static func token(_ parts: [String]) -> String {
    var hash: UInt64 = 0xcbf2_9ce4_8422_2325
    for byte in parts.joined(separator: "\u{1F}").utf8 {
      hash ^= UInt64(byte)
      hash &*= 0x0000_0100_0000_01B3
    }
    let hex = String(hash, radix: 16)
    return String(repeating: "0", count: 16 - hex.count) + hex
  }
}

/// The set the Watch offers to complete, as the iPhone describes it.
public struct WatchPendingSet: Codable, Equatable, Sendable {
  public var identity: WatchSetIdentity
  /// One-based: "Set `number` of `count`".
  public var number: Int
  public var count: Int
  /// The target in the exercise's own measure, as the iPhone writes it in
  /// history ("60 kg × 8 reps", "45 sec", "400 m"), so the Watch never has to
  /// know an exercise's metric.
  public var target: String
  /// The same in words, for VoiceOver ("60 kilograms, 8 reps").
  public var spokenTarget: String

  public init(
    identity: WatchSetIdentity, number: Int, count: Int, target: String, spokenTarget: String
  ) {
    self.identity = identity
    self.number = number
    self.count = count
    self.target = target
    self.spokenTarget = spokenTarget
  }

  var isValid: Bool {
    identity.isValid && (1...WatchSetLimits.sets).contains(count) && (1...count).contains(number)
      && WatchSetLimits.fits(target, WatchSetLimits.text)
      && WatchSetLimits.fits(spokenTarget, WatchSetLimits.text)
  }
}

/// The rest on the iPhone. A running rest is a deadline, so the Watch counts
/// it down on its own clock and nothing is sent while it runs.
public struct WatchRest: Codable, Equatable, Sendable {
  /// When a running rest ends. Nil while it is paused.
  public var endsAt: Date?
  /// Seconds left on a paused rest.
  public var pausedSeconds: Int?
  /// The span the countdown is measured against: the programmed rest, or the
  /// time left when it was extended past that.
  public var totalSeconds: Int
  /// The iPhone workspace snapshot that offered this rest. Old iPhones omit it.
  /// A fixed width preserves the iPhone revision on arm64_32 Watch targets.
  public var skipRevision: Int64?

  public init(endsAt: Date?, pausedSeconds: Int?, totalSeconds: Int, skipRevision: Int64? = nil) {
    self.endsAt = endsAt
    self.pausedSeconds = pausedSeconds
    self.totalSeconds = totalSeconds
    self.skipRevision = skipRevision
  }

  var isValid: Bool {
    (endsAt != nil) != (pausedSeconds != nil)
      && (endsAt.map { $0.timeIntervalSince1970.isFinite } ?? true)
      && (pausedSeconds.map { (1...WatchSetLimits.restSeconds).contains($0) } ?? true)
      && (1...WatchSetLimits.restSeconds).contains(totalSeconds)
      && (skipRevision.map(WatchSetLimits.revision.contains) ?? true)
  }
}

/// iPhone to Watch: where the FORMA workout the Watch is recording alongside
/// stands. Exercise and target only: no notes, no Health data, no history.
public struct WatchSetProgress: Codable, Equatable, Sendable {
  public var sessionID: String
  /// When the iPhone described it. The newest wins on the Watch: two sends
  /// can arrive out of order.
  public var sentAt: Date
  /// The exercise the workout is on (the one the iPhone opens on).
  public var exercise: String
  /// Nil once every set is ticked: the person finishes on the iPhone.
  public var set: WatchPendingSet?
  /// Nil when no rest is running or paused.
  public var rest: WatchRest?
  /// Why the iPhone can't log a set right now, or nil when it can. The
  /// Watch disables Complete and says why instead of sending a tap that
  /// can't be saved (the iPhone's training data is locked while it is).
  public var blocked: Blocked?

  public enum Blocked: String, Codable, Sendable {
    /// The iPhone is locked, so its protected training data can't be written.
    case iPhoneLocked
    /// The next set has a required measurement cleared in the synced workout.
    case incompleteMeasurements
  }

  public init(
    sessionID: String, sentAt: Date, exercise: String, set: WatchPendingSet?, rest: WatchRest?,
    blocked: Blocked? = nil
  ) {
    self.sessionID = sessionID
    self.sentAt = sentAt
    self.exercise = exercise
    self.set = set
    self.rest = rest
    self.blocked = blocked
  }

  /// Everything but `sentAt`: whether a new description says anything new.
  public func sameContent(as other: WatchSetProgress?) -> Bool {
    guard var other else { return false }
    other.sentAt = sentAt
    return other == self
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      sessionID: try c.decode(String.self, forKey: .sessionID),
      sentAt: try c.decode(Date.self, forKey: .sentAt),
      exercise: try c.decode(String.self, forKey: .exercise),
      set: try c.decodeIfPresent(WatchPendingSet.self, forKey: .set),
      rest: try c.decodeIfPresent(WatchRest.self, forKey: .rest),
      // A reason this build doesn't know still blocks: never offer a tap the
      // iPhone said it can't take.
      blocked: try c.decodeIfPresent(String.self, forKey: .blocked).map {
        Blocked(rawValue: $0) ?? .iPhoneLocked
      })
  }

  private enum CodingKeys: String, CodingKey {
    case sessionID, sentAt, exercise, set, rest, blocked
  }

  var isValid: Bool {
    WatchSetLimits.fits(sessionID, WatchSetLimits.identifier)
      && sentAt.timeIntervalSince1970.isFinite
      && WatchSetLimits.fits(exercise, WatchSetLimits.text)
      && (set.map { $0.isValid && $0.identity.sessionID == sessionID } ?? true)
      && (rest?.isValid ?? true)
  }
}

/// Set logging between the iPhone and the Watch, over the mirrored workout
/// session beside `WatchWorkoutMessage`. Its own versioned JSON shape,
/// `{"formaSet": 1, "kind": "...", ...}`, which `WatchWorkoutMessage` never
/// decodes (it has none of that enum's case keys), so a build that predates
/// it drops it, both ways. This build ignores a `kind` it doesn't know and
/// fields it doesn't know, so later builds can add both; a change that older
/// builds must not misread takes a new top-level key instead of `formaSet`.
///
/// Compiled into the Watch app as well (`project.yml`), which does not link
/// FORMACore: keep it Foundation-only.
public enum WatchSetMessage: Equatable, Sendable {
  /// iPhone to Watch: the workout's current set and rest.
  case progress(WatchSetProgress)
  /// iPhone to Watch: no FORMA workout follows this recording any more.
  case cleared(sentAt: Date)
  /// iPhone to Watch: it can't read its training yet (not unlocked since it
  /// restarted), so it can neither describe the workout nor log a set.
  case unavailable(sentAt: Date, reason: WatchSetProgress.Blocked)
  /// Watch to iPhone: tick exactly this set.
  case complete(WatchSetIdentity)
  /// iPhone to Watch: what became of `complete` for this set.
  case answer(WatchSetIdentity, WatchSetOutcome)
  /// Older Watches asked without identifying the rest. The phone just refreshes progress.
  case skipRest(sessionID: String)
  /// Watch to iPhone: end exactly the rest the iPhone offered.
  case skipRestAtRevision(sessionID: String, revision: Int64)
  /// Watch to iPhone: send the progress again (after a reconnect).
  case requestProgress

  public static let markerKey = "formaSet"
  public static let version = 1

  private struct Envelope: Codable {
    var formaSet: Int
    var kind: String
    var progress: WatchSetProgress?
    var identity: WatchSetIdentity?
    var sessionID: String?
    var revision: Int64?
    var sentAt: Date?
    var outcome: String?
    var reason: String?
  }

  public func encoded() throws -> Data {
    var envelope = Envelope(formaSet: Self.version, kind: "")
    switch self {
    case .progress(let progress):
      envelope.kind = "progress"
      envelope.progress = progress
    case .cleared(let sentAt):
      envelope.kind = "cleared"
      envelope.sentAt = sentAt
    case .unavailable(let sentAt, let reason):
      envelope.kind = "unavailable"
      envelope.sentAt = sentAt
      envelope.reason = reason.rawValue
    case .complete(let identity):
      envelope.kind = "complete"
      envelope.identity = identity
    case .answer(let identity, let outcome):
      envelope.kind = "answer"
      envelope.identity = identity
      envelope.outcome = outcome.rawValue
    case .skipRest(let sessionID):
      envelope.kind = "skipRest"
      envelope.sessionID = sessionID
    case .skipRestAtRevision(let sessionID, let revision):
      // An older phone must ignore this instead of applying it to any rest.
      envelope.kind = "skipRestAtRevision"
      envelope.sessionID = sessionID
      envelope.revision = revision
    case .requestProgress:
      envelope.kind = "requestProgress"
    }
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .secondsSince1970
    return try encoder.encode(envelope)
  }

  /// Nil for anything else (a `WatchWorkoutMessage`), an unknown kind, or a
  /// message that is malformed or out of bounds.
  public init?(data: Data) {
    guard data.count <= WatchSetLimits.messageBytes else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .secondsSince1970
    guard let envelope = try? decoder.decode(Envelope.self, from: data),
      envelope.formaSet >= 1
    else { return nil }
    switch envelope.kind {
    case "progress":
      guard let progress = envelope.progress, progress.isValid else { return nil }
      self = .progress(progress)
    case "cleared":
      guard let sentAt = envelope.sentAt, sentAt.timeIntervalSince1970.isFinite else { return nil }
      self = .cleared(sentAt: sentAt)
    case "unavailable":
      guard let sentAt = envelope.sentAt, sentAt.timeIntervalSince1970.isFinite else { return nil }
      // A reason this build doesn't know still means nothing can be logged.
      self = .unavailable(
        sentAt: sentAt,
        reason: envelope.reason.flatMap(WatchSetProgress.Blocked.init(rawValue:)) ?? .iPhoneLocked)
    case "complete":
      guard let identity = envelope.identity, identity.isValid else { return nil }
      self = .complete(identity)
    case "answer":
      guard let identity = envelope.identity, identity.isValid, let outcome = envelope.outcome
      else { return nil }
      // An outcome this build doesn't know is not a tick it can confirm.
      self = .answer(identity, WatchSetOutcome(rawValue: outcome) ?? .notSaved)
    case "skipRest":
      guard let id = envelope.sessionID, WatchSetLimits.fits(id, WatchSetLimits.identifier)
      else { return nil }
      self = .skipRest(sessionID: id)
    case "skipRestAtRevision":
      guard let id = envelope.sessionID, WatchSetLimits.fits(id, WatchSetLimits.identifier),
        let revision = envelope.revision, WatchSetLimits.revision.contains(revision)
      else { return nil }
      self = .skipRestAtRevision(sessionID: id, revision: revision)
    case "requestProgress":
      self = .requestProgress
    default:
      return nil
    }
  }
}

/// What the iPhone did with a Complete from the Watch.
public enum WatchSetOutcome: String, Codable, Sendable {
  /// Ticked and saved, through the same path as a tap on the iPhone.
  case logged
  /// That set was already ticked (an earlier tap whose answer was lost).
  case alreadyLogged
  /// The set changed on the iPhone first (ticked, edited or removed there,
  /// or the workout moved on): nothing was ticked.
  case changed
  /// The iPhone couldn't save it.
  case notSaved
  /// The iPhone is locked, so its training data can't be written.
  case locked
}

/// Bounds on what either side accepts, well above anything FORMA writes.
enum WatchSetLimits {
  static let messageBytes = 8_192
  static let identifier = 128
  static let token = 64
  static let text = 160
  static let sets = 1_000
  static let restSeconds = 3_600
  static let revision: ClosedRange<Int64> = 0...9_007_199_254_740_991

  static func fits(_ text: String, _ limit: Int) -> Bool {
    !text.isEmpty && text.utf8.count <= limit
  }
}
