import Foundation
import HealthKit
import Observation
import WatchConnectivity
import WatchKit
import os

/// Owns the HealthKit workout on the Watch. Pressing Start asks for Health
/// access, prepares the session while a 3-2-1 countdown runs, then begins
/// collection and mirrors the session to the iPhone, which logs the sets.
@MainActor @Observable
final class WorkoutManager {
  static let shared = WorkoutManager()

  enum Phase: Equatable {
    case idle
    case ready
    /// The session is prepared (sensors warming) while the countdown runs.
    case preparing
    case starting
    /// watchOS relaunched FORMA during a workout and the session is being reattached.
    case recovering
    /// HealthKit restored a stopped workout without a known disposition.
    case recoveredStopped
    case running
    case paused
    case ending
    case summary(WatchMetrics, saved: Bool)
    case failed(String)
  }

  private(set) var phase: Phase = .idle {
    didSet {
      guard oldValue != phase else { return }
      updateSetPoll()
    }
  }
  private(set) var routineName: String?
  /// Whole beats per minute and kilocalories as shown on screen. They change
  /// only when the rounded number does, so a view reading one re-renders when
  /// its own text changes, not on every HealthKit sample.
  private(set) var heartRate: Int?
  private(set) var activeEnergy: Int?
  /// The full snapshot, sent to the iPhone. Not observed: no view reads it.
  @ObservationIgnored private(set) var metrics: WatchMetrics?
  /// Whether the iPhone is following this workout, as far as the Watch can tell.
  private(set) var mirrorLink = WatchMirrorLink()
  var mirrored: Bool { mirrorLink.isMirrored }
  private(set) var reconnecting = false
  private(set) var savingRecording = false
  /// Health write access for workouts is off. Set when Start finds it denied or
  /// a save fails for that reason, so the Watch can say how to turn it back on.
  private(set) var healthAccessDenied = false
  /// Heart rate or energy can't be saved to Health: those rows say so instead
  /// of showing "--" forever.
  private(set) var heartRateOff = false
  private(set) var activeEnergyOff = false
  /// Reattaching to the running workout failed; the person can retry or dismiss.
  private(set) var recoveryFailed = false
  /// Notices to the iPhone (a discard, a recording that ended) waiting for
  /// WatchConnectivity to finish activating.
  @ObservationIgnored private var unsentNotices: [[String: Any]] = []
  /// The iPhone's end request arrived while the recording was still starting
  /// or being restored (a relaunch): applied once it is running.
  @ObservationIgnored private var pendingPhoneEnds = WatchPendingEndRequests()
  /// The recording this Watch ended last and whether it threw it away, so an
  /// end request that arrives after the fact can be answered with that.
  @ObservationIgnored private var lastEnded: (id: UUID, discarded: Bool)?
  /// The failed end was a Discard: the person is offered Discard again, never
  /// a save they didn't ask for (review R5-02).
  private(set) var failedDiscard = false
  var discardIntentSaveFailed = false
  /// The iPhone asked for the end (its Finish or Discard), so the FORMA workout
  /// is already finished there. Ending here leaves it for the iPhone to finish.
  private(set) var endedFromPhone = false

  /// Whether the workout being stopped will be saved, for the wording of the wait.
  var savingToHealth: Bool { saveWhenStopped }

  // Sets on the iPhone (see `WatchSetMessage`).

  /// Where the FORMA workout on the iPhone stands. Nil until the iPhone says,
  /// so with an iPhone build that doesn't send it the sets page never shows.
  private(set) var setProgress: WatchSetProgress?
  /// The iPhone can't read its training yet (not unlocked since it restarted).
  private(set) var setsUnavailable: WatchSetProgress.Blocked?
  /// The set Complete was sent for, until the iPhone answers or gives up.
  private(set) var completingSet: WatchSetIdentity?
  /// Why the last Complete or Skip didn't go through, in a sentence.
  private(set) var setNotice: String?
  /// Sets the iPhone confirmed ticked from this Watch: the success haptic's trigger.
  private(set) var confirmedSets = 0
  /// Rests that ran out while this recording was open: the cue's trigger.
  private(set) var restsEnded = 0
  /// The sets page may be behind the iPhone: it asked for the workout's state
  /// and got no answer for a while.
  private(set) var setsMayBeStale = false
  @ObservationIgnored private var setOrdering = WatchSetOrdering()
  @ObservationIgnored private var setFreshness = WatchSetFreshness()
  @ObservationIgnored private var screenOn = false
  @ObservationIgnored private var setPoll: Task<Void, Never>?
  @ObservationIgnored private var answerTimeout: Task<Void, Never>?
  @ObservationIgnored private var restAlarm: Task<Void, Never>?
  @ObservationIgnored private var armedRestEnd: Date?

  /// Complete can be offered: a set is waiting, the iPhone can save it and
  /// can hear this Watch, and no earlier tap is still unanswered. Never a tap
  /// held to send later.
  func canCompleteSet(_ identity: WatchSetIdentity) -> Bool {
    (phase == .running || phase == .paused) && mirrored && completingSet == nil
      && setProgress?.set?.identity == identity && setProgress?.blocked == nil
  }

  var hasRecordingToResolve: Bool {
    if phase == .recoveredStopped { return true }
    if case .failed = phase { return session != nil }
    return false
  }

  private let healthStore = HKHealthStore()
  private let discardIntent = WatchDiscardIntentStore(
    url: URL.applicationSupportDirectory.appendingPathComponent("discard-intent.json"))
  @ObservationIgnored private let bridge = WorkoutBridge()
  @ObservationIgnored private var session: HKWorkoutSession?
  @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
  @ObservationIgnored private var configuration = WatchWorkout.configuration()
  @ObservationIgnored private var saveWhenStopped = true
  @ObservationIgnored private var lastSent = Date.distantPast
  @ObservationIgnored private var lastSentKey: SentKey?
  @ObservationIgnored private var heartbeatTask: Task<Void, Never>?
  /// Ends a prepared session nobody started, so it never lingers.
  @ObservationIgnored private var preparedTimeout: Task<Void, Never>?
  /// Health access is being asked for; a second tap must not ask again.
  @ObservationIgnored private var authorizing = false
  /// Where HealthKit stopped the session, kept so a retried save ends the
  /// builder at the same moment.
  @ObservationIgnored private var stoppedAt: Date?
  @ObservationIgnored private var collectionEnded = false
  private enum FailedFinishCleanup: Equatable { case reportingFailure, thenDiscard }
  /// HealthKit returned a failure, but its final snapshot may still be in flight.
  @ObservationIgnored private var failedFinishCleanup: FailedFinishCleanup?
  /// The iPhone's routine offer was used (a workout started or ended after it
  /// was made), so an older application context must not offer it again.
  @ObservationIgnored private var offerConsumedAt: Date?

  private static let log = Logger(subsystem: "dev.raoufabedini.forma.watch", category: "workout")
  /// The longest silence between messages to the iPhone while nothing changes.
  /// The iPhone calls readings stale after three of these.
  private static let heartbeat: TimeInterval = 20
  /// The closest two ordinary snapshots may be. Each one is a radio send.
  private static let minimumSpacing: TimeInterval = 2
  /// How long a prepared session may wait for its countdown: the 3 s count
  /// with room to spare. A prepared session keeps the app and sensors awake.
  private static let preparedLimit: TimeInterval = 10
  /// How long a Complete waits for the iPhone's answer before the button
  /// comes back. A tap sent twice is harmless: the iPhone ticks a set once.
  private static let answerLimit: TimeInterval = 8

  /// What the iPhone shows; a message that changes none of it can wait.
  private struct SentKey: Equatable {
    var state: WatchMetrics.State
    var heartRate: Int?
    var activeEnergy: Int?

    /// Worth a send: the state changed, a reading appeared or went away, heart
    /// rate moved by 2 bpm or more, or energy by a whole kilocalorie.
    func differs(from old: SentKey?) -> Bool {
      guard let old else { return true }
      if state != old.state || (heartRate == nil) != (old.heartRate == nil)
        || activeEnergy != old.activeEnergy
      {
        return true
      }
      if let rate = heartRate, let previous = old.heartRate { return abs(rate - previous) >= 2 }
      return false
    }
  }

  private static let beatsPerMinute = HKUnit.count().unitDivided(by: .minute())
  private static let heartRateType = HKQuantityType(.heartRate)
  private static let activeEnergyType = HKQuantityType(.activeEnergyBurned)

  private init() {
    bridge.owner = self
    if WCSession.isSupported() {
      WCSession.default.delegate = bridge
      WCSession.default.activate()
    }
  }

  // MARK: - Starting

  /// The iPhone opened this app for a routine; wait for the Start button.
  func prepare(_ configuration: HKWorkoutConfiguration) {
    guard session == nil else { return }
    self.configuration = configuration
    routineName = pendingRoutineName(WCSession.default.receivedApplicationContext)
    phase = .ready
  }

  fileprivate func contextChanged(_ context: [String: Any]) {
    routineName = pendingRoutineName(context)
    // The iPhone started without the Watch: stop offering its routine.
    if phase == .ready, routineName == nil { phase = .idle }
  }

  /// The routine the iPhone is offering, unless it is old or a workout has
  /// started or ended since the offer was made.
  private func pendingRoutineName(_ context: [String: Any]) -> String? {
    guard let name = context[WatchWorkout.routineNameKey] as? String, !name.isEmpty,
      let requested = context[WatchWorkout.requestedAtKey] as? Double,
      Date.now.timeIntervalSince1970 - requested < 15 * 60,
      requested > (offerConsumedAt?.timeIntervalSince1970 ?? 0)
    else { return nil }
    return name
  }

  /// Start was pressed. Health access is asked for first, so the countdown
  /// never runs over a permission sheet; then the session is created and
  /// prepared, and the countdown on screen gives the sensors time to start.
  func requestStart() async {
    guard canStart, !authorizing else { return }
    authorizing = true
    defer { authorizing = false }
    healthAccessDenied = false
    do {
      try await healthStore.requestAuthorization(
        toShare: WatchWorkout.shareTypes, read: WatchWorkout.readTypes)
      // Declining does not throw, so ask HealthKit what was granted. Without
      // workout write access the recording could only fail at End.
      guard healthStore.authorizationStatus(for: HKObjectType.workoutType()) != .sharingDenied
      else {
        healthAccessDenied = true
        phase = .failed(Self.healthAccessMessage)
        return
      }
      heartRateOff = healthStore.authorizationStatus(for: Self.heartRateType) == .sharingDenied
      activeEnergyOff =
        healthStore.authorizationStatus(for: Self.activeEnergyType) == .sharingDenied
      // A recovered workout may have arrived while the sheet was open.
      guard canStart else { return }
      let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
      let builder = session.associatedWorkoutBuilder()
      builder.dataSource = HKLiveWorkoutDataSource(
        healthStore: healthStore, workoutConfiguration: configuration)
      session.delegate = bridge
      builder.delegate = bridge
      self.session = session
      self.builder = builder
      phase = .preparing
      session.prepare()
      expirePrepared()
    } catch {
      Self.log.error("Start failed: \(error.localizedDescription, privacy: .private)")
      healthAccessDenied = Self.isAccessDenied(error)
      phase = .failed(Self.message(for: error, doing: .start))
    }
  }

  /// The countdown reached zero, or was tapped to skip: start the prepared
  /// session and its collection now.
  func beginPrepared() async {
    guard phase == .preparing, let session, let builder else { return }
    preparedTimeout?.cancel()
    phase = .starting
    saveWhenStopped = true
    collectionEnded = false
    stoppedAt = nil
    let startDate = Date.now
    // Names this recording in every snapshot and end request, so the iPhone
    // never has to compare its clock with the Watch's to tell recordings apart.
    let recordingID = UUID()
    offerConsumedAt = startDate
    clearSets()
    do {
      session.startActivity(with: startDate)
      try await builder.beginCollection(at: startDate)
      await keep(recordingID, in: builder)
      metrics = WatchMetrics(
        state: .running, startedAt: startDate, elapsed: 0, recordingID: recordingID)
      lastSentKey = nil
      showMetrics()
      // HealthKit can report a failure while collection was starting; that
      // must stay on screen rather than be replaced by Running.
      guard phase == .starting, self.session === session else { return }
      phase = .running
      startHeartbeat()
      applyPendingPhoneEnd()
      await mirror(session)
    } catch {
      Self.log.error("Start failed: \(error.localizedDescription, privacy: .private)")
      guard self.session === session else { return }
      session.end()
      self.session = nil
      self.builder = nil
      healthAccessDenied = Self.isAccessDenied(error)
      phase = .failed(Self.message(for: error, doing: .start))
    }
  }

  /// The builder keeps the recording's identifier, so a relaunch that restores
  /// the session restores it too. HealthKit stores it on the saved workout as
  /// its external identifier: a random value that says nothing about the person.
  /// Best effort: without it, a restored recording is told apart by its start.
  private func keep(_ recordingID: UUID, in builder: HKLiveWorkoutBuilder) async {
    do {
      try await builder.addMetadata([HKMetadataKeyExternalUUID: recordingID.uuidString])
    } catch {
      Self.log.error("Recording identifier not kept: \(error.localizedDescription, privacy: .private)")
    }
  }

  /// The identifier `keep` stored with a restored recording, if it was kept.
  private static func recordingID(in builder: HKLiveWorkoutBuilder) -> UUID? {
    (builder.metadata[HKMetadataKeyExternalUUID] as? String).flatMap(UUID.init(uuidString:))
  }

  /// The latest sample or pause event a restored builder holds: a stop can't
  /// be earlier than this.
  private static func latestActivity(in builder: HKLiveWorkoutBuilder) -> Date? {
    let dates = [
      builder.statistics(for: heartRateType)?.endDate,
      builder.statistics(for: activeEnergyType)?.endDate,
      builder.workoutEvents.last?.dateInterval.end,
    ]
    return dates.compactMap { $0 }.max()
  }

  /// Nothing is open or starting, so Start may begin a new workout.
  private var canStart: Bool {
    session == nil && phase != .preparing && phase != .starting && phase != .recovering
  }

  /// A prepared session that never starts is ended, not left running.
  private func expirePrepared() {
    preparedTimeout?.cancel()
    preparedTimeout = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.preparedLimit))
      guard !Task.isCancelled, let self, self.phase == .preparing else { return }
      Self.log.notice("Prepared session expired before its countdown finished")
      self.endPrepared()
      self.phase = self.routineName == nil ? .idle : .ready
    }
  }

  /// End the prepared session before anything was collected. Nothing was
  /// recorded, so there is nothing to save or discard.
  private func endPrepared() {
    preparedTimeout?.cancel()
    preparedTimeout = nil
    session?.end()
    session = nil
    builder = nil
  }

  /// The Watch keeps recording if the iPhone can't follow; the sets can
  /// still be logged there once the workout is opened.
  private func mirror(_ session: HKWorkoutSession) async {
    guard self.session === session, !reconnecting else { return }
    reconnecting = true
    defer { reconnecting = false }
    do {
      try await session.startMirroringToCompanionDevice()
      guard self.session === session else { return }
      mirrorLink.mirroringStarted()
      send(force: true)
      // Ask where the iPhone's workout stands; an older iPhone ignores this.
      askForProgress()
    } catch {
      if self.session === session { mirrorLink.disconnected() }
    }
  }

  /// A failed mirror does not stop Health collection. Retry only on request,
  /// and keep a single attempt in flight rather than polling in the background.
  func reconnect() async {
    guard !mirrored, phase == .running || phase == .paused, let session else { return }
    await mirror(session)
  }

  /// The iPhone app became reachable again: try once to restore mirroring.
  fileprivate func reachabilityChanged(isReachable: Bool) {
    guard isReachable, phase == .running || phase == .paused else { return }
    if mirrored {
      // The iPhone app is awake again: it may have missed or lost an update.
      askForProgress()
    } else {
      Task { await reconnect() }
    }
  }

  /// Relaunch after a crash: reattach to the workout that is still running.
  func recover() async {
    guard canStart else { return }
    let before = phase
    phase = .recovering
    recoveryFailed = false
    do {
      guard let session = try await healthStore.recoverActiveWorkoutSession() else {
        pendingPhoneEnds = WatchPendingEndRequests()
        clearDiscardIntent()
        // Nothing was running: put back what the screen showed before.
        if case .failed = before {
          phase = routineName == nil ? .idle : .ready
        } else {
          phase = before
        }
        recoveryFailed = false
        return
      }
      let action = WatchRecovery.action(for: session.state)
      if action == .nothingToRecover {
        pendingPhoneEnds = WatchPendingEndRequests()
        clearDiscardIntent()
        // Already ended: nothing to reattach, save or end. Put back what the
        // screen showed before, as when nothing was running.
        if case .failed = before {
          phase = routineName == nil ? .idle : .ready
        } else {
          phase = before
        }
        return
      }
      let builder = session.associatedWorkoutBuilder()
      let recordedStart = builder.startDate ?? session.startDate
      let startedAt = recordedStart ?? .now
      let recordingID = Self.recordingID(in: builder)
      let persistedDiscard = try discardIntent.load().flatMap { intent in
        intent.isFor(recordingID: recordingID, startedAt: recordedStart) ? intent : nil
      }
      if builder.dataSource == nil {
        builder.dataSource = HKLiveWorkoutDataSource(
          healthStore: healthStore, workoutConfiguration: session.workoutConfiguration)
      }
      session.delegate = bridge
      builder.delegate = bridge
      self.session = session
      self.builder = builder
      clearSets()
      metrics = WatchMetrics(
        state: action == .paused ? .paused : .running,
        startedAt: startedAt, elapsed: builder.elapsedTime, recordingID: recordingID)
      collectionEnded = false
      stoppedAt = nil
      if action == .finishStopped {
        // Preserve the original stop instant and collection state for an explicit decision.
        // Being stopped alone cannot prove that the person chose Save before FORMA quit.
        let stop = WatchRecovery.stopDate(
          sessionEnd: session.endDate, collectionEnd: builder.endDate,
          collectionStart: builder.startDate, elapsed: builder.elapsedTime,
          latestActivity: Self.latestActivity(in: builder), now: .now)
        collectionEnded = builder.endDate != nil
        stoppedAt = stop
        metrics?.state = .ended
        let held = pendingPhoneEnds.take(
          recordingID: recordingID, startedAt: recordedStart, requiresPositiveIdentity: true)
        endedFromPhone = persistedDiscard?.fromPhone ?? (held != nil)
        saveWhenStopped = true
        guard persistedDiscard != nil || held != nil else {
          phase = .recoveredStopped
          return
        }
        if persistedDiscard != nil || held?.save == false {
          guard persistedDiscard != nil || keepDiscardIntent(fromPhone: true) else {
            failedDiscard = true
            phase = .failed(Self.discardFailedMessage)
            return
          }
          saveWhenStopped = false
        }
        phase = .ending
        await finish(at: stop, session: session)
        return
      }
      phase = action == .paused ? .paused : .running
      if let persistedDiscard {
        // Restored before HealthKit had acted on stop; the choice was already
        // written, so replay it without depending on another disk write.
        pendingPhoneEnds = WatchPendingEndRequests()
        stop(session, save: false, fromPhone: persistedDiscard.fromPhone)
        return
      }
      heartRateOff = healthStore.authorizationStatus(for: Self.heartRateType) == .sharingDenied
      activeEnergyOff =
        healthStore.authorizationStatus(for: Self.activeEnergyType) == .sharingDenied
      collected()
      startHeartbeat()
      // An end the iPhone asked for while this was restoring.
      applyPendingPhoneEnd()
      await mirror(session)
    } catch {
      Self.log.error("Recovery failed: \(error.localizedDescription, privacy: .private)")
      recoveryFailed = true
      phase = .failed(Self.message(for: error, doing: .restore))
    }
  }

  /// Give up on reattaching. The workout, if HealthKit still has one, is not
  /// touched; the person can start a new one.
  func dismissRecoveryFailure() {
    guard recoveryFailed else { return }
    recoveryFailed = false
    phase = routineName == nil ? .idle : .ready
  }

  /// Active time, excluding pauses, as HealthKit records it.
  func elapsed(at date: Date) -> TimeInterval {
    builder?.elapsedTime(at: date) ?? metrics?.elapsed ?? 0
  }

  // MARK: - Controls

  func pause() {
    guard phase == .running else { return }
    session?.pause()
  }

  func resume() {
    guard phase == .paused else { return }
    session?.resume()
  }

  /// Stop, wait for HealthKit to report stopped, then end collection, save
  /// (or discard) and end the session, in the order HealthKit requires.
  @discardableResult
  func end(save: Bool, fromPhone: Bool = false) -> Bool {
    guard let session, phase == .running || phase == .paused else { return false }
    guard save || keepDiscardIntent(fromPhone: fromPhone) else { return false }
    stop(session, save: save, fromPhone: fromPhone)
    return true
  }

  private func stop(_ session: HKWorkoutSession, save: Bool, fromPhone: Bool) {
    endedFromPhone = fromPhone
    saveWhenStopped = save
    phase = .ending
    heartbeatTask?.cancel()
    restAlarm?.cancel()
    session.stopActivity(with: .now)
  }

  private func keepDiscardIntent(fromPhone: Bool) -> Bool {
    guard let metrics else { return false }
    do {
      try discardIntent.save(
        WatchDiscardIntent(
          recordingID: metrics.recordingID, startedAt: metrics.startedAt, fromPhone: fromPhone))
      return true
    } catch {
      Self.log.error("Discard choice not kept: \(error.localizedDescription, privacy: .private)")
      discardIntentSaveFailed = true
      return false
    }
  }

  private func clearDiscardIntent() {
    do {
      try discardIntent.clear()
    } catch {
      Self.log.error("Discard choice not cleared: \(error.localizedDescription, privacy: .private)")
    }
  }

  /// Save a retained builder after a failed save or a recovery that needs a decision.
  @discardableResult
  func saveRetainedRecording(fromPhone: Bool = false) -> Bool {
    guard hasRecordingToResolve, !failedDiscard, !savingRecording, let session else {
      return false
    }
    if fromPhone { endedFromPhone = true }
    saveWhenStopped = true
    metrics?.discarded = nil
    phase = .ending
    switch session.state {
    case .running, .paused:
      // The session failed but never stopped: stop it, and `stateChanged` saves.
      session.stopActivity(with: .now)
    default:
      Task { await finish(at: stoppedAt ?? .now, session: session) }
    }
    return true
  }

  func dismissSummary() {
    phase = routineName == nil ? .idle : .ready
    metrics = nil
    showMetrics()
  }

  /// Only an explicit, confirmed discard may abandon a retained builder. A
  /// delegate error alone must never silently throw away unsaved Health data.
  func discardRetainedRecording() {
    guard hasRecordingToResolve, !savingRecording, let session, let builder else { return }
    failedDiscard = true
    guard keepDiscardIntent(fromPhone: endedFromPhone) else {
      phase = .failed(Self.discardFailedMessage)
      return
    }
    discardRetainedBuilder(builder, session: session)
  }

  private func discardRetainedBuilder(_ builder: HKLiveWorkoutBuilder, session: HKWorkoutSession) {
    // HealthKit discards the workout result; samples already added to Health
    // are retained by the system. This is not a deletion of Health history.
    builder.discardWorkout()
    session.end()
    if session.state == .ended { clearDiscardIntent() }
    metrics?.state = .ended
    metrics?.discarded = true
    // Best effort: the failed save already ended the session and sent its
    // final reading, so the iPhone may not hear this one. The notice below
    // is queued by WatchConnectivity and does reach it (review R5-01).
    send(force: true)
    announceDiscard(completed: true)
    failedDiscard = false
    heartbeatTask?.cancel()
    clearSets()
    self.session = nil
    self.builder = nil
    mirrorLink.disconnected()
    metrics = nil
    routineName = nil
    offerConsumedAt = .now
    healthAccessDenied = false
    showMetrics()
    phase = .idle
  }

  // MARK: - Wording

  private enum Action { case start, restore, save, discard, record }

  /// Tells the iPhone, on a channel that outlives the workout session, that
  /// this recording was discarded, so it keeps none of its numbers (review
  /// R5-01). Only the recording's identifier, or its start without one.
  private func announceDiscard(completed: Bool) {
    guard WCSession.isSupported(), let metrics else { return }
    if let notice = WatchDiscardNotice(recordingID: metrics.recordingID, start: metrics.startedAt) {
      sendNotice(notice.userInfo)
    }
    // A failure still requests removal of the iPhone's measurements. The
    // terminal notice and reply cache wait until HealthKit accepted the discard.
    guard completed else { return }
    if let id = metrics.recordingID { lastEnded = (id, true) }
    // The newer note, which the iPhone also uses to settle an end it asked
    // for and to know the recording is over. No numbers: it is discarded.
    if let ended = WatchEndedNotice(
      recordingID: metrics.recordingID, start: metrics.startedAt, discarded: true,
      confirmedDisposition: true)
    {
      sendNotice(ended.userInfo)
    }
  }

  /// Tells the iPhone, on the same queued channel, that this recording ended
  /// and was kept, with the numbers it stores with its workout. The iPhone
  /// finishes the FORMA workout from it when the person ended the recording
  /// here, even if its mirrored session had gone away.
  private func announceSaved() {
    guard WCSession.isSupported(), let metrics,
      let ended = WatchEndedNotice(
        recordingID: metrics.recordingID, start: metrics.startedAt, discarded: false,
        elapsed: metrics.elapsed, averageHeartRate: metrics.averageHeartRate,
        maxHeartRate: metrics.maxHeartRate, activeEnergy: metrics.activeEnergy,
        confirmedDisposition: true)
    else { return }
    if let id = metrics.recordingID { lastEnded = (id, false) }
    sendNotice(ended.userInfo)
  }

  private func sendNotice(_ info: [String: Any]) {
    // A transfer before activation completes is dropped: hold it until then
    // (review R6-04).
    guard WCSession.default.activationState == .activated else {
      unsentNotices.append(info)
      if WCSession.default.activationState == .notActivated { WCSession.default.activate() }
      return
    }
    // Now, when the iPhone app can hear it, and queued either way: the iPhone
    // counts a recording's end once however many copies arrive.
    if WCSession.default.isReachable {
      WCSession.default.sendMessage(info, replyHandler: nil, errorHandler: nil)
    }
    WCSession.default.transferUserInfo(info)
  }

  /// WatchConnectivity finished activating: send any notice held.
  fileprivate func sessionActivated(_ activated: Bool) {
    guard activated, !unsentNotices.isEmpty else { return }
    let notices = unsentNotices
    unsentNotices = []
    for notice in notices { WCSession.default.transferUserInfo(notice) }
  }

  // MARK: - End requests over WatchConnectivity

  /// The iPhone asked this Watch to end its recording over WatchConnectivity,
  /// beside the mirrored session, which is gone whenever the iPhone app was
  /// suspended or relaunched. Idempotent with the mirrored `.end`: a recording
  /// already ending changes nothing, and a request for another recording ends
  /// nothing here.
  fileprivate func receivedPhoneEnd(_ request: WatchEndRequest) -> WatchEndRequest.Reply {
    switch phase {
    case .running, .paused, .ending:
      guard
        request.isFor(
          recordingID: metrics?.recordingID, startedAt: metrics?.startedAt ?? .distantPast)
      else {
        Self.log.notice("Ignored an end request for a different recording")
        return .notThisRecording
      }
      // Already saving when a Discard arrives: it can't be taken back, and
      // the iPhone must not think it was discarded.
      if phase == .ending, saveWhenStopped, !request.save { return .alreadySaving }
      // Only when this request is the one that ended it: an End already under
      // way on the Watch keeps its own wording and save choice.
      if phase == .ending { return .accepted }
      return end(save: request.save, fromPhone: true) ? .accepted : .held
    case .recovering, .starting, .preparing:
      pendingPhoneEnds.hold(request)
      return .held
    case .recoveredStopped, .failed:
      guard hasRecordingToResolve else { return .nothingRecording }
      guard let metrics,
        request.matchesRecording(
          recordingID: metrics.recordingID, startedAt: builder?.startDate ?? session?.startDate)
      else { return .notThisRecording }
      if request.save {
        // A failed save still requires Retry on the Watch. A recovered workout may
        // accept an exact Finish if it has no Discard decision.
        guard phase == .recoveredStopped else { return failedDiscard ? .held : .nothingRecording }
        return saveRetainedRecording(fromPhone: true) ? .accepted : .held
      }
      return discardRetainedRecordingFromPhone()
    case .idle, .ready, .summary:
      return .nothingRecording
    }
  }

  private func discardRetainedRecordingFromPhone() -> WatchEndRequest.Reply {
    guard let session, let builder else { return .nothingRecording }
    // A delegate failure can precede the actual result of finishWorkout.
    // Let HealthKit's result decide before accepting a Discard in that case.
    if savingRecording, failedFinishCleanup == nil {
      return saveWhenStopped ? .alreadySaving : .held
    }
    if failedFinishCleanup == .thenDiscard { return .held }
    // Keep Retry unavailable even if this Watch cannot write the intent yet.
    failedDiscard = true
    endedFromPhone = true
    guard keepDiscardIntent(fromPhone: true) else {
      phase = .failed(Self.discardFailedMessage)
      return .held
    }
    if failedFinishCleanup == .reportingFailure {
      failedFinishCleanup = .thenDiscard
      return .held
    }
    discardRetainedBuilder(builder, session: session)
    // The live reply can include the terminal result now that the builder is gone.
    return .nothingRecording
  }

  fileprivate var lastEndedRecording: (id: UUID, discarded: Bool)? { lastEnded }

  private func applyPendingPhoneEnd() {
    guard let metrics,
      let request = pendingPhoneEnds.take(
        recordingID: metrics.recordingID, startedAt: metrics.startedAt)
    else { return }
    _ = receivedPhoneEnd(request)
  }

  static let startFailedMessage = "The workout couldn't start. Try again."
  private static let discardFailedMessage =
    "Your recording couldn't be discarded yet. Discard it again."

  static let healthAccessMessage =
    "Health access is off. On your iPhone, open Health, tap your picture, then Apps, then FORMA, and turn on Workouts."

  private static func isAccessDenied(_ error: Error) -> Bool {
    switch (error as? HKError)?.code {
    case .errorAuthorizationDenied, .errorRequiredAuthorizationDenied: true
    default: false
    }
  }

  /// Fixed sentences per cause. The system's own text stays in the log: it is
  /// not written for the person wearing the Watch.
  private static func message(for error: Error, doing action: Action) -> String {
    if isAccessDenied(error) { return healthAccessMessage }
    switch (error as? HKError)?.code {
    case .errorDatabaseInaccessible:
      return "Health is locked. Unlock your Watch, then try again."
    case .errorAnotherWorkoutSessionStarted:
      return "Another workout is running on this Watch. End it, then try again."
    default:
      break
    }
    return switch action {
    case .start: startFailedMessage
    case .restore: "Your workout couldn't be restored. Try again."
    case .save:
      "Your workout couldn't be saved to Health. Your recording is kept. Try saving again."
    case .discard: discardFailedMessage
    case .record: "Recording stopped unexpectedly. Try saving what was recorded."
    }
  }

  // MARK: - HealthKit callbacks

  fileprivate func stateChanged(
    to state: HKWorkoutSessionState, date: Date, from session: HKWorkoutSession
  ) {
    guard self.session === session else { return }
    switch state {
    case .running:
      if phase == .paused { phase = .running }
      metrics?.state = .running
      send(force: true)
    case .paused:
      if phase == .running { phase = .paused }
      metrics?.state = .paused
      send(force: true)
    case .stopped where phase != .recoveredStopped:
      // `finish` sends the final snapshot; one here would only repeat the last.
      Task { await finish(at: date, session: session) }
    case .ended where phase == .preparing:
      // The system ended the prepared session before the countdown finished.
      endPrepared()
      phase = .failed(Self.startFailedMessage)
    default:
      break
    }
  }

  private func finish(at date: Date, session: HKWorkoutSession) async {
    guard self.session === session, let builder, !savingRecording, phase != .recoveredStopped else {
      return
    }
    // A queued stop callback must also honor a failed write of the Discard intent.
    guard !failedDiscard || !saveWhenStopped else { return }
    savingRecording = true
    defer {
      failedFinishCleanup = nil
      savingRecording = false
    }
    let stopped = stoppedAt ?? date
    stoppedAt = stopped
    do {
      // A retry after a failed save must not end collection a second time.
      if !collectionEnded {
        try await builder.endCollection(at: stopped)
        collectionEnded = true
      }
      guard self.session === session else { return }
      if saveWhenStopped {
        // A nil workout without an error means it was saved while the
        // device was locked; never save a second copy.
        _ = try await builder.finishWorkout()
      } else {
        builder.discardWorkout()
      }
    } catch {
      Self.log.error("Save failed: \(error.localizedDescription, privacy: .private)")
      failedFinishCleanup = .reportingFailure
      healthAccessDenied = Self.isAccessDenied(error)
      failedDiscard = !saveWhenStopped
      phase = .failed(Self.message(for: error, doing: saveWhenStopped ? .save : .discard))
      metrics?.state = .ended
      // What the person asked for, even though Health didn't take it: a
      // recording they discarded must never leave numbers on the iPhone
      // (OPUS-23 O23-02). A later "Discard recording" here says so again.
      if !saveWhenStopped {
        metrics?.discarded = true
        announceDiscard(completed: false)
      }
      await sendFinal(on: session)
      if failedFinishCleanup == .thenDiscard {
        discardRetainedBuilder(builder, session: session)
        return
      }
      if session.state != .ended { session.end() }
      clearSets()
      // Keep the failed builder reachable until the user retries or explicitly
      // discards. A failed save is never converted into a successful summary
      // or a new Start.
      return
    }
    metrics?.state = .ended
    metrics?.elapsed = builder.elapsedTime
    failedDiscard = false
    if !saveWhenStopped {
      metrics?.discarded = true
      announceDiscard(completed: true)
    } else {
      announceSaved()
    }
    // The iPhone stops listening once the mirrored session ends, so the final
    // reading must be delivered first, not queued behind `end()`.
    await sendFinal(on: session)
    session.end()
    if !saveWhenStopped, session.state == .ended { clearDiscardIntent() }
    let summary = metrics ?? WatchMetrics(state: .ended, startedAt: stopped, elapsed: 0)
    heartbeatTask?.cancel()
    clearSets()
    self.session = nil
    self.builder = nil
    mirrorLink.disconnected()
    offerConsumedAt = .now
    healthAccessDenied = false
    phase = .summary(summary, saved: saveWhenStopped)
    routineName = nil
  }

  fileprivate func failed(_ error: Error, from session: HKWorkoutSession) {
    guard self.session === session else { return }
    Self.log.error("Session failed: \(error.localizedDescription, privacy: .private)")
    healthAccessDenied = Self.isAccessDenied(error)
    if phase == .preparing {
      // Nothing was recorded yet: end the prepared session and show the
      // ordinary start failure, not a recording to save or discard.
      endPrepared()
      phase = .failed(Self.message(for: error, doing: .start))
      return
    }
    if phase == .ending, !saveWhenStopped {
      // The session failed while a Discard was ending: offer Discard again,
      // never a save, and tell the iPhone it is discarded (review R7-03).
      failedDiscard = true
      metrics?.discarded = true
      announceDiscard(completed: false)
      phase = .failed(Self.message(for: error, doing: .discard))
      return
    }
    guard !failedDiscard, phase != .recoveredStopped else { return }
    phase = .failed(Self.message(for: error, doing: .record))
  }

  fileprivate func collected(from expected: HKLiveWorkoutBuilder? = nil) {
    if let expected, builder !== expected { return }
    guard let builder, metrics != nil else { return }
    let heart = builder.statistics(for: Self.heartRateType)
    metrics?.heartRate = heart?.mostRecentQuantity()?.doubleValue(for: Self.beatsPerMinute)
    metrics?.averageHeartRate = heart?.averageQuantity()?.doubleValue(for: Self.beatsPerMinute)
    metrics?.maxHeartRate = heart?.maximumQuantity()?.doubleValue(for: Self.beatsPerMinute)
    metrics?.activeEnergy = builder.statistics(for: Self.activeEnergyType)?
      .sumQuantity()?.doubleValue(for: .kilocalorie())
    metrics?.elapsed = builder.elapsedTime
    showMetrics()
    send(force: false)
  }

  /// Publish the rounded values the views show, only when they change.
  private func showMetrics() {
    let rate = metrics?.heartRate.map { Int($0.rounded()) }
    if heartRate != rate { heartRate = rate }
    let energy = metrics?.activeEnergy.map { Int($0.rounded()) }
    if activeEnergy != energy { activeEnergy = energy }
  }

  fileprivate func received(_ data: [Data], from session: HKWorkoutSession) {
    guard self.session === session else { return }
    // A message from the iPhone proves the link is up, even if no mirroring
    // start was seen (HealthKit reconnects by itself).
    if !data.isEmpty {
      let wasMirrored = mirrored
      mirrorLink.heardFromPhone()
      // The link was down and is back: what the iPhone did meanwhile is unknown.
      if !wasMirrored { askForProgress() }
    }
    for message in data.compactMap(WatchWorkoutMessage.decode) {
      switch message {
      case .pause: pause()
      case .resume: resume()
      case .end(let save, let recording):
        // A request meant for another recording (one this Watch already
        // ended) never ends, or throws away, this one.
        if let recording, let own = metrics?.recordingID, recording != own {
          Self.log.notice("Ignored an end request for a different recording")
          continue
        }
        // Only when this request is the one that ended it: an End already
        // under way on the Watch keeps its own wording and save choice.
        if hasRecordingToResolve, let recording {
          _ = receivedPhoneEnd(
            WatchEndRequest(recordingID: recording, save: save, requestedAt: .now))
        } else {
          _ = end(save: save, fromPhone: true)
        }
      case .metrics: break
      }
    }
    for message in data.compactMap(WatchSetMessage.init(data:)) {
      switch message {
      case .progress(let progress): receivedSetProgress(progress)
      case .cleared(let sentAt):
        guard isNewest(sentAt) else { continue }
        setProgress = nil
        setsUnavailable = nil
        armRestAlarm()
      case .unavailable(let sentAt, let reason):
        guard isNewest(sentAt) else { continue }
        setProgress = nil
        setsUnavailable = reason
        armRestAlarm()
      case .answer(let identity, let outcome):
        heardSetMessage()
        answered(identity, outcome)
      case .complete, .skipRest, .skipRestAtRevision, .requestProgress: break
      }
    }
  }

  // MARK: - Sets

  /// Tick the set on show, on the iPhone. The button waits for the iPhone's
  /// answer; a send that fails is said at once and nothing is kept to resend.
  func completeSet(_ identity: WatchSetIdentity) {
    // Progress can change between drawing the button and handling its tap.
    guard canCompleteSet(identity) else { return }
    completingSet = identity
    setNotice = nil
    answerTimeout?.cancel()
    answerTimeout = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.answerLimit))
      guard !Task.isCancelled, let self, self.completingSet == identity else { return }
      self.completingSet = nil
      self.setNotice = "Your iPhone didn’t answer. Check this set on your iPhone."
    }
    Task {
      guard !(await sendSet(.complete(identity))), completingSet == identity else { return }
      answerTimeout?.cancel()
      completingSet = nil
      setNotice = "Couldn’t reach your iPhone. Bring it closer and try again."
    }
  }

  /// End the rest on the iPhone; the countdown here follows its answer.
  func skipRest(sessionID: String, revision: Int64) {
    guard (phase == .running || phase == .paused), mirrored, setProgress?.blocked != .iPhoneLocked,
      setProgress?.sessionID == sessionID, setProgress?.rest?.skipRevision == revision
    else { return }
    setNotice = nil
    Task {
      guard !(await sendSet(.skipRestAtRevision(sessionID: sessionID, revision: revision)))
      else { return }
      setNotice = "Couldn’t reach your iPhone. Skip the rest there instead."
    }
  }

  /// Newest wins: two of the iPhone's sends can arrive out of order, or one
  /// can be retried after a later one landed. An older one is dropped, and
  /// doesn't count as news from the iPhone.
  private func isNewest(_ sentAt: Date) -> Bool {
    guard setOrdering.accept(sentAt) else { return false }
    heardSetMessage()
    return true
  }

  private func heardSetMessage() {
    setFreshness.heard(at: .now)
    if setsMayBeStale { setsMayBeStale = false }
  }

  /// Asks the iPhone to send where its workout stands, which it answers every
  /// time. Used when the Watch screen turns on, the link comes back, and every
  /// 30 seconds while the screen is on: a quiet iPhone then shows as possibly
  /// behind (`setsMayBeStale`) rather than as current.
  private func askForProgress() {
    guard phase == .running || phase == .paused else { return }
    setFreshness.asked(at: .now)
    Task { _ = await sendSet(.requestProgress) }
  }

  /// The screen turned on or off (wrist raised or lowered, app in front or
  /// not). Only while it is on does the Watch poll the iPhone, so a wrist-down
  /// workout sends nothing extra.
  func screenChanged(isOn: Bool) {
    guard screenOn != isOn else { return }
    screenOn = isOn
    updateSetPoll()
  }

  /// Polls while the screen is on and a recording runs; stops otherwise.
  private func updateSetPoll() {
    let wanted = screenOn && (phase == .running || phase == .paused)
    guard wanted != (setPoll != nil) else { return }
    setPoll?.cancel()
    setPoll = nil
    guard wanted else { return }
    askForProgress()
    if !mirrored { Task { await reconnect() } }
    setPoll = Task { [weak self] in
      // Looks every 15 seconds so the warning shows when 75 seconds have
      // passed without an answer, and asks every second look (30 seconds).
      var looks = 0
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(15))
        guard !Task.isCancelled, let self, self.phase == .running || self.phase == .paused
        else { return }
        looks += 1
        let stale = self.setFreshness.isStale(at: .now)
        if stale != self.setsMayBeStale { self.setsMayBeStale = stale }
        if looks % 2 == 0 { self.askForProgress() }
      }
    }
  }

  private func receivedSetProgress(_ progress: WatchSetProgress) {
    guard isNewest(progress.sentAt) else { return }
    if progress != setProgress { setProgress = progress }
    if setsUnavailable != nil { setsUnavailable = nil }
    armRestAlarm()
  }

  private func answered(_ identity: WatchSetIdentity, _ outcome: WatchSetOutcome) {
    guard completingSet == identity else { return }
    answerTimeout?.cancel()
    completingSet = nil
    switch outcome {
    case .logged:
      setNotice = nil
      confirmedSets += 1
    case .alreadyLogged:
      setNotice = nil
    case .changed:
      setNotice = "This set changed on your iPhone. Check the set shown now."
    case .notSaved:
      setNotice = "Your iPhone couldn’t save this set. Try again."
    case .locked:
      setNotice = Self.lockedMessage
    }
  }

  /// Training files an earlier build left Complete-protected, with the iPhone locked.
  static let lockedMessage = "Unlock your iPhone to log sets."
  /// The iPhone restarted and hasn't been unlocked since.
  static let unlockOnceMessage = "Unlock your iPhone once to log sets from your Watch."

  /// A tap of the wrist when the iPhone's rest runs out, on the Watch's own
  /// clock, whichever page is showing and with the wrist down.
  private func armRestAlarm() {
    let end = setProgress?.rest?.endsAt
    guard end != armedRestEnd else { return }
    armedRestEnd = end
    restAlarm?.cancel()
    restAlarm = nil
    guard let end, end > .now else { return }
    restAlarm = Task { [weak self] in
      // Just past the deadline, so the screen has already turned to "Rest over".
      try? await Task.sleep(for: .seconds(end.timeIntervalSinceNow + 0.1))
      guard !Task.isCancelled, let self, self.session != nil,
        self.phase == .running || self.phase == .paused,
        self.setProgress?.rest?.endsAt == end
      else { return }
      WKInterfaceDevice.current().play(.notification)
      self.restsEnded += 1
    }
  }

  /// The recording ended or a new one began: nothing of the last workout's sets stays.
  private func clearSets() {
    setProgress = nil
    setsUnavailable = nil
    completingSet = nil
    setNotice = nil
    setOrdering.reset()
    setFreshness.reset()
    setsMayBeStale = false
    answerTimeout?.cancel()
    answerTimeout = nil
    armedRestEnd = nil
    restAlarm?.cancel()
    restAlarm = nil
  }

  /// One set message to the iPhone over the mirrored session. True once it
  /// was delivered, which also shows the link is up.
  private func sendSet(_ message: WatchSetMessage) async -> Bool {
    guard let session, let data = try? message.encoded() else { return false }
    let target = UncheckedSendable(session)
    do {
      try await target.value.sendToRemoteWorkoutSession(data: data)
      delivered(on: target.value)
      return true
    } catch {
      return false
    }
  }

  fileprivate func disconnected(from session: HKWorkoutSession) {
    guard self.session === session else { return }
    mirrorLink.disconnected()
  }

  /// A send reached the iPhone, so it is following again.
  private func delivered(on session: HKWorkoutSession) {
    guard self.session === session, !mirrored else { return }
    mirrorLink.delivered()
    // Back after being out of touch: ask what changed meanwhile.
    askForProgress()
  }

  /// At most every `minimumSpacing` seconds, and unchanged readings only every
  /// `heartbeat` seconds, which also tells the iPhone the link is alive, so the
  /// radio and battery stay quiet. Not gated on `mirrored`: after an automatic
  /// reconnect HealthKit doesn't say the link is back, and a delivered send is
  /// how the Watch finds out.
  private func send(force: Bool) {
    guard let session, let metrics else { return }
    let key = SentKey(
      state: metrics.state, heartRate: metrics.heartRate.map { Int($0.rounded()) },
      activeEnergy: metrics.activeEnergy.map { Int($0.rounded()) })
    let now = Date.now
    if !force {
      let age = now.timeIntervalSince(lastSent)
      guard age >= Self.minimumSpacing, key.differs(from: lastSentKey) || age >= Self.heartbeat
      else { return }
    }
    lastSent = now
    lastSentKey = key
    var snapshot = metrics
    snapshot.sentAt = now
    guard let data = try? WatchWorkoutMessage.metrics(snapshot).encoded() else { return }
    let target = UncheckedSendable(session)
    Task { [weak self] in
      do {
        try await target.value.sendToRemoteWorkoutSession(data: data)
        self?.delivered(on: target.value)
      } catch {}
    }
  }

  /// The last snapshot of a recording, awaited (for at most two seconds) so it
  /// reaches the iPhone before the session ends. Never blocks the save.
  private func sendFinal(on session: HKWorkoutSession) async {
    // Tried even when the link looks down: it may have come back unannounced.
    guard var snapshot = metrics else { return }
    snapshot.sentAt = .now
    guard let data = try? WatchWorkoutMessage.metrics(snapshot).encoded() else { return }
    lastSent = .now
    let target = UncheckedSendable(session)
    let delivery = Task { try? await target.value.sendToRemoteWorkoutSession(data: data) }
    let timeout = Task {
      try? await Task.sleep(for: .seconds(2))
      delivery.cancel()
    }
    _ = await delivery.value
    timeout.cancel()
  }

  /// While a recording is open, a quiet heartbeat so the iPhone can tell a
  /// paused or still workout from a lost link. One wake every `heartbeat`.
  private func startHeartbeat() {
    heartbeatTask?.cancel()
    heartbeatTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(Self.heartbeat))
        guard let self, self.session != nil else { return }
        self.send(force: false)
      }
    }
  }
}

private final class WorkoutBridge: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate,
  WCSessionDelegate, @unchecked Sendable
{
  @MainActor weak var owner: WorkoutManager?
  private let heartRateType: HKSampleType = HKQuantityType(.heartRate)
  private let activeEnergyType: HKSampleType = HKQuantityType(.activeEnergyBurned)

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
    from fromState: HKWorkoutSessionState, date: Date
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.stateChanged(to: toState, date: date, from: session.value) }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
    let error = UncheckedSendable(error)
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.failed(error.value, from: session.value) }
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.received(data, from: session.value) }
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.disconnected(from: session.value) }
  }

  func workoutBuilder(
    _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
  ) {
    // Basal energy and other types the Watch doesn't show arrive here too;
    // skip them before hopping to the main actor.
    guard collectedTypes.contains(heartRateType) || collectedTypes.contains(activeEnergyType)
    else { return }
    let builder = UncheckedSendable(workoutBuilder)
    Task { @MainActor in owner?.collected(from: builder.value) }
  }

  func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    let context = UncheckedSendable(session.receivedApplicationContext)
    let activated = activationState == .activated && error == nil
    Task { @MainActor in
      owner?.contextChanged(context.value)
      owner?.sessionActivated(activated)
    }
  }

  func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    let context = UncheckedSendable(context)
    Task { @MainActor in owner?.contextChanged(context.value) }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let reachable = session.isReachable
    Task { @MainActor in owner?.reachabilityChanged(isReachable: reachable) }
  }

  /// The iPhone asks, over WatchConnectivity, for this recording to end.
  func session(
    _ session: WCSession, didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    guard let request = WatchEndRequest(userInfo: message) else {
      replyHandler([:])
      return
    }
    let reply = UncheckedSendable(replyHandler)
    Task { @MainActor in
      let outcome = owner?.receivedPhoneEnd(request) ?? .nothingRecording
      let ended = owner?.lastEndedRecording
      reply.value(
        WatchEndRequest.replyInfo(
          outcome, endedRecording: ended?.id, endedDiscarded: ended?.discarded,
          confirmedDisposition: ended != nil))
    }
  }

  /// The same request, queued because the Watch could not hear it live.
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    guard let request = WatchEndRequest(userInfo: userInfo) else { return }
    Task { @MainActor in _ = owner?.receivedPhoneEnd(request) }
  }
}

struct UncheckedSendable<Value>: @unchecked Sendable {
  let value: Value
  init(_ value: Value) { self.value = value }
}
