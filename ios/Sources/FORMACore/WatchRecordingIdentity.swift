import Foundation

/// Start dates within a second are one recording: both come from the Watch's
/// own clock (the date it passed to HealthKit), so only rounding separates them.
/// An unknown start never matches anything.
public enum WatchRecordingIdentity {
  public static let tolerance: TimeInterval = 1

  public static func matches(_ first: Date?, _ second: Date?) -> Bool {
    guard let first, let second else { return false }
    return abs(first.timeIntervalSince(second)) <= tolerance
  }
}

/// Which Apple Watch recording something belongs to, as the Watch itself says.
/// The Watch makes a random identifier when a recording starts and sends it,
/// with the start date it gave HealthKit, in every snapshot. Neither comes from
/// this iPhone's clock or its mirrored copy of the session, so two keys agree
/// only when the Watch said they are one recording (review RN2-01).
///
/// `id` is nil for snapshots from a Watch build that predates it, and for a
/// recording the Watch restored without one; the start date then decides.
public struct WatchRecordingKey: Codable, Equatable, Sendable {
  public var id: UUID?
  public var start: Date?

  public init(id: UUID? = nil, start: Date? = nil) {
    self.id = id
    self.start = start
  }

  /// Nothing is known about which recording this is.
  public static let unknown = WatchRecordingKey()

  public var isKnown: Bool { id != nil || start != nil }

  public enum Relation: Equatable, Sendable { case same, different, unknown }

  /// Identifiers decide when both sides have one; otherwise the two starts do.
  public func relation(to other: WatchRecordingKey) -> Relation {
    if let id, let otherID = other.id { return id == otherID ? .same : .different }
    guard let start, let otherStart = other.start else { return .unknown }
    return WatchRecordingIdentity.matches(start, otherStart) ? .same : .different
  }

  /// Whether `other` started after this recording; nil when either start is unknown.
  public func isFollowed(by other: WatchRecordingKey) -> Bool? {
    guard let start, let otherStart = other.start else { return nil }
    return otherStart.timeIntervalSince(start) > WatchRecordingIdentity.tolerance
  }
}

/// A Finish (save) or Discard the Watch didn't get, tied to the recording it
/// was meant for. Only that recording may ever receive it: a later recording
/// must never be ended, or thrown away, by an old request. Kept in the app's
/// defaults, so it outlives the app being terminated (review RN2-02).
public struct PendingWatchEnd: Codable, Equatable, Sendable {
  public var recording: WatchRecordingKey
  public var save: Bool
  /// When the person asked, on this iPhone's clock. Used only when the
  /// recording was never identified (see `isOwed(by:)`).
  public var requestedAt: Date

  public init(recording: WatchRecordingKey, save: Bool, requestedAt: Date) {
    self.recording = recording
    self.save = save
    self.requestedAt = requestedAt
  }

  /// Whether `other` is the recording this end is owed to; nil when that
  /// can't be told. When this end doesn't know its own recording (asked for
  /// before the Watch said which one it was, or a marker from an earlier
  /// build), the recording that was already running when the person asked is
  /// it, because a Watch records one workout at a time. A recording that
  /// started after the request can't be it.
  public func isOwed(by other: WatchRecordingKey) -> Bool? {
    switch recording.relation(to: other) {
    case .same: return true
    case .different: return false
    case .unknown:
      guard !recording.isKnown, let otherStart = other.start else { return nil }
      return otherStart <= requestedAt
    }
  }

  public enum Decision: Equatable, Sendable {
    /// The owed recording is live again: send it its own end now.
    case resend
    /// The owed recording has ended on the Watch: nothing can be sent any more.
    case over
    /// Which recording this is can't be told yet: never send; keep it.
    case wait
  }

  /// A live recording told this iPhone which one it is.
  public func onLive(_ live: WatchRecordingKey) -> Decision {
    switch isOwed(by: live) {
    case true?: .resend
    // A Watch records one workout at a time, so the owed one has ended.
    case false?: .over
    case nil: .wait
    }
  }

  /// A recording reported its end.
  public func onEnded(_ ended: WatchRecordingKey) -> Decision {
    switch isOwed(by: ended) {
    case true?: return .over
    case false?:
      // A later recording ended, so the owed one ended before it. A late
      // report from an earlier recording says nothing about the owed one.
      let later = recording.isFollowed(by: ended) ?? ended.start.map { $0 > requestedAt } ?? false
      return later ? .over : .wait
    case nil: return .wait
    }
  }
}

/// The finished FORMA workout a Watch recording's final reading belongs to,
/// and in whose store it is. The reading is stored only on that workout, and
/// only when it came from that recording.
public struct WatchSummaryTarget: Equatable, Sendable {
  public var sessionID: String
  public var owner: String
  /// The recording the workout was logged alongside, when it was known at Finish.
  public var recording: WatchRecordingKey
  /// The mirrored session this iPhone finished the workout alongside (a token
  /// it gives each session it follows), for a recording the Watch hadn't
  /// identified yet. Its final reading is this workout's.
  public var instance: UUID?

  public init(sessionID: String, owner: String, recording: WatchRecordingKey, instance: UUID?) {
    self.sessionID = sessionID
    self.owner = owner
    self.recording = recording
    self.instance = instance
  }

  public enum Outcome: Equatable, Sendable {
    /// This workout's own reading: store it.
    case store
    /// Another recording's reading; this workout's may still come.
    case ignore
    /// A later recording ended, so this workout's reading is not coming.
    case superseded
  }

  /// What to do with the final reading of `ended`, delivered by `instance`.
  public func outcome(for ended: WatchRecordingKey, instance: UUID?) -> Outcome {
    switch recording.relation(to: ended) {
    case .same: return .store
    case .different: return recording.isFollowed(by: ended) == true ? .superseded : .ignore
    case .unknown:
      if let instance, self.instance == instance { return .store }
      return .ignore
    }
  }
}

/// A Finish or Discard the Watch didn't get, as kept between launches, and
/// whether the person has read the alert about it. It is still sent.
public struct OwedWatchEnd: Codable, Equatable, Sendable {
  public var pending: PendingWatchEnd
  public var acknowledged: Bool

  public init(pending: PendingWatchEnd, acknowledged: Bool) {
    self.pending = pending
    self.acknowledged = acknowledged
  }
}

/// What the app keeps about the Watch between launches, in one defaults value:
/// which active FORMA workout the Watch was recording and which recording that
/// is, the Finish or Discard requests the Watch never got, and whether a
/// report that a Discard never arrived is still unread.
///
/// Written as JSON. An earlier build wrote `<session ID>` or
/// `<session ID>\n<start, seconds since 1970>`, and the first JSON form held
/// one end as `unsentEnd`; all still read. Each field decodes on its own, so
/// one unreadable field never loses the rest (review RN3-06).
public struct WatchRecordingRecord: Codable, Equatable, Sendable {
  public var session: String?
  public var recording: WatchRecordingKey?
  /// The single end the first JSON form kept. Read, never written.
  public var unsentEnd: PendingWatchEnd?
  public var unsentEndAcknowledged: Bool?
  public var owedEnds: [OwedWatchEnd]?
  /// A Discard that never reached its recording was reported, and the person
  /// hasn't read it yet (review RN3-04).
  public var discardReportUnread: Bool?
  /// The Watch said this recording (the workout's) ended, and whether it was
  /// discarded. Kept so a relaunch before the workout was finished still
  /// knows the Watch has nothing left to be asked, and can finish the workout
  /// the person ended on the Watch. The recording only: never a measurement.
  public var endedRecording: WatchRecordingKey?
  public var endedDiscarded: Bool?
  /// The app has dealt with that end (finished the workout, or left it open
  /// with a note because it had no sets or the recording was discarded), so
  /// a later launch must not act on it again, whatever the person has logged
  /// since.
  public var endedHandled: Bool?

  public init(
    session: String? = nil, recording: WatchRecordingKey? = nil, ends: [OwedWatchEnd] = [],
    discardReportUnread: Bool = false, endedRecording: WatchRecordingKey? = nil,
    endedDiscarded: Bool? = nil, endedHandled: Bool? = nil
  ) {
    self.session = session
    self.recording = recording
    self.ends = ends
    self.discardReportUnread = discardReportUnread ? true : nil
    self.endedRecording = endedRecording
    self.endedDiscarded = endedDiscarded
    self.endedHandled = endedHandled
  }

  enum CodingKeys: String, CodingKey {
    case session, recording, unsentEnd, unsentEndAcknowledged, owedEnds, discardReportUnread
    case endedRecording, endedDiscarded, endedHandled
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    session = try? container.decodeIfPresent(String.self, forKey: .session)
    recording = try? container.decodeIfPresent(WatchRecordingKey.self, forKey: .recording)
    unsentEnd = try? container.decodeIfPresent(PendingWatchEnd.self, forKey: .unsentEnd)
    unsentEndAcknowledged = try? container.decodeIfPresent(
      Bool.self, forKey: .unsentEndAcknowledged)
    owedEnds = (try? container.decodeIfPresent([Lenient<OwedWatchEnd>].self, forKey: .owedEnds))
      .map { $0.compactMap(\.value) }
    discardReportUnread = try? container.decodeIfPresent(Bool.self, forKey: .discardReportUnread)
    endedRecording = try? container.decodeIfPresent(WatchRecordingKey.self, forKey: .endedRecording)
    endedDiscarded = try? container.decodeIfPresent(Bool.self, forKey: .endedDiscarded)
    endedHandled = try? container.decodeIfPresent(Bool.self, forKey: .endedHandled)
  }

  /// One element that may not decode, without losing the others.
  private struct Lenient<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
  }

  /// The ends the Watch never got, oldest first, from either JSON form.
  public var ends: [OwedWatchEnd] {
    get {
      owedEnds
        ?? unsentEnd.map { [OwedWatchEnd(pending: $0, acknowledged: unsentEndAcknowledged ?? false)] }
        ?? []
    }
    set {
      owedEnds = newValue.isEmpty ? nil : newValue
      unsentEnd = nil
      unsentEndAcknowledged = nil
    }
  }

  public var isEmpty: Bool { session == nil && ends.isEmpty && discardReportUnread != true }

  /// Reads a stored value in any format FORMA has written; nil when unreadable.
  public init?(stored value: String) {
    if value.hasPrefix("{") {
      guard let data = value.data(using: .utf8),
        let record = try? JSONDecoder().decode(Self.self, from: data)
      else { return nil }
      self = record
      return
    }
    let fields = value.split(separator: "\n", maxSplits: 1).map(String.init)
    guard let id = fields.first, !id.isEmpty else { return nil }
    let start = fields.count > 1 ? Double(fields[1]).map(Date.init(timeIntervalSince1970:)) : nil
    self.init(session: id, recording: start.map { WatchRecordingKey(start: $0) })
  }

  /// The value to store, or nil when there is nothing to keep. Kept minimal
  /// (legal review RL2-02): the app's defaults are in device backups, so a
  /// recording is kept by the Watch's random identifier alone, and its start
  /// time only when the Watch gave it no identifier (an older Watch build).
  /// No measurement is ever kept here.
  public func stored() -> String? {
    guard !isEmpty else { return nil }
    var kept = self
    kept.recording = recording.map(Self.minimal)
    kept.endedRecording = endedRecording.map(Self.minimal)
    kept.ends = ends.map { end in
      var end = end
      end.pending.recording = Self.minimal(end.pending.recording)
      return end
    }
    if discardReportUnread != true { kept.discardReportUnread = nil }
    guard let data = try? JSONEncoder().encode(kept) else { return nil }
    return String(decoding: data, as: UTF8.self)
  }

  static func minimal(_ recording: WatchRecordingKey) -> WatchRecordingKey {
    recording.id == nil ? recording : WatchRecordingKey(id: recording.id)
  }
}
