import FORMACore
import Foundation
import HealthKit
import Observation
import WatchConnectivity
import os

/// Finds the paired Apple Watch, opens FORMA on it for a chosen routine and
/// follows the workout the Watch records. The Watch owns recording: pressing
/// Start there begins the HealthKit session, which it mirrors to this iPhone.
@MainActor @Observable
final class WatchWorkoutCoordinator {
  enum Availability: Equatable {
    case checking
    /// No Watch can take part: train on the iPhone without asking.
    case healthUnavailable, notSupported, notPaired
    /// A Watch is paired but can't start yet; the person can fix this.
    /// `notActivated`: this iPhone's own link to the Watch isn't up yet.
    /// `unreachable`: the Watch didn't answer, so it is away, locked or off.
    case appNotInstalled, notActivated, unreachable
    case ready

    var hasPairedWatch: Bool {
      [.appNotInstalled, .notActivated, .unreachable, .ready].contains(self)
    }

    /// What `WCSession` reports, as an availability. Not a reachability check:
    /// `isReachable` is true only while the Watch app is already running, which
    /// is the state this flow is trying to reach, so gating on it would stop
    /// every first start. A Watch that is away shows up when opening fails.
    static func resolve(
      activation: WCSessionActivationState, isPaired: Bool, isWatchAppInstalled: Bool
    ) -> Availability {
      guard activation == .activated else { return .notActivated }
      guard isPaired else { return .notPaired }
      guard isWatchAppInstalled else { return .appNotInstalled }
      return .ready
    }

    var message: String {
      switch self {
      case .checking: "Checking for your Apple Watch…"
      case .healthUnavailable: "Health data isn't available on this device."
      case .notSupported: "This device can't pair with an Apple Watch."
      case .notPaired: "No Apple Watch is paired with this iPhone."
      case .appNotInstalled:
        "Install FORMA on your Apple Watch from the Watch app on this iPhone, then try again."
      case .notActivated:
        "FORMA couldn't set up its connection to your Apple Watch. Check again in a moment."
      case .unreachable:
        "Your Apple Watch isn't in range or is locked. Unlock it and bring it closer, then check again."
      case .ready: "Your Apple Watch is ready."
      }
    }
  }

  enum Phase: Equatable {
    case idle
    /// FORMA is open on the Watch, waiting for its Start button.
    case waiting(routineID: String, routineName: String)
    case recording
    /// An end command was sent, but the Watch has not reported session end.
    case ending
    /// Session end does not prove that the Watch's Health save succeeded.
    case ended
  }

  private(set) var availability: Availability = .checking
  private(set) var phase: Phase = .idle
  private(set) var metrics: WatchMetrics?
  /// A sentence the iPhone's workout screen should show while it is set: the
  /// Watch disconnected, or it didn't get a Pause, Resume or End request. It
  /// clears itself when the problem does (the link returns, a command goes through).
  private(set) var notice: String?
  /// How this iPhone is hearing from the Watch during a recording.
  private(set) var link = WatchLink()
  /// Whether the latest reading is too old to show as live. Updated by a
  /// watchdog while a recording runs, so views need no timer of their own.
  private(set) var isReadingStale = false
  /// Called once when the Watch starts the workout this iPhone asked for.
  var onWatchStarted: ((_ routineID: String) -> Void)?
  /// Only the Watch's confirmed Health save can put measurements in training.
  var onConfirmedWatchSummary:
    ((_ summary: WorkoutWatchSummary, _ recording: WatchRecordingKey) -> Void)?
  /// Called when the Watch reports a discard, so the matching pending summary
  /// binding can be dropped.
  var onRecordingDiscarded: ((_ recording: WatchRecordingKey, _ instance: UUID?) -> Void)?
  /// Called when the mirrored session `instance` first says which recording it is.
  var onRecordingIdentified: ((_ recording: WatchRecordingKey, _ instance: UUID) -> Void)?
  /// Called whenever what must outlive the app changes: the ends the Watch
  /// didn't get (review RN2-02, RN3-02) and whether a report is unread (RN3-04).
  var onOwedStateChanged: ((_ ends: [OwedWatchEnd], _ reportUnread: Bool) -> Void)?
  /// A recording-specific Watch outcome can settle an owner store's outbox.
  var onDiscardResolved: ((_ recording: WatchRecordingKey) -> Void)?
  /// Called with each set-logging request from the live mirrored session
  /// (`instance`): tick a set, skip the rest, or send the progress again.
  var onSetRequest: ((_ message: WatchSetMessage, _ instance: UUID) -> Void)?
  /// Called once per recording when the Watch reports that it ended, from the
  /// mirrored session's final reading or the Watch's queued note (which
  /// arrives even when this app was suspended or relaunched). The app decides
  /// what that means for the FORMA workout it logged alongside.
  var onWatchEnded: ((_ event: WatchEndEvent) -> Void)?
  /// Called when a send of the set progress failed and is about to be tried
  /// again: the app sends what is true now.
  var onSetProgressNeeded: (() -> Void)?
  /// Finish or Discard requests on this iPhone whose end the Watch didn't
  /// get, so the Watch may still be recording; oldest first. Each is tied to
  /// its recording: sent again only once that recording says it is live
  /// again, settled when that recording or a later one ends or a different one
  /// is live (a Watch records one at a time), and kept across a new start and
  /// a relaunch. Several can be unsettled at once (review RN3-02); the oldest
  /// beyond `maximumUnsentEnds` is settled as ended, except a just-added
  /// Finish behind four Discards, which is kept one over (review R5-04). The
  /// app root shows the latest once the workout screen has closed.
  private(set) var unsentEnds: [UnsentEnd] = [] {
    didSet {
      guard Self.legacyOwed(unsentEnds) != Self.legacyOwed(oldValue) else { return }
      persistOwedState()
    }
  }
  /// The latest end the Watch didn't get, which the root alert describes.
  var unsentEnd: UnsentEnd? { unsentEnds.last }
  static let maximumUnsentEnds = 4

  struct UnsentEnd: Equatable {
    var pending: PendingWatchEnd
    var notice: String
    /// The person has seen the root alert. The end is still retried.
    var acknowledged = false
    /// This iPhone's token for the mirrored session that refused it.
    var instance: UUID?
    /// The mirrored session whose recording was last checked against it, so
    /// each session is checked (and resent to) once.
    var checkedInstance: UUID?
    /// SQLite is the only durable source for a committed local discard.
    var fromWorkspaceStore = false

    /// Finish saves the recording; Discard throws it away.
    var save: Bool { pending.save }
    var recording: WatchRecordingKey { pending.recording }
    var owed: OwedWatchEnd { OwedWatchEnd(pending: pending, acknowledged: acknowledged) }
  }

  /// Something the person should know about a Watch request that can no
  /// longer be sent: a Discard whose recording ended on the Watch first, which
  /// may have been saved to Apple Health. Shown once at the app root, and kept
  /// across a relaunch until it is read (review RN3-04).
  private(set) var endReport: String? {
    didSet {
      guard (endReport != nil) != (oldValue != nil) else { return }
      persistOwedState()
    }
  }

  private func persistOwedState() {
    onOwedStateChanged?(Self.legacyOwed(unsentEnds), endReport != nil)
  }

  private static func legacyOwed(_ ends: [UnsentEnd]) -> [OwedWatchEnd] {
    ends.filter { !$0.fromWorkspaceStore }.map(\.owed)
  }

  /// Which recording the mirrored session belongs to, as its own snapshots
  /// say (review RN2-01). Nil from a new session until its first snapshot.
  /// Kept across a disconnect: the Watch goes on recording the same workout.
  private(set) var followedRecording: WatchRecordingKey?
  /// This iPhone's token for the mirrored session it follows: new for every
  /// session HealthKit hands over and never reused, unlike an object address
  /// (review RN2-05).
  private(set) var followedInstance: UUID?

  /// The Watch is recording and this iPhone can hear it. Not `.ending`: then
  /// the Watch is only saving its previous recording.
  var isFollowingLiveRecording: Bool { phase == .recording && mirrored != nil }

  /// What the Watch has recorded so far, as it would be stored on the finished
  /// workout. `nil` until a reading arrives for this recording.
  var summary: WorkoutWatchSummary? {
    guard let metrics, metrics.discarded != true else { return nil }
    return WorkoutWatchSummary(metrics: metrics)
  }

  /// The latest reading, only when it is from `recording` (review RN2-04).
  func summary(of recording: WatchRecordingKey) -> WorkoutWatchSummary? {
    guard let metrics, recording.relation(to: metrics.recording) == .same else { return nil }
    return summary
  }

  private let healthStore = HKHealthStore()
  @ObservationIgnored private let bridge = WatchBridge()
  /// WatchConnectivity, beside the mirrored session: the second way an end
  /// request reaches the Watch. Replaced in tests.
  @ObservationIgnored private let channel: any WatchCompanionChannel
  /// The live mirrored session. Nil once HealthKit reports it disconnected:
  /// that instance can't be used again, and a reconnect delivers a new one.
  @ObservationIgnored private var mirrored: (any MirroredWorkoutSession)?
  /// The session that just ended. Its final snapshot can be delivered after
  /// the end is reported, and it carries the numbers stored with the workout.
  @ObservationIgnored private var endedSession: (any MirroredWorkoutSession)?
  @ObservationIgnored private var endedInstance: UUID?
  /// The routine the person is waiting to start on the Watch, held while the
  /// session mirroring hasn't said which recording it is. It may be an earlier
  /// recording that is owed an end, not this start (review RN2-06).
  @ObservationIgnored private var startAwaitingIdentity: (routineID: String, routineName: String)?
  @ObservationIgnored private let activation = ActivationWaiters()
  /// Set while a `WCSession.activate()` is outstanding. Cleared when it fails,
  /// so Check again asks WatchConnectivity again instead of waiting forever.
  @ObservationIgnored private(set) var activationRequested = false
  @ObservationIgnored private var noticeSource: NoticeSource?
  @ObservationIgnored private var watchdog: Task<Void, Never>?
  /// The resend of an unsent end after the Watch reconnected. Kept for tests.
  @ObservationIgnored private(set) var resend: Task<Void, Never>?
  /// How long Start waits for WatchConnectivity before it treats the link as
  /// not set up; the sheet then offers Check again and Start on iPhone only.
  static let activationTimeout: Duration = .seconds(5)

  private enum NoticeSource { case open, link, command }
  private static let log = Logger(
    subsystem: "dev.raoufabedini.forma", category: "watch")

  init(
    channel: any WatchCompanionChannel = SystemCompanionChannel(), vetoStore: WatchSaveVetoStore? = nil
  ) {
    self.channel = channel
    self.vetoStore = vetoStore
    self.vetoesReadable = vetoStore == nil
    restoreSaveVetoes()
    bridge.owner = self
    // Registered at launch: iOS may start this app in the background to
    // deliver a session the Watch started. It can run again after reconnecting.
    let bridge = bridge
    healthStore.workoutSessionMirroringStartHandler = { session in
      bridge.mirroringStarted(UncheckedSendable(session))
    }
    // Activate at launch, as Apple's WCSession documentation asks: iOS can
    // wake this app in the background for a Watch message, and the session
    // must be active by then. `activate()` returns at once and finishes on a
    // background queue, so it does not hold up the first frame.
    activateSession()
  }

  static func deviceVetoStore() -> WatchSaveVetoStore? {
    guard LaunchIsolation.current == .standard else { return nil }
    return WatchSaveVetoStore(
      url: URL.applicationSupportDirectory
        .appendingPathComponent("FORMA-Watch", isDirectory: true)
        .appendingPathComponent("save-vetoes.json"))
  }

  @ObservationIgnored private let vetoStore: WatchSaveVetoStore?
  @ObservationIgnored private var saveVetoes: [WatchRecordingKey] = []
  @ObservationIgnored private var vetoesReadable: Bool
  @ObservationIgnored private var vetoesNeedWrite = false
  @ObservationIgnored private var resolvedWhileUnreadable: [WatchRecordingKey] = []

  /// Retry protected storage on unlock without losing an in-memory commit or
  /// a confirmed outcome that arrived before the file could be read.
  func restoreSaveVetoes() {
    do {
      try flushSaveVetoes()
    } catch {
      Self.log.error("Watch save veto storage unavailable: \(error.localizedDescription, privacy: .private)")
    }
  }

  private func flushSaveVetoes() throws {
    guard let vetoStore, !vetoesReadable || vetoesNeedWrite else { return }
    if !vetoesReadable {
      let stored = try vetoStore.load()
      for recording in stored where !resolvedWhileUnreadable.contains(where: {
        $0.relation(to: recording) == .same
      }) {
        keepSaveVeto(recording)
      }
      vetoesNeedWrite = stored != saveVetoes
      resolvedWhileUnreadable.removeAll()
      vetoesReadable = true
    }
    if vetoesNeedWrite {
      try vetoStore.save(saveVetoes)
      vetoesNeedWrite = false
    }
  }

  /// Protect the exact Watch recording before the local removal can commit.
  /// A process death here cannot authorize a replay, and a confirmed SQLite
  /// rollback removes only a veto this attempt added.
  func stageSaveVeto(for recording: WatchRecordingKey) throws -> Bool {
    guard recording.isKnown else { throw FormaError.invalid("Unknown Watch discard recording.") }
    if discardOutcomes.contains(where: { $0.recording.relation(to: recording) == .same }) {
      return false
    }
    try flushSaveVetoes()
    let before = saveVetoes
    let existed = before.contains { $0.relation(to: recording) == .same }
    keepSaveVeto(recording)
    if saveVetoes != before { vetoesNeedWrite = true }
    do {
      try flushSaveVetoes()
    } catch {
      saveVetoes = before
      vetoesNeedWrite = false
      throw error
    }
    return !existed
  }

  func rollBackStagedSaveVeto(for recording: WatchRecordingKey) {
    guard !unsentEnds.contains(where: {
      $0.fromWorkspaceStore && $0.recording.relation(to: recording) == .same
    }) else { return }
    removeSaveVeto(for: recording)
  }

  private func keepSaveVeto(_ recording: WatchRecordingKey) {
    if let index = saveVetoes.firstIndex(where: { $0.relation(to: recording) == .same }) {
      let current = saveVetoes[index]
      saveVetoes[index] = WatchRecordingKey(
        id: current.id ?? recording.id, start: current.start ?? recording.start)
    } else {
      saveVetoes.append(recording)
    }
  }

  private func retainSaveVeto(for recording: WatchRecordingKey) {
    let before = saveVetoes
    keepSaveVeto(recording)
    if saveVetoes != before { vetoesNeedWrite = true }
    restoreSaveVetoes()
  }

  private func removeSaveVeto(for recording: WatchRecordingKey) {
    if !vetoesReadable { resolvedWhileUnreadable.append(recording) }
    let before = saveVetoes.count
    saveVetoes.removeAll { $0.relation(to: recording) == .same }
    if saveVetoes.count != before { vetoesNeedWrite = true }
    restoreSaveVetoes()
  }

  private func saveVetoCouldApply(to recording: WatchRecordingKey?) -> Bool {
    guard vetoesReadable else { return true }
    guard let recording else { return !saveVetoes.isEmpty }
    return saveVetoes.contains { $0.relation(to: recording) != .different }
  }

  /// Activates WatchConnectivity so Watch install and pairing changes are
  /// delivered. Idempotent, so `refresh` can call it safely.
  private func activateSession() {
    guard !activationRequested, WCSession.isSupported() else { return }
    activationRequested = true
    WCSession.default.delegate = bridge
    WCSession.default.activate()
  }

  // MARK: - Checking for the Watch

  func refresh() async {
    availability = .checking
    guard HKHealthStore.isHealthDataAvailable() else {
      availability = .healthUnavailable
      return
    }
    guard WCSession.isSupported() else {
      availability = .notSupported
      return
    }
    activateSession()
    let session = WCSession.default
    if session.activationState == .notActivated {
      // WatchConnectivity sets the state before its callback hops here, so
      // checking again on the main actor can't miss a completed activation.
      // Bounded: a failed activation may never call back for this wait.
      await activation.wait(timeout: Self.activationTimeout) {
        session.activationState != .notActivated
      }
      // Still not up after the wait: let Check again call activate() again.
      if session.activationState == .notActivated { activationRequested = false }
    }
    availability = Self.availability(of: session)
  }

  private static func availability(of session: WCSession) -> Availability {
    Availability.resolve(
      activation: session.activationState, isPaired: session.isPaired,
      isWatchAppInstalled: session.isWatchAppInstalled)
  }

  /// WatchConnectivity finished activating. A failure leaves the state
  /// `.notActivated`; forgetting the request lets the next check activate again.
  func activationFinished(activated: Bool) {
    if !activated { activationRequested = false }
    activation.resumeAll()
    // Ends owed from an earlier run could not be queued before this.
    if activated, !unsentEnds.isEmpty { Task { await deliverOwedOverCompanion() } }
  }

  /// The Watch app became reachable (or stopped being): an end it is owed
  /// can be asked for now.
  func companionReachabilityChanged() {
    guard channel.isReachable, !unsentEnds.isEmpty else { return }
    Task { await deliverOwedOverCompanion() }
  }

  fileprivate func watchStateChanged() {
    guard availability != .checking else { return }
    availability = Self.availability(of: .default)
  }

  // MARK: - Starting from the iPhone

  /// Opens FORMA on the Watch with this routine. The workout itself starts
  /// only when the Start button is pressed on the Watch.
  func open(routine: Routine) async {
    clearNotice()
    guard availability == .ready else { return }
    do {
      try await healthStore.requestAuthorization(
        toShare: WatchWorkout.shareTypes, read: WatchWorkout.readTypes)
    } catch {
      Self.log.error("Health request failed: \(error.localizedDescription, privacy: .private)")
      phase = .idle
      post("FORMA couldn't ask for Health access. Try again.", from: .open)
      return
    }
    // Declining does not throw. Without workout write access the Watch could
    // only record a workout it can't save.
    guard healthStore.authorizationStatus(for: HKObjectType.workoutType()) != .sharingDenied
    else {
      phase = .idle
      post(Self.healthAccessNotice, from: .open)
      return
    }
    try? WCSession.default.updateApplicationContext([
      WatchWorkout.routineNameKey: routine.name,
      WatchWorkout.requestedAtKey: Date.now.timeIntervalSince1970,
    ])
    do {
      try await healthStore.startWatchApp(toHandle: WatchWorkout.configuration())
      phase = .waiting(routineID: routine.id, routineName: routine.name)
    } catch {
      // The system's text is for developers; the person needs to know the
      // Watch is out of reach, and gets a Check again that works.
      Self.log.error("startWatchApp failed: \(error.localizedDescription, privacy: .private)")
      phase = .idle
      availability = .unreachable
    }
  }

  static let healthAccessNotice =
    "Health access is off for FORMA. In Settings, tap Health, then Data Access & Devices, then FORMA, and turn on Workouts."

  #if DEBUG
    /// Tests: the state `open` leaves once the Watch app is open for a routine,
    /// which needs HealthKit and a real Watch to reach.
    func waitForTesting(routineID: String, routineName: String) {
      phase = .waiting(routineID: routineID, routineName: routineName)
    }
  #endif

  /// The person chose to train with this iPhone alone.
  func cancelWaiting() {
    guard case .waiting = phase else { return }
    startAwaitingIdentity = nil
    // A recording that mirrored while the person waited is followed as any other.
    phase = mirrored != nil ? .recording : .idle
    clearRoutineOffer()
  }

  /// The Watch ignores an offer with no routine name, so a stale one can't
  /// reappear after the workout it was for has started or finished.
  private func clearRoutineOffer() {
    try? WCSession.default.updateApplicationContext([
      WatchWorkout.routineNameKey: "", WatchWorkout.requestedAtKey: Date.now.timeIntervalSince1970,
    ])
  }

  /// Offers the routine on the Watch again: the Watch stops offering it once
  /// a recording ends there.
  private func offerRoutine(_ name: String) {
    try? WCSession.default.updateApplicationContext([
      WatchWorkout.routineNameKey: name, WatchWorkout.requestedAtKey: Date.now.timeIntervalSince1970,
    ])
  }

  // MARK: - The mirrored session

  fileprivate func didStartMirroring(_ session: HKWorkoutSession) {
    session.delegate = bridge
    follow(session)
  }

  /// The Watch mirrored a session to this iPhone: a new recording, or the same
  /// one again after a reconnect or a relaunch of this app. Which recording it
  /// is, only its own snapshots say, so anything owed to a recording waits for
  /// the first one (`identified`).
  func follow(_ session: any MirroredWorkoutSession) {
    // A reconnect delivers a new instance of the same workout: keep one
    // logical recording and never start a second FORMA workout for it.
    let first = mirrored == nil && phase != .recording
    let ending = phase == .ending && mirrored === session
    if mirrored !== session {
      mirrored = session
      followedInstance = UUID()
      followedRecording = nil
      heldScopedFinishInstance = nil
    }
    if startAwaitingIdentity != nil {
      // Still waiting for the mirrored recording to say which one it is.
    } else if case .waiting(let routineID, let routineName) = phase, first {
      if unsentEnds.isEmpty {
        watchStarted(routineID)
      } else {
        // An earlier recording owed an end may be the one mirroring, not the
        // start the person asked for: wait for it to say which.
        startAwaitingIdentity = (routineID, routineName)
      }
    } else {
      phase = ending ? .ending : .recording
    }
    applyLinkRestored()
    startWatchdog()
  }

  /// The Watch started the workout this iPhone asked for.
  private func watchStarted(_ routineID: String) {
    startAwaitingIdentity = nil
    phase = .recording
    clearRoutineOffer()
    onWatchStarted?(routineID)
  }

  /// The mirrored session said which recording it is (a live snapshot). Each
  /// owed end is checked against it once.
  private func identified(_ recording: WatchRecordingKey) {
    let instance = followedInstance
    var owedHere = false
    for index in unsentEnds.indices.reversed() where unsentEnds[index].checkedInstance != instance {
      let end = unsentEnds[index]
      switch end.pending.onLive(recording) {
      case .resend:
        unsentEnds[index].checkedInstance = instance
        // The recording it was meant for is back. An end that didn't know its
        // recording takes the one the Watch named.
        if !end.recording.isKnown { unsentEnds[index].pending.recording = recording }
        owedHere = true
      case .over:
        unsentEnds[index].checkedInstance = instance
        if !end.fromWorkspaceStore { endedOnWatch(end.pending, discarded: nil) }
      case .wait:
        break
      }
    }
    if owedHere {
      if heldScopedFinishInstance == instance { heldScopedFinishInstance = nil }
      resend = Task { [weak self] in await self?.deliverUnsentEnd() }
    } else if let instance, heldScopedFinishInstance == instance, !couldOweDiscard(to: recording) {
      heldScopedFinishInstance = nil
      resend = Task { [weak self] in
        guard let self, self.followedInstance == instance else { return }
        await self.end(
          save: true, recordingExpected: true, expectedRecording: recording, expectedInstance: instance)
      }
    }
    if let waiting = startAwaitingIdentity,
      !isOwedAnEnd(recording: recording, instance: instance)
    {
      // Not a recording owed an end: it is the start the person asked for.
      watchStarted(waiting.routineID)
    }
  }

  /// Sends what is owed to the recording now mirroring, which said it is the
  /// one those ends were meant for: one request, a Discard if any of them is.
  private func deliverUnsentEnd() async {
    let owed = unsentEnds.filter {
      owes($0, recording: followedRecording, instance: followedInstance)
    }
    guard !owed.isEmpty else { return }
    let save = owed.allSatisfy(\.save)
    if save, couldOweDiscard(to: followedRecording) { return }
    if case .waiting = phase {
      // Followed only to end it; the person's own start is still to come.
      let recording = followedRecording
      let instance = followedInstance
      if await send(.end(save: save, recording: recording?.id)) {
        settleSentFinishes(recording: recording, instance: instance)
        if !save { await deliverOwedOverCompanion() }
      } else if !unsentEnds.isEmpty {
        unsentEnds[unsentEnds.count - 1].notice =
          notice ?? Self.failureNotice(for: .end, connected: mirrored != nil)
      }
    } else if phase == .recording {
      await end(save: save)
    }
  }

  /// Transport success cannot establish that the Watch wrote its discard intent.
  private func settleSentFinishes(recording: WatchRecordingKey?, instance: UUID?) {
    unsentEnds.removeAll { $0.save && owes($0, recording: recording, instance: instance) }
  }

  /// The recording an end was owed to has ended on the Watch, so it can't be
  /// sent any more. A Discard it never got is reported, unless the Watch said
  /// it threw the recording away: the Watch may have saved it.
  private func endedOnWatch(
    _ pending: PendingWatchEnd, discarded: Bool?, clearingNotice: Bool = true
  ) {
    unsentEnds.removeAll { $0.pending == pending }
    if clearingNotice { clearNotice(from: .command) }
    if !pending.save, discarded != true { endReport = Self.unsentDiscardReport }
  }

  static let unsentDiscardReport =
    "Your Apple Watch ended the workout you discarded before it got the discard, so it may be saved in Apple Health. If it is, you can delete it in the Health app."

  /// Recordings already reported discarded, newest last, so the snapshot and
  /// the WatchConnectivity notice for one recording report it once.
  @ObservationIgnored private var reportedDiscards: [WatchRecordingKey] = []

  private func reportDiscard(_ recording: WatchRecordingKey, instance: UUID?) {
    guard !reportedDiscards.contains(where: { $0.relation(to: recording) == .same }) else { return }
    reportedDiscards = Array((reportedDiscards + [recording]).suffix(8))
    onRecordingDiscarded?(recording, instance)
  }

  /// The Watch's queued note that it discarded a recording (review R5-01).
  /// It arrives even after the mirrored session has ended. The recording's
  /// owed ends are settled as discarded, and the discard is reported once.
  func receivedDiscardNotice(_ notice: WatchDiscardNotice) {
    applyDiscard(of: WatchRecordingKey(id: notice.recordingID, start: notice.start))
  }

  private func applyDiscard(of recording: WatchRecordingKey) {
    // This legacy notice protects the summary even while a Watch is still
    // retrying its discard. SQLite waits for an explicit terminal outcome.
    for end in unsentEnds where !end.fromWorkspaceStore && end.recording.relation(to: recording) == .same {
      endedOnWatch(end.pending, discarded: true)
    }
    // The latest reading is from a recording now thrown away: it must never
    // be attached by a later Finish (review R6-01).
    if let metrics, metrics.recording.relation(to: recording) == .same, metrics.discarded != true {
      self.metrics?.discarded = true
    }
    reportDiscard(recording, instance: nil)
  }

  /// The Watch's queued note that a recording ended, whichever device asked
  /// for it. It arrives after the mirrored session is gone, and after this
  /// app was suspended or relaunched. What it settles:
  ///
  /// - the ends owed to that very recording (a Discard it saved anyway is
  ///   reported, as when its final reading says so);
  /// - the phase, when this iPhone still thinks the recording runs, so the
  ///   workout screen stops showing a live Watch;
  /// - the app's decision about the FORMA workout (`onWatchEnded`), once per
  ///   recording however many channels say so.
  ///
  /// This note, not the mirrored session's final reading, is what ends the
  /// FORMA workout: the Watch sends it only once the recording was saved or
  /// discarded, while a final reading is also sent when Health refused the
  /// save and the person is about to retry or discard on the Watch.
  func receivedEndNotice(_ notice: WatchEndedNotice) {
    let recording = WatchRecordingKey(id: notice.recordingID, start: notice.start)
    if notice.confirmedDisposition { resolveDiscard(recording, discarded: notice.discarded) }
    // An end this iPhone asked for, which the Watch has now carried out (or
    // that recording ended some other way first): settled as the mirrored
    // final reading would. The same rule, so an end that never learned its
    // recording's identifier is matched by when it was asked, and one for an
    // earlier recording by a later recording ending.
    var askedHere = false
    for end in unsentEnds where end.pending.onEnded(recording) == .over {
      let own = end.pending.isOwed(by: recording) == true
      // Only this recording's own end is news about an end asked for: a note
      // for a later recording is the person's own End on the Watch.
      if own { askedHere = true }
      if end.fromWorkspaceStore, !own || !notice.confirmedDisposition { continue }
      endedOnWatch(end.pending, discarded: own ? notice.discarded : nil)
    }
    if notice.discarded { applyDiscard(of: recording) }
    let followedHere = followedRecording?.relation(to: recording) == .same
    if followedHere, phase == .recording || phase == .ending { markEndedWithoutSession() }
    if let metrics, metrics.recording.relation(to: recording) == .same {
      self.metrics?.state = .ended
      if notice.discarded { self.metrics?.discarded = true }
    }
    let summary = notice.elapsed.map {
      WorkoutWatchSummary(
        elapsed: $0, averageHeartRate: notice.averageHeartRate,
        maxHeartRate: notice.maxHeartRate, activeEnergy: notice.activeEnergy)
    }
    let instance = followedHere ? followedInstance : nil
    if let summary {
      onConfirmedWatchSummary?(summary, recording)
    }
    announceEnded(
      WatchEndEvent(
        recording: recording, discarded: notice.discarded,
        summary: summary, instance: instance,
        askedByThisIPhone: askedHere))
  }

  // A terminal note can arrive during launch, before the owning store opens.
  @ObservationIgnored private var discardOutcomes:
    [(recording: WatchRecordingKey, discarded: Bool)] = []

  private func resolveDiscard(_ recording: WatchRecordingKey, discarded: Bool) {
    guard recording.isKnown else { return }
    discardOutcomes.removeAll { $0.recording.relation(to: recording) == .same }
    discardOutcomes = Array((discardOutcomes + [(recording, discarded)]).suffix(8))
    removeSaveVeto(for: recording)
    onDiscardResolved?(recording)
  }

  /// SQLite has already committed the local removal. It is now safe to retry
  /// this exact Watch recording even if the iPhone quit before its first send.
  func registerCommittedDiscard(_ discard: CommittedWatchDiscard) -> Bool {
    let recording = discard.recording
    guard recording.isKnown else { return false }
    // Earlier candidates could have put the same debt in defaults. Once its
    // owning SQLite row is validated, that copy must no longer be restored.
    unsentEnds.removeAll {
      !$0.fromWorkspaceStore && $0.recording.relation(to: recording) == .same
    }
    if let old = discardOutcomes.last(where: { $0.recording.relation(to: recording) == .same }) {
      if !old.discarded { reportEndedBeforeDiscard() }
      onDiscardResolved?(old.recording)
      return false
    }
    retainSaveVeto(for: recording)
    if !unsentEnds.contains(where: { !$0.save && $0.recording.relation(to: recording) == .same }) {
      unsentEnds.append(
        UnsentEnd(
          pending: PendingWatchEnd(recording: recording, save: false, requestedAt: discard.requestedAt),
          notice: Self.failureNotice(for: .end, connected: mirrored != nil), fromWorkspaceStore: true))
    }
    return true
  }

  func clearCommittedDiscardRegistrations() {
    unsentEnds.removeAll { $0.fromWorkspaceStore }
  }

  func deliverCommittedDiscard(_ recording: WatchRecordingKey) async {
    guard unsentEnds.contains(where: { !$0.save && $0.recording.relation(to: recording) == .same })
    else { return }
    if isFollowingLiveRecording, followedRecording?.relation(to: recording) == .same {
      await end(save: false, recordingExpected: true, expectedRecording: recording)
    } else {
      await deliverOwedOverCompanion()
    }
  }

  /// The recording this iPhone follows ended and no `.ended` state is coming
  /// from a session that is already gone.
  private func markEndedWithoutSession() {
    endedSession = mirrored ?? endedSession
    endedInstance = followedInstance
    mirrored = nil
    phase = .ended
    clearRoutineOffer()
    stopWatchdog()
  }

  /// Recordings whose end was already announced, and whether each was
  /// discarded, newest last.
  @ObservationIgnored private var announcedEnds: [(recording: WatchRecordingKey, discarded: Bool)] =
    []

  private func announceEnded(_ event: WatchEndEvent) {
    guard !announcedEnds.contains(where: { $0.recording.relation(to: event.recording) == .same })
    else { return }
    announcedEnds = Array((announcedEnds + [(event.recording, event.discarded)]).suffix(8))
    onWatchEnded?(event)
  }

  /// The person discarded the FORMA workout after the Watch had already
  /// saved its recording: the Watch can't take the discard back, so the
  /// person is told it may be in Apple Health, as when an end never arrived.
  func reportEndedBeforeDiscard() {
    endReport = Self.unsentDiscardReport
  }

  /// Whether an end this iPhone asked for is still owed to `recording` (or to
  /// a recording not yet named, which may be it): a new workout must not be
  /// logged alongside a recording that is about to be ended.
  func isOwedAnEnd(recording: WatchRecordingKey?, instance: UUID?) -> Bool {
    unsentEnds.contains { owes($0, recording: recording, instance: instance) }
      || (recording == nil && unsentEnds.contains { !$0.recording.isKnown })
      || couldOweDiscard(to: recording)
  }

  private func couldOweDiscard(to recording: WatchRecordingKey?) -> Bool {
    if saveVetoCouldApply(to: recording) { return true }
    return unsentEnds.contains { end in
      guard !end.save else { return false }
      guard let recording else { return true }
      return end.pending.isOwed(by: recording) != false
    }
  }

  /// Whether the Watch said `recording` was discarded, in this run. A key
  /// without an identifier (an older Watch build, or a restored recording)
  /// matches by start within `WatchRecordingIdentity.tolerance` (1 s); both
  /// starts come from the Watch's clock, and two recordings can't start
  /// within a second of each other (review R7-01).
  func wasDiscarded(_ recording: WatchRecordingKey) -> Bool {
    reportedDiscards.contains { $0.relation(to: recording) == .same }
  }

  /// The person read `endReport`.
  func acknowledgeEndReport() { endReport = nil }

  func didReceive(_ data: [Data], from session: any MirroredWorkoutSession) {
    let instance: UUID?
    if mirrored === session {
      instance = followedInstance
    } else if endedSession === session {
      instance = endedInstance
    } else {
      return
    }
    // Delivery is batched after suspension; the newest snapshot wins. Decode
    // from the newest backwards and publish once, so a backlog doesn't
    // invalidate the live strip once per stale snapshot.
    for message in data.reversed().lazy.compactMap(WatchWorkoutMessage.decode) {
      if case .metrics(let snapshot) = message {
        apply(metrics: snapshot, from: instance)
        break
      }
    }
    // Set logging only from the recording this iPhone follows live, in the
    // order the Watch sent it. An ended session's requests are dropped: its
    // recording no longer has a workout here to log to.
    guard mirrored === session, let instance else { return }
    for request in data.compactMap(WatchSetMessage.init(data:)) {
      switch request {
      case .complete, .skipRest, .skipRestAtRevision, .requestProgress:
        onSetRequest?(request, instance)
      case .progress, .cleared, .answer, .unavailable: break
      }
    }
  }

  // MARK: - Set progress for the Watch

  /// What the live session was last sent, so an unchanged description isn't
  /// sent again. Forgotten for a new session, which must hear it afresh.
  @ObservationIgnored private var sentSetShare: (instance: UUID, share: WatchSetShare)?

  /// Tells the Watch where the FORMA workout stands, over the live mirrored
  /// session only, and only once that session has said which recording it
  /// is. Best effort: nothing is posted when it fails, and it is sent again on
  /// the next change, when the Watch asks, or when its recording mirrors
  /// again. `force` sends it even when unchanged (the Watch asked, or just
  /// sent a request).
  func shareSetProgress(_ share: WatchSetShare, force: Bool = false) {
    guard phase == .recording, let mirrored, let instance = followedInstance,
      followedRecording != nil
    else { return }
    let previous = sentSetShare?.instance == instance ? sentSetShare?.share : WatchSetShare.none
    if !force, share.sameContent(as: previous ?? .none) { return }
    sentSetShare = (instance, share)
    // Each description is later than the one before, so the Watch's
    // newest-wins rule can never put an older set or rest back.
    sendSet(share.message(at: setClock.next(at: .now)), to: mirrored) {
      [weak self] in
      // Not delivered: let the next chance send it, unchanged or not, and
      // ask the app for what is true by then.
      guard let self, self.sentSetShare?.instance == instance else { return }
      self.sentSetShare = nil
      self.scheduleShareRetry(for: instance)
    } delivered: { [weak self] in
      guard let self, self.sentSetShare?.instance == instance else { return }
      self.shareRetryAttempt = 0
    }
  }

  @ObservationIgnored private var setClock = WatchSetClock()
  @ObservationIgnored private var shareRetry: Task<Void, Never>?
  @ObservationIgnored private var shareRetryAttempt = 0
  /// Waits before trying a failed send again: 2, 5 then 15 seconds, then it
  /// leaves the next change, the Watch's own request or a reconnect to do it.
  @ObservationIgnored var shareRetryDelays: [Duration] = [.seconds(2), .seconds(5), .seconds(15)]

  private func scheduleShareRetry(for instance: UUID) {
    guard shareRetryAttempt < shareRetryDelays.count else { return }
    let delay = shareRetryDelays[shareRetryAttempt]
    shareRetryAttempt += 1
    shareRetry?.cancel()
    shareRetry = Task { [weak self] in
      try? await Task.sleep(for: delay)
      guard !Task.isCancelled, let self, self.followedInstance == instance,
        self.phase == .recording
      else { return }
      self.onSetProgressNeeded?()
    }
  }

  /// Tells the live session `instance` what became of its Complete. Dropped
  /// when that session is gone: the Watch stops waiting on its own.
  func answerSet(_ identity: WatchSetIdentity, _ outcome: WatchSetOutcome, to instance: UUID) {
    guard let mirrored, followedInstance == instance else { return }
    sendSet(.answer(identity, outcome), to: mirrored)
  }

  private func sendSet(
    _ message: WatchSetMessage, to session: any MirroredWorkoutSession,
    failed: (@MainActor @Sendable () -> Void)? = nil,
    delivered: (@MainActor @Sendable () -> Void)? = nil
  ) {
    guard let data = try? message.encoded() else { return }
    // A send that starts while iOS has this app awake for the Watch can be
    // cut off by suspension before it lands, leaving the Watch on an old set.
    let allowance = BackgroundAllowance(name: "forma.watch.set")
    Task {
      defer { allowance.end() }
      do {
        try await session.sendToRemoteWorkoutSession(data: data)
        delivered?()
      } catch {
        failed?()
      }
    }
  }

  func didChange(to state: HKWorkoutSessionState, from session: any MirroredWorkoutSession) {
    guard mirrored === session else { return }
    if state == .stopped, phase == .recording {
      phase = .ending
    } else if state == .ended {
      endedSession = session
      endedInstance = followedInstance
      mirrored = nil
      if phase == .recording || phase == .ending {
        phase = .ended
        clearRoutineOffer()
      }
      // HealthKit ending only closes this transport. The Watch may have been
      // unable to take a Discard, and its recording-specific notice can arrive
      // later through WatchConnectivity.
      for end in unsentEnds where end.save
        && owes(end, recording: followedRecording, instance: endedInstance)
      {
        endedOnWatch(end.pending, discarded: nil)
      }
      if case .waiting(_, let routineName) = phase, startAwaitingIdentity != nil {
        // That was an earlier recording; the person's start is still to come.
        offerRoutine(routineName)
      }
      stopWatchdog()
    }
  }

  /// HealthKit says the session "is no longer valid": drop it so commands
  /// report the Watch as not connected, and keep the logical recording. A
  /// reconnect delivers a new session through `follow`.
  func didDisconnect(from session: any MirroredWorkoutSession) {
    guard mirrored === session else { return }
    mirrored = nil
    applyDisconnect()
  }

  // MARK: - Link state

  /// A snapshot from the Watch: the link is live and the reading is fresh.
  /// `instance` is this iPhone's token for the session that delivered it.
  func apply(metrics snapshot: WatchMetrics, at date: Date = .now, from instance: UUID? = nil) {
    // An older snapshot delivered late (batched after suspension, or a
    // heartbeat overtaking the final one) never replaces a newer reading.
    if let sent = snapshot.sentAt, let newest = metrics?.sentAt, sent < newest { return }
    let recording = snapshot.recording
    let discardSeen =
      metrics.map { $0.discarded == true && $0.recording.relation(to: recording) == .same } ?? false
    let discardedNow = snapshot.state == .ended && snapshot.discarded == true && !discardSeen
    if metrics != snapshot { metrics = snapshot }
    let fromFollowed = mirrored != nil && instance != nil && instance == followedInstance
    if fromFollowed, let instance, followedRecording != recording {
      let first = followedRecording == nil
      followedRecording = recording
      if first { onRecordingIdentified?(recording, instance) }
    }
    if snapshot.state == .ended {
      // Only the owed recording's own end, or a later recording's, settles
      // what is owed (review RN2-11).
      for end in unsentEnds where end.pending.onEnded(recording) == .over {
        let own = end.pending.isOwed(by: recording) == true
        if end.fromWorkspaceStore { continue }
        // A failed Health save also sends an ended snapshot. Only an explicit
        // discard or a later recording's end is conclusive here.
        if own, !end.save, snapshot.discarded != true { continue }
        endedOnWatch(end.pending, discarded: own ? snapshot.discarded == true : nil)
      }
    } else if fromFollowed {
      identified(recording)
    }
    if discardedNow { reportDiscard(recording, instance: instance) }
    let wasLost = link.state == .lost
    // Fresh from when the Watch sent it, not when this iPhone got round to it.
    link.metricsReceived(at: min(snapshot.sentAt ?? date, date))
    if wasLost { clearNotice(from: .link) }
    refreshStaleness(now: date)
  }

  /// HealthKit reports the Watch's mirrored session is no longer connected.
  /// The Watch keeps recording, so the phase stays `.recording`.
  func applyDisconnect() {
    link.disconnected()
    refreshStaleness(now: .now)
    post(
      "Your Apple Watch disconnected and keeps recording. Bring it close to your iPhone, or choose Reconnect to iPhone on your Watch.",
      from: .link)
  }

  /// The Watch mirrored the session again, so commands can reach it.
  func applyLinkRestored(at date: Date = .now) {
    link.restored(at: date)
    refreshStaleness(now: date)
    clearNotice(from: .link)
  }

  /// Marks the reading stale once the Watch has been quiet for
  /// `WatchLink.staleAfter` seconds, or the link is lost.
  func refreshStaleness(now: Date) {
    let stale = link.isStale(at: now)
    if stale != isReadingStale { isReadingStale = stale }
  }

  /// Heart rate only while it is current. `nil` when the link is lost or the
  /// Watch has gone quiet, so a frozen number is never shown as live.
  var liveHeartRate: Double? { isReadingStale ? nil : metrics?.heartRate }
  /// The last heart rate received, for labelling it as old.
  var lastHeartRate: Double? { metrics?.heartRate }

  private func startWatchdog() {
    guard watchdog == nil else { return }
    watchdog = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(5))
        self?.refreshStaleness(now: .now)
      }
    }
  }

  private func stopWatchdog() {
    watchdog?.cancel()
    watchdog = nil
  }

  // MARK: - Notice

  private func post(_ message: String, from source: NoticeSource) {
    notice = message
    noticeSource = source
  }

  /// Clears the notice if `source` posted it; a later problem is left alone.
  private func clearNotice(from source: NoticeSource? = nil) {
    guard source == nil || noticeSource == source else { return }
    notice = nil
    noticeSource = nil
  }

  // MARK: - Commands

  func pause() async { _ = await send(.pause) }
  func resume() async { _ = await send(.resume) }

  /// What became of an end request.
  enum EndOutcome: Equatable {
    /// Nothing was recording, so nothing was asked.
    case nothingToEnd
    /// The Watch got the request. Not proof that its Health save succeeded.
    /// `save` is false when an earlier Discard of that recording stood.
    case delivered(save: Bool)
    /// The Watch didn't get it: `unsentEnd` says so, and it is sent again
    /// when that recording mirrors again.
    case notDelivered
    /// The Watch ended the recording while the request was on its way.
    case endedOnWatch
    /// Held: a Discard is owed to a recording this session hasn't named yet,
    /// so a Finish waits for it to say which recording it is (review RN3-01).
    case held
  }

  @ObservationIgnored private var heldScopedFinishInstance: UUID?

  /// Sign-out affects only the recording established by the departing mirror.
  /// The scoped unnamed route never writes or queues an anonymous Finish.
  func endForSignOut() async -> EndOutcome {
    guard phase == .recording else { return .nothingToEnd }
    let recording = followedRecording
    if mirrored != nil, let instance = followedInstance {
      return await end(
        save: true, recordingExpected: true, expectedRecording: recording, expectedInstance: instance)
    }
    guard let recording, recording.isKnown else { return .nothingToEnd }
    return await end(save: true, recordingExpected: true, expectedRecording: recording)
  }

  /// Ask the Watch to end its recording. Command delivery is not a Health save
  /// acknowledgement, and a failed send leaves the recording recoverable: it
  /// is kept as `unsentEnd`, shown at the app root and sent again when the
  /// Watch reconnects.
  ///
  /// `recordingExpected`: this FORMA workout was being recorded by the Watch,
  /// but this iPhone isn't following it (the app was relaunched and the Watch
  /// hasn't mirrored again). Nothing can be sent, and the person is told so.
  /// `expectedRecording` is that recording, if known.
  @discardableResult
  func end(
    save: Bool, recordingExpected: Bool = false, expectedRecording: WatchRecordingKey? = nil,
    expectedInstance: UUID? = nil
  ) async -> EndOutcome {
    // A workout bound before the Watch identified itself cannot end a
    // different mirror that arrived during the local store commit.
    if let expectedInstance {
      guard expectedInstance == followedInstance, mirrored != nil else { return .nothingToEnd }
      if save, expectedRecording?.isKnown != true, couldOweDiscard(to: followedRecording) {
        heldScopedFinishInstance = expectedInstance
        post(Self.heldNotice, from: .command)
        return .held
      }
      if followedRecording == nil, expectedRecording?.isKnown != true {
        // This command can address the original HealthKit instance once, but
        // no other transport can prove which recording it is. Never persist or
        // forward an anonymous end after the mirror goes away.
        guard phase == .recording else { return .nothingToEnd }
        phase = .ending
        if await send(.end(save: save)) { return .delivered(save: save) }
        if phase == .ending, followedInstance == expectedInstance { phase = .recording }
        return .notDelivered
      }
    }
    switch phase {
    case .recording:
      let recording = followedRecording
      let instance = followedInstance
      // The workout being ended was logged with a recording that is not the one
      // this iPhone follows now (its end note is late, and the Watch has a new
      // recording): never end the live one. The Watch records one at a time,
      // so the expected one is over, as when a recording says it is a different one.
      if let expected = expectedRecording, expected.isKnown {
        let relation = recording.map { expected.relation(to: $0) } ?? .unknown
        let pending = PendingWatchEnd(recording: expected, save: save, requestedAt: .now)
        switch relation {
        case .different:
          endedOnWatch(pending, discarded: nil)
          return .endedOnWatch
        case .unknown:
          if save, couldOweDiscard(to: expected), !unsentEnds.contains(where: {
            !$0.save && $0.recording.relation(to: expected) == .same
          }) { return holdVetoedSave() }
          // A new mirrored session has not identified its recording yet. Keep
          // the target and let its first snapshot decide. Do not bind the end
          // to the session instance that happened to reconnect first.
          post(Self.heldNotice, from: .command)
          remember(pending, instance: nil, unchecked: true)
          return .held
        case .same:
          break
        }
      }
      if save, recording == nil, saveVetoCouldApply(to: nil) { return holdVetoedSave() }
      if save, recording == nil,
        unsentEnds.contains(where: { !$0.save && !($0.instance != nil && $0.instance == instance) })
      {
        // A Discard is owed to a recording this session hasn't named yet. It
        // may be this one, so the Finish waits for the session's first
        // snapshot and goes as a Discard if it is (review RN3-01).
        post(Self.heldNotice, from: .command)
        remember(
          PendingWatchEnd(recording: .unknown, save: true, requestedAt: .now), instance: instance,
          unchecked: true)
        return .held
      }
      // A Discard this recording missed still stands: a later Finish (for a
      // new FORMA workout) must never save what the person threw away.
      let existingDiscard = unsentEnds.first {
        !$0.save && owes($0, recording: recording, instance: instance)
      }
      if save, existingDiscard == nil, couldOweDiscard(to: recording) { return holdVetoedSave() }
      let save =
        save && existingDiscard == nil
        && !(recording.map(wasDiscarded) ?? false)
      let pending = existingDiscard?.pending ?? PendingWatchEnd(
        recording: recording ?? .unknown, save: save,
        requestedAt: requestedAt(recording: recording, instance: instance))
      if !save, existingDiscard == nil { remember(pending, instance: instance) }
      phase = .ending
      if await send(.end(save: save, recording: recording?.id)) {
        settleSentFinishes(recording: recording, instance: instance)
        if !save { Task { [weak self] in await self?.deliverOwedOverCompanion() } }
        return .delivered(save: save)
      }
      // The mirrored session didn't take it (it is gone, or the send failed):
      // ask over WatchConnectivity too, which also queues it for a Watch that
      // can't hear this iPhone now.
      let answer = await askOverCompanion(
        pending, fromWorkspaceStore: existingDiscard?.fromWorkspaceStore == true)
      let isOriginalEnding = phase == .ending && followedInstance == instance
      switch answer {
      case .accepted:
        // The Watch is ending it. With no mirrored session to say so, the
        // Watch's own note moves the phase on (`receivedEndNotice`).
        if isOriginalEnding { clearNotice(from: .command) }
        settleSentFinishes(recording: recording, instance: instance)
        return .delivered(save: save)
      case .endedOnWatch(let discarded):
        // Over already (or saved before this Discard arrived).
        endedOnWatch(pending, discarded: discarded, clearingNotice: isOriginalEnding)
        if isOriginalEnding { markEndedWithoutSession() }
        return .endedOnWatch
      case .alreadySaving:
        return .held
      case .notAccepted:
        break
      }
      if !isOriginalEnding {
        if followedInstance == instance, phase == .ended { return .endedOnWatch }
        if pending.recording.isKnown, pending.save, !couldOweDiscard(to: pending.recording) {
          remember(pending, instance: instance)
        }
        return .notDelivered
      }
      phase = .recording
      post(
        Self.queuedEndNotice(queued: lastCompanionQueued, connected: mirrored != nil),
        from: .command)
      keepAfterTransportFailure(pending, instance: instance)
      return .notDelivered
    case .idle where recordingExpected:
      let recording = expectedRecording ?? .unknown
      let known = recording.isKnown ? recording : nil
      let existingDiscard = unsentEnds.first {
        !$0.save && owes($0, recording: known, instance: nil)
      }
      if save, existingDiscard == nil, saveVetoCouldApply(to: known) { return holdVetoedSave() }
      if save, existingDiscard == nil, let known, couldOweDiscard(to: known) {
        return holdVetoedSave()
      }
      let save = save && existingDiscard == nil
      let pending = existingDiscard?.pending ?? PendingWatchEnd(
        recording: recording, save: save,
        requestedAt: requestedAt(recording: known, instance: nil))
      // A Finish that names no recording, with a Discard owed elsewhere, could
      // save the recording that owes the Discard: it is kept, not sent (RN3-01).
      if known == nil, save, unsentEnds.contains(where: { !$0.save }) {
        post(Self.heldNotice, from: .command)
        remember(pending, instance: nil)
        return .held
      }
      // This app was relaunched (or the link dropped) and isn't following the
      // recording: the mirrored session can't carry it, WatchConnectivity can.
      if !save, existingDiscard == nil { remember(pending, instance: nil) }
      switch await askOverCompanion(
        pending, fromWorkspaceStore: existingDiscard?.fromWorkspaceStore == true)
      {
      case .accepted:
        settleSentFinishes(recording: known, instance: nil)
        return .delivered(save: save)
      case .endedOnWatch(let discarded):
        endedOnWatch(pending, discarded: discarded)
        return .endedOnWatch
      case .alreadySaving:
        return .held
      case .notAccepted:
        break
      }
      post(Self.queuedEndNotice(queued: lastCompanionQueued, connected: false), from: .command)
      keepAfterTransportFailure(pending, instance: nil)
      return .notDelivered
    default:
      return .nothingToEnd
    }
  }

  private func holdVetoedSave() -> EndOutcome {
    post("FORMA is keeping the previous Discard for this Apple Watch recording.", from: .command)
    return .held
  }

  private func keepAfterTransportFailure(_ pending: PendingWatchEnd, instance: UUID?) {
    if pending.save {
      guard !couldOweDiscard(to: pending.recording) else { return }
      remember(pending, instance: instance)
    } else if let index = unsentEnds.firstIndex(where: { $0.pending == pending }), let notice {
      // The latest retry (and its refreshed notice) belongs at the end of
      // the alert queue. Keep the original request and its scope intact.
      var ends = unsentEnds
      var retried = ends.remove(at: index)
      retried.notice = notice
      retried.acknowledged = false
      ends.append(retried)
      unsentEnds = ends
    }
  }

  /// What the person is told when the Watch didn't answer an end request:
  /// `queued` says WatchConnectivity is holding it for the Watch.
  static func queuedEndNotice(queued: Bool, connected: Bool) -> String {
    queued
      ? "Your Apple Watch didn’t answer yet. FORMA has queued the end request, and the Watch stops recording when it can hear your iPhone. You can also end the workout on your Watch."
      : failureNotice(for: .end, connected: connected)
  }

  /// Whether the last `askOverCompanion` left the request queued.
  @ObservationIgnored private var lastCompanionQueued = false
  /// Requests already queued in this run, so a retry doesn't queue it again.
  @ObservationIgnored private var queuedEndKeys: Set<String> = []
  @ObservationIgnored private var deliveringOverCompanion = false

  /// Asks the Watch to end `pending`'s recording over WatchConnectivity: a
  /// message when the Watch app is reachable (true once it says it is ending
  /// the recording), and always a queued copy otherwise, which the Watch acts
  /// on when it runs. Both name the recording, so the Watch ends it once and
  /// never ends another.
  private func askOverCompanion(
    _ pending: PendingWatchEnd, fromWorkspaceStore: Bool
  ) async -> CompanionAnswer {
    // A mirrored send may have suspended across an account/store switch. Its
    // captured operation no longer authorizes a new companion transmission.
    guard !fromWorkspaceStore || isRegisteredCommittedDiscard(pending) else { return .notAccepted }
    if pending.save, couldOweDiscard(to: pending.recording) { return .notAccepted }
    let request = WatchEndRequest(
      recordingID: pending.recording.id, recordingStart: pending.recording.start,
      save: pending.save, requestedAt: pending.requestedAt)
    lastCompanionQueued = false
    if channel.isReachable, let info = await channel.sendMessage(request.userInfo) {
      switch WatchEndRequest.reply(from: info) {
      case .accepted?:
        return .accepted
      case .alreadySaving?:
        // HealthKit may still fail, or recovery may apply the Discard. Only a
        // recording-specific terminal result can clear it from SQLite.
        return .alreadySaving
      case .nothingRecording?, .notThisRecording?:
        // The Watch may say which recording it ended last: if that is the
        // one owed, it is over, and nothing more can be sent to it.
        if let ended = WatchEndRequest.endedRecording(from: info),
          pending.recording.relation(to: WatchRecordingKey(id: ended.id)) == .same
        {
          if ended.confirmedDisposition {
            resolveDiscard(WatchRecordingKey(id: ended.id), discarded: ended.discarded)
          }
          if ended.confirmedDisposition || !fromWorkspaceStore {
            return .endedOnWatch(discarded: ended.discarded)
          }
        }
      case .held?, nil:
        break
      }
    }
    // A receipt or an owning-store switch could have removed this discard
    // while the live request was awaiting its reply. Do not queue it again.
    if fromWorkspaceStore, !isRegisteredCommittedDiscard(pending) { return .notAccepted }
    if pending.save, couldOweDiscard(to: pending.recording) { return .notAccepted }
    if !pending.save, !unsentEnds.contains(where: { $0.pending == pending }) {
      return .notAccepted
    }
    let key = "\(request.recordingID?.uuidString ?? "-")|\(request.recordingStart?.timeIntervalSince1970 ?? 0)|\(request.save)|\(request.requestedAt.timeIntervalSince1970)"
    if queuedEndKeys.contains(key) {
      lastCompanionQueued = true
    } else if channel.queue(request.userInfo) {
      queuedEndKeys.insert(key)
      lastCompanionQueued = true
    }
    return .notAccepted
  }

  private func isRegisteredCommittedDiscard(_ pending: PendingWatchEnd) -> Bool {
    unsentEnds.contains { $0.fromWorkspaceStore && $0.pending == pending }
  }

  /// What asking the Watch over WatchConnectivity came to.
  private enum CompanionAnswer: Equatable {
    /// The Watch is ending the recording now (or was already ending it).
    case accepted
    /// The recording is already over on the Watch, and `discarded` says
    /// whether it was thrown away: nothing more can be sent to it.
    case endedOnWatch(discarded: Bool)
    case alreadySaving
    /// Queued if it could be, and still owed.
    case notAccepted
  }

  /// Asks again, over WatchConnectivity, for every end the Watch is still
  /// owed: after activation, when the Watch becomes reachable, on a relaunch
  /// and on Try again. Never a Finish for a recording this iPhone can't name
  /// while a Discard is owed: that one waits for the recording to say which it is.
  func deliverOwedOverCompanion() async {
    guard !deliveringOverCompanion else { return }
    deliveringOverCompanion = true
    defer { deliveringOverCompanion = false }
    for end in unsentEnds {
      guard unsentEnds.contains(where: { $0.pending == end.pending }) else { continue }
      if !end.recording.isKnown, end.save, unsentEnds.contains(where: { !$0.save }) { continue }
      switch await askOverCompanion(end.pending, fromWorkspaceStore: end.fromWorkspaceStore) {
      case .accepted:
        if end.save { unsentEnds.removeAll { $0.pending == end.pending } }
      case .endedOnWatch(let discarded): endedOnWatch(end.pending, discarded: discarded)
      case .alreadySaving, .notAccepted: break
      }
    }
    if unsentEnds.isEmpty { clearNotice(from: .command) }
  }

  static let heldNotice =
    "Your Apple Watch hasn’t said which workout it’s recording yet. FORMA sends the end request as soon as it does."

  /// Whether `unsentEnd` is owed to this recording or mirrored session.
  private func owes(_ unsentEnd: UnsentEnd, recording: WatchRecordingKey?, instance: UUID?)
    -> Bool
  {
    if let instance, unsentEnd.instance == instance { return true }
    guard let recording else { return false }
    return unsentEnd.pending.isOwed(by: recording) == true
  }

  /// A request asked again for the same recording keeps the time it was first
  /// asked, which is what places a recording the Watch hadn't named.
  private func requestedAt(recording: WatchRecordingKey?, instance: UUID?) -> Date {
    unsentEnds.filter { owes($0, recording: recording, instance: instance) }
      .map(\.pending.requestedAt).min() ?? .now
  }

  /// Keeps an end the Watch didn't get. One already owed to the same recording
  /// or session is merged into it (a Discard stays a Discard); otherwise it is
  /// added; beyond `maximumUnsentEnds` the oldest Finish is settled as ended
  /// (the oldest Discard only when no Finish is left, and never the end just
  /// added).
  /// `unchecked`: the session's first snapshot must still check it (a held
  /// Finish); otherwise the session that refused it isn't resent to.
  private func remember(_ pending: PendingWatchEnd, instance: UUID?, unchecked: Bool = false) {
    let checkedInstance = unchecked ? nil : instance
    let notice = notice ?? Self.failureNotice(for: .end, connected: mirrored != nil)
    let known = pending.recording.isKnown ? pending.recording : nil
    if let index = unsentEnds.lastIndex(where: { owes($0, recording: known, instance: instance) }) {
      var merged = unsentEnds.remove(at: index)
      merged.pending.save = merged.save && pending.save
      merged.pending.requestedAt = min(merged.pending.requestedAt, pending.requestedAt)
      if !merged.recording.isKnown { merged.pending.recording = pending.recording }
      merged.instance = instance ?? merged.instance
      merged.checkedInstance = checkedInstance
      merged.notice = notice
      merged.acknowledged = false
      unsentEnds.append(merged)
      return
    }
    unsentEnds.append(
      UnsentEnd(
        pending: pending, notice: notice, instance: instance, checkedInstance: checkedInstance))
    if Self.legacyOwed(unsentEnds).count > Self.maximumUnsentEnds {
      // Settle the oldest Finish first, so a Discard (which a held Finish may
      // be waiting on) is kept; only when every end is a Discard does the
      // oldest go, and then it is reported (review R4-02). The end just added
      // is never the one settled: when it is the only Finish, it is kept one
      // over the limit, so its notice stays and it is still sent (R5-04).
      while Self.legacyOwed(unsentEnds).count > Self.maximumUnsentEnds {
        let older = unsentEnds.dropLast().filter { !$0.fromWorkspaceStore }
        guard let victim = older.first(where: { $0.save }) ?? (pending.save ? nil : older.first)
        else { break }
        // The notice just posted is about the new end, so it stays (R4-04).
        endedOnWatch(victim.pending, discarded: nil, clearingNotice: false)
      }
    }
  }

  /// Ends the Watch didn't get before this app was last closed, and an unread
  /// report (RN2-02, RN3-04). They wait, as before, for their recordings to
  /// mirror again. Nothing is restored over ends already held in this run.
  func restoreOwedState(_ ends: [OwedWatchEnd], reportUnread: Bool) {
    // An end whose recording was already reported over (a note that arrived
    // before the app could read what was owed, as after a first unlock) is
    // settled, not kept: it could never be, and would alert forever.
    var ends = ends
    let before = ends.count
    defer { if ends.count != before { persistOwedState() } }
    ends.removeAll { end in
      if unsentEnds.contains(where: {
        $0.fromWorkspaceStore && $0.recording.relation(to: end.pending.recording) == .same
      }) { return true }
      if let announced = announcedEnds.first(where: {
        $0.recording.relation(to: end.pending.recording) == .same
      }) {
        if !end.pending.save, !announced.discarded { endReport = Self.unsentDiscardReport }
        return true
      }
      return reportedDiscards.contains { $0.relation(to: end.pending.recording) == .same }
    }
    if Self.legacyOwed(unsentEnds).isEmpty {
      unsentEnds.append(contentsOf: ends.suffix(Self.maximumUnsentEnds + 1).map {
        UnsentEnd(
          pending: $0.pending, notice: Self.failureNotice(for: .end, connected: false),
          acknowledged: $0.acknowledged)
      })
    }
    if reportUnread, endReport == nil { endReport = Self.unsentDiscardReport }
    if !unsentEnds.isEmpty { Task { await deliverOwedOverCompanion() } }
  }

  /// The root alert's Try again, and the resend after a reconnect. Sent only to
  /// the recording it was meant for; otherwise the person is told again.
  func retryUnsentEnd() async {
    guard !unsentEnds.isEmpty else { return }
    if phase == .recording,
      unsentEnds.contains(where: {
        owes($0, recording: followedRecording, instance: followedInstance)
      })
    {
      await deliverUnsentEnd()
    } else {
      await deliverOwedOverCompanion()
      guard !unsentEnds.isEmpty else { return }
      post(Self.queuedEndNotice(queued: lastCompanionQueued, connected: false), from: .command)
      let last = unsentEnds.count - 1
      unsentEnds[last].notice = notice ?? unsentEnds[last].notice
      unsentEnds[last].acknowledged = false
    }
  }

  /// The person read the root alert. The end is still sent on reconnect.
  func acknowledgeUnsentEnd() {
    for index in unsentEnds.indices { unsentEnds[index].acknowledged = true }
  }

  /// Called before a new start. A recording this iPhone can still hear is
  /// kept, with its live link and staleness watchdog, so a workout started on
  /// the Watch first can be logged here. One whose link is gone (it may have
  /// ended while out of range) is let go: following it again needs the Watch
  /// to mirror again, which `follow` handles. An unsent end is kept: it is
  /// bound to its recording, and a Discard must still reach it.
  func reset() {
    switch phase {
    case .recording, .ending:
      if mirrored != nil { return }
      phase = .idle
    case .ended:
      phase = .idle
    case .idle, .waiting:
      break
    }
    if mirrored == nil { followedRecording = nil }
    endedSession = nil
    endedInstance = nil
    metrics = nil
    link = WatchLink()
    isReadingStale = false
    stopWatchdog()
    clearNotice()
  }

  /// What the person is told when the Watch didn't get a command. Pure, so the
  /// wording can be tested.
  static func failureNotice(for command: Command, connected: Bool) -> String {
    let cause = connected ? "didn't respond to" : "isn't connected, so it didn't get"
    switch command {
    case .pause: return "Your Apple Watch \(cause) the pause request. Pause on your Watch instead."
    case .resume:
      return "Your Apple Watch \(cause) the resume request. Resume on your Watch instead."
    case .end:
      return
        "Your Apple Watch \(cause) the end request and may still be recording. End the workout on your Watch."
    }
  }

  enum Command: Equatable {
    case pause, resume, end

    init?(_ message: WatchWorkoutMessage) {
      switch message {
      case .pause: self = .pause
      case .resume: self = .resume
      case .end: self = .end
      case .metrics: return nil
      }
    }
  }

  @discardableResult
  private func send(_ message: WatchWorkoutMessage) async -> Bool {
    let command = Command(message)
    guard let mirrored else {
      if let command { post(Self.failureNotice(for: command, connected: false), from: .command) }
      return false
    }
    do {
      try await mirrored.sendToRemoteWorkoutSession(data: try message.encoded())
      clearNotice(from: .command)
      return true
    } catch {
      Self.log.error("Send failed: \(error.localizedDescription, privacy: .private)")
      if let command { post(Self.failureNotice(for: command, connected: true), from: .command) }
      return false
    }
  }
}

/// What the Watch's sets page is told.
enum WatchSetShare: Equatable {
  /// The workout following the Watch's recording, and where it stands.
  case progress(WatchSetProgress)
  /// This iPhone can't read its training at all (not unlocked since it
  /// restarted), so it can't say or log anything yet.
  case unavailable(WatchSetProgress.Blocked)
  /// No workout here follows the recording.
  case none

  /// Equal but for when it was described.
  func sameContent(as other: WatchSetShare) -> Bool {
    switch (self, other) {
    case (.progress(let mine), .progress(let theirs)): mine.sameContent(as: theirs)
    default: self == other
    }
  }

  func message(at date: Date) -> WatchSetMessage {
    switch self {
    case .progress(var progress):
      progress.sentAt = date
      return .progress(progress)
    case .unavailable(let reason): return .unavailable(sentAt: date, reason: reason)
    case .none: return .cleared(sentAt: date)
    }
  }
}

extension WatchMetrics {
  /// The recording this snapshot is from, as the Watch names it.
  var recording: WatchRecordingKey { WatchRecordingKey(id: recordingID, start: startedAt) }
}

extension WorkoutWatchSummary {
  init(metrics: WatchMetrics) {
    self.init(
      elapsed: metrics.elapsed, averageHeartRate: metrics.averageHeartRate,
      maxHeartRate: metrics.maxHeartRate, activeEnergy: metrics.activeEnergy)
  }
}

/// How the iPhone is hearing from the Watch while it records.
struct WatchLink: Equatable {
  enum State: Equatable { case live, lost }

  /// The Watch sends at least every 20 seconds while recording, so this is
  /// three missed messages.
  static let staleAfter: TimeInterval = 60

  private(set) var state = State.live
  private(set) var lastMetricsAt: Date?

  mutating func metricsReceived(at date: Date) {
    state = .live
    lastMetricsAt = date
  }

  mutating func disconnected() { state = .lost }

  /// Mirroring resumed. The Watch sends a snapshot straight away, so count the
  /// moment of contact as fresh rather than flashing "stale" until it lands.
  mutating func restored(at date: Date) {
    state = .live
    lastMetricsAt = date
  }

  func isStale(at date: Date) -> Bool {
    if state == .lost { return true }
    guard let lastMetricsAt else { return false }
    return date.timeIntervalSince(lastMetricsAt) > Self.staleAfter
  }
}

/// HealthKit and WatchConnectivity call back on their own queues. This hops
/// each callback to the main actor with only Sendable values.
private final class WatchBridge: NSObject, WCSessionDelegate, HKWorkoutSessionDelegate,
  @unchecked Sendable
{
  @MainActor weak var owner: WatchWorkoutCoordinator?

  func mirroringStarted(_ session: UncheckedSendable<HKWorkoutSession>) {
    Task { @MainActor in owner?.didStartMirroring(session.value) }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    let activated = activationState == .activated && error == nil
    Task { @MainActor in owner?.activationFinished(activated: activated) }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    // The person switched Watches: activate again for the new one.
    WCSession.default.activate()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    Task { @MainActor in owner?.watchStateChanged() }
  }

  /// Queued user info from the Watch: a discard notice, or the note that a
  /// recording ended. Anything else is ignored.
  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    receive(notice: userInfo)
  }

  /// The same notes, sent live when the iPhone app was reachable. The queued
  /// copy follows; the coordinator counts each recording's end once.
  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    receive(notice: message)
  }

  private func receive(notice info: [String: Any]) {
    if let notice = WatchDiscardNotice(userInfo: info) {
      Task { @MainActor in owner?.receivedDiscardNotice(notice) }
    } else if let notice = WatchEndedNotice(userInfo: info) {
      Task { @MainActor in owner?.receivedEndNotice(notice) }
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    Task { @MainActor in owner?.companionReachabilityChanged() }
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
    from fromState: HKWorkoutSessionState, date: Date
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.didChange(to: toState, from: session.value) }
  }

  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didReceiveDataFromRemoteWorkoutSession data: [Data]
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.didReceive(data, from: session.value) }
  }

  func workoutSession(
    _ workoutSession: HKWorkoutSession, didDisconnectFromRemoteDeviceWithError error: Error?
  ) {
    let session = UncheckedSendable(workoutSession)
    Task { @MainActor in owner?.didDisconnect(from: session.value) }
  }
}

/// The part of a mirrored `HKWorkoutSession` the coordinator uses. A mirrored
/// session can't be made off a device, so tests follow a stand-in. Sendable
/// as `HKWorkoutSession` is: sending runs off the main actor.
protocol MirroredWorkoutSession: AnyObject, Sendable {
  func sendToRemoteWorkoutSession(data: Data) async throws
}

extension HKWorkoutSession: MirroredWorkoutSession {}

/// Waits for WatchConnectivity activation, each wait bounded by a timeout so a
/// failed activation that never calls back can't hold Start forever.
@MainActor
final class ActivationWaiters {
  private var waiting: [UUID: CheckedContinuation<Void, Never>] = [:]
  private var timeouts: [UUID: Task<Void, Never>] = [:]

  var count: Int { waiting.count }

  /// Returns when `resumeAll` runs, after `timeout`, or at once if `isDone`.
  func wait(timeout: Duration, unlessAlready isDone: () -> Bool) async {
    let id = UUID()
    await withCheckedContinuation { continuation in
      if isDone() {
        continuation.resume()
        return
      }
      waiting[id] = continuation
      timeouts[id] = Task { @MainActor [weak self] in
        try? await Task.sleep(for: timeout)
        guard !Task.isCancelled else { return }
        self?.resume(id)
      }
    }
  }

  func resumeAll() {
    let all = waiting
    waiting = [:]
    for timeout in timeouts.values { timeout.cancel() }
    timeouts = [:]
    for continuation in all.values { continuation.resume() }
  }

  private func resume(_ id: UUID) {
    timeouts.removeValue(forKey: id)?.cancel()
    waiting.removeValue(forKey: id)?.resume()
  }
}

/// HealthKit hands over a session it owns; only the main actor uses it after this.
struct UncheckedSendable<Value>: @unchecked Sendable {
  let value: Value
  init(_ value: Value) { self.value = value }
}

/// What the Watch reported about a recording that ended, and what the app
/// needs to decide about the FORMA workout logged alongside it.
struct WatchEndEvent: Equatable {
  var recording: WatchRecordingKey
  /// The recording was thrown away: none of its numbers, and no FORMA
  /// workout is finished on its account.
  var discarded: Bool
  /// What it recorded, for a recording that was not discarded and when the
  /// Watch sent the numbers.
  var summary: WorkoutWatchSummary?
  /// The mirrored session that said so, when it came from one.
  var instance: UUID?
  /// This iPhone had asked for that end (its own Finish or Discard): the
  /// workout it concerned is already gone, and the end is not news about a
  /// workout still open.
  var askedByThisIPhone = false
}

/// WatchConnectivity as the coordinator uses it for end requests, so tests
/// can stand in for the Watch.
@MainActor
protocol WatchCompanionChannel: AnyObject {
  /// Whether the Watch app can be sent a message right now.
  var isReachable: Bool { get }
  /// Sends a message and returns the Watch's reply, or nil when it didn't
  /// answer (unreachable, error, or no reply within a few seconds).
  func sendMessage(_ info: [String: Any]) async -> [String: Any]?
  /// Queues user info for the Watch, delivered whenever it can be. False
  /// when WatchConnectivity isn't active yet, so nothing was queued.
  func queue(_ info: [String: Any]) -> Bool
}

@MainActor
final class SystemCompanionChannel: WatchCompanionChannel {
  /// Hosted unit tests run on a device that may have a real Watch paired, and
  /// must never message it (an end request could stop a real recording).
  private let isolated = LaunchIsolation.current == .hostedTests

  var isReachable: Bool {
    !isolated && WCSession.isSupported() && WCSession.default.activationState == .activated
      && WCSession.default.isReachable
  }

  func sendMessage(_ info: [String: Any]) async -> [String: Any]? {
    guard isReachable else { return nil }
    let reply = await withCheckedContinuation {
      (continuation: CheckedContinuation<UncheckedSendable<[String: Any]>?, Never>) in
      let once = ResumeOnce(continuation)
      WCSession.default.sendMessage(
        info, replyHandler: { once.resume(UncheckedSendable($0)) },
        errorHandler: { _ in once.resume(nil) })
      // A Watch that is reachable but never answers must not hold Finish.
      Task {
        try? await Task.sleep(for: .seconds(5))
        once.resume(nil)
      }
    }
    return reply?.value
  }

  func queue(_ info: [String: Any]) -> Bool {
    // Nothing is queued for a Watch that isn't paired with FORMA installed.
    guard !isolated, WCSession.isSupported(), WCSession.default.activationState == .activated,
      WCSession.default.isPaired, WCSession.default.isWatchAppInstalled
    else { return false }
    WCSession.default.transferUserInfo(info)
    return true
  }
}

/// Resumes a continuation once, whichever of the reply, the error and the
/// timeout comes first.
private final class ResumeOnce: @unchecked Sendable {
  private let lock = NSLock()
  private var continuation: CheckedContinuation<UncheckedSendable<[String: Any]>?, Never>?

  init(_ continuation: CheckedContinuation<UncheckedSendable<[String: Any]>?, Never>) {
    self.continuation = continuation
  }

  func resume(_ value: UncheckedSendable<[String: Any]>?) {
    lock.lock()
    let continuation = continuation
    self.continuation = nil
    lock.unlock()
    continuation?.resume(returning: value)
  }
}
