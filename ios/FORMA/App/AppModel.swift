import FORMACore
import FORMASurfaces
import Foundation
import Observation
import UIKit
import os

@MainActor @Observable
final class AppModel {
  var workspace: Workspace? {
    didSet {
      // Active-set, rest and profile commits retain the same history and
      // routines buffers, so these comparisons hit Array's identity fast path
      // (O(1)). Avoid reparsing every saved date on those frequent updates.
      if oldValue?.history != workspace?.history { rebuildHistory() }
      if oldValue?.routines != workspace?.routines {
        routines = workspace?.routines.filter { $0.archivedAt == nil } ?? []
      }
      // Narrow facts for the root views. Each is written only when it changes,
      // so logging a set doesn't invalidate views that only need these.
      let ready = workspace != nil
      if ready != hasWorkspace { hasWorkspace = ready }
      let activeName = workspace?.active?.name
      if activeName != activeWorkoutName { activeWorkoutName = activeName }
      widgets.publish(workspace)
      // The one place the Lock Screen activity follows the workout: every start, set, rest
      // change, finish, discard, reset and sign-out passes through this observer.
      syncLiveActivity(workspaceClosed: oldValue != nil && workspace == nil)
      // And the Apple Watch's set page, when it follows this workout.
      syncWatchSetProgress()
      // A Watch end that arrived while the training was still opening.
      if workspace != nil, !pendingWatchEnds.isEmpty { Task { await processWatchEnds() } }
      if workspace != nil, !pendingWatchSummaryReceipts.isEmpty {
        Task { await applyWatchSummaryReceipts() }
      }
      if workspace != nil, store !== loadedWatchDiscardStore {
        Task { await restoreCommittedWatchDiscards() }
      }
    }
  }
  /// True once a workspace has loaded. Read by the root view instead of
  /// `workspace`, which changes on every logged set.
  private(set) var hasWorkspace = false
  /// The active workout's name, or nil. The tab accessory only needs this.
  private(set) var activeWorkoutName: String?
  private(set) var catalog: [Exercise] = []
  /// Cached with the catalogue: filtering 1,700 rows on each access was
  /// repeated by every Plan render and filter keystroke.
  private(set) var selectableExercises: [Exercise] = []
  private var exercisesByID: [String: Exercise] = [:]
  var pendingMutations = 0
  var busy: Bool { pendingMutations > 0 }
  var errorMessage: String?
  /// The title the root alert gives `errorMessage`, kept with the message it
  /// was reported for: once another failure replaces the message, this title
  /// no longer applies and the alert falls back to its generic one.
  private var reportedFailure: ReportedFailure?
  var loadFailure: String? {
    // The workspace will not open, so nothing can vouch for a running activity.
    didSet { if loadFailure != nil { syncLiveActivity() } }
  }
  /// The store that failed to open at launch, for the recovery screen's export
  /// and Start fresh. Nil when the failure was not a store (a bundled resource).
  private(set) var launchRecovery: StoreRecovery?
  private enum RecoveryOperation { case exporting, startingFresh }
  @ObservationIgnored private var recoveryOperation: RecoveryOperation?
  @ObservationIgnored private var presentedRecoveryNotice: (store: URL, message: String)?
  /// Launch found the training unreadable: the iPhone hasn't been unlocked
  /// since it restarted, or files from an earlier build are still Complete-
  /// protected and the iPhone is locked. Not a failure: launch runs again on
  /// unlock, and a running Live Activity is left alone.
  private(set) var waitingForProtectedData = false
  /// Whether the training store can be read and written now: the iPhone is
  /// unlocked, or it is locked after its first unlock and every training file
  /// is in `StoreProtection.level` (the cached `LockedAccessProbe`).
  /// Replaced in tests.
  @ObservationIgnored var protectedDataAvailable: @MainActor () -> Bool = {
    UIApplication.shared.isProtectedDataAvailable || LockedAccessProbe.shared.opensWhileLocked()
  }
  /// Whether the training still opens once the iPhone has locked (asked while
  /// it is locking, when everything is still readable). Replaced in tests.
  @ObservationIgnored var storeOpensWhileLocked: @MainActor () -> Bool = {
    LockedAccessProbe.shared.opensWhileLocked()
  }
  /// Whether the iPhone is unlocked now, for a launch that failed: a failure
  /// while locked waits for unlock and is judged again then, rather than
  /// trusting the probe that let it start. Replaced in tests.
  @ObservationIgnored var deviceUnlocked: @MainActor () -> Bool = {
    UIApplication.shared.isProtectedDataAvailable
  }
  /// Launch has opened the stores once. Afterwards `load()` never runs it
  /// again: a member's copy that hasn't downloaded is the account gate's to
  /// retry, and a second launch would open second connections and restart sync.
  private(set) var launched = false
  var workoutPresented = false {
    didSet {
      // The Watch ended its recording while the workout screen was open and
      // the screen was closed before it finished the workout: finish it now.
      if oldValue, !workoutPresented, watchEndedRequest != nil {
        Task { await finishAfterWatchEnd() }
      }
    }
  }
  var receipt: WorkoutSession?
  /// The latest haptic-worthy event; `FormaHapticRelay` plays it.
  private(set) var hapticEvent: FormaHapticEvent?
  var hapticsEnabled = true { didSet { savePreferences() } }
  /// "Show workout on Lock Screen". Local to this iPhone, like the other presentation
  /// preferences. Turning it off ends a running activity at once.
  var liveActivityEnabled = true {
    didSet {
      savePreferences()
      if liveActivityEnabled != oldValue { syncLiveActivity(force: true) }
    }
  }
  var motion: MotionPreference = .system { didSet { savePreferences() } }
  var appearance: AppearancePreference = .system { didSet { savePreferences() } }
  /// The store the screens are editing: the guest store, or a signed-in
  /// member's own saved copy (see AppModel+Account.swift).
  var store: WorkspaceStore? {
    didSet {
      guard oldValue !== store else { return }
      workoutReloadGeneration &+= 1
      // A member's workspace can be nil while it downloads. Switching its
      // store still ends authority to replay the previous owner's outbox.
      watch.clearCommittedDiscardRegistrations()
      loadedWatchDiscardStore = nil
      watchDiscardRows.removeAll()
    }
  }
  private(set) var loading = false
  private var preferencesURL: URL?
  private var loadingPreferences = false
  let mutationGate = SerializedMutationGate()
  let watch = WatchWorkoutCoordinator(vetoStore: WatchWorkoutCoordinator.deviceVetoStore())
  let widgets = WidgetSnapshotBridge()
  let liveActivity: WorkoutLiveActivityController
  var widgetRoute: WidgetRoute?
  var widgetNotice: String?
  var widgetEditingCount = 0
  /// A foreground/day tick; avoids stale guest weeks without observing all workout commits.
  var trainingNow = Date.now
  private(set) var checkingWatchForStart = false

  // MARK: Accounts (see AppModel+Account.swift)
  let account = AccountModel()
  /// The member whose saved copy is the open store, or nil while it is the guest store.
  var activeMember: String? {
    didSet {
      if oldValue != activeMember { workoutReloadGeneration &+= 1 }
    }
  }
  var isSignedIn: Bool { activeMember != nil }
  /// What the sync engine last reported for the open member store.
  var syncStatus: SyncStatus = .idle
  /// Remote replacements and owner or store changes invalidate the editor's set positions.
  /// A local save, including a Watch tick, keeps the current generation.
  private(set) var workoutReloadGeneration: UInt64 = 0
  /// Set while a signed-in member's copy has not been downloaded yet.
  var accountGate: AccountGate?
  @ObservationIgnored var guestStore: WorkspaceStore?
  @ObservationIgnored var sync: AccountSync?
  @ObservationIgnored var syncGeneration = 0
  @ObservationIgnored var syncObserver: Task<Void, Never>?
  @ObservationIgnored var retryTask: Task<Void, Never>?
  @ObservationIgnored var retryAttempt = 0
  @ObservationIgnored var lastForegroundSync = Date.distantPast
  @ObservationIgnored var connectivity: ConnectivityMonitor?
  @ObservationIgnored var accountEnvironment: AccountEnvironment?
  @ObservationIgnored var dataDirectory: URL?
  @ObservationIgnored var seedWorkspace: Workspace?

  func installReloadedWorkspace(_ stored: Workspace) {
    if workspace?.active?.id != stored.active?.id
      || workspace?.active?.exercises != stored.active?.exercises
    {
      workoutReloadGeneration &+= 1
    }
    workspace = stored
  }

  func requireWorkoutBasis(_ basis: WorkoutDraftBasis?, in value: Workspace) throws {
    guard basis?.matches(value, generation: workoutReloadGeneration) != false else {
      throw AppFailure(
        "Your workout changed on the account. Review the current workout and try again.")
    }
  }
  /// Nothing may be edited, signed in or signed out while this is held.
  var canSwitchAccount: Bool {
    workspace?.active == nil && pendingStart == nil && !checkingWatchForStart
  }
  /// The routine waiting on the Apple Watch start sheet.
  var pendingStart: WorkoutStart? {
    didSet {
      if oldValue?.id != pendingStart?.id { approvedWatchLink = nil }
    }
  }
  /// A Watch link is approved only for the particular workout on the start
  /// sheet. Reopening the same template must never inherit an earlier choice.
  @ObservationIgnored private var approvedWatchLink: UUID?
  /// Receipts can arrive before training opens or while a workout is saving.
  /// Measurements wait only in memory; the owner's store keeps the binding.
  private struct WatchSummaryReceipt {
    let recording: WatchRecordingKey
    /// Nil is a discard. A saved notice without a duration is never queued here.
    let summary: WorkoutWatchSummary?
    var store: WorkspaceStore?
  }
  @ObservationIgnored private var pendingWatchSummaryReceipts: [WatchSummaryReceipt] = []
  @ObservationIgnored private var applyingWatchSummaryReceipts = false
  /// Watch ends (the person ended or discarded the recording on the Watch)
  /// waiting for the training to open, in the order they arrived.
  @ObservationIgnored var pendingWatchEnds: [WatchEndEvent] = []
  /// The latest end of the recording the active workout was logged alongside,
  /// kept so a Finish the person taps afterwards never asks the Watch to end
  /// a recording that has already ended.
  @ObservationIgnored var lastBoundWatchEnd: WatchEndEvent?
  /// The Watch ended the recording this workout is logged alongside, and the
  /// workout has sets: the open workout screen saves what is typed and
  /// finishes it (`finishAfterWatchEnd`).
  var watchEndedRequest: WatchEndedRequest?
  /// Why this workout is still open after the Watch ended or discarded its
  /// recording: nothing to finish, or the person discarded the recording.
  /// Shown where the Watch's live strip was.
  var watchEndNotice: String?
  /// Keeps the app awake while a Watch end waits for the training to open and
  /// the workout to be finished.
  @ObservationIgnored var watchEndAllowance: BackgroundAllowance?
  /// Which active workout the Watch was recording, so Finish can still ask it
  /// to stop after this app was relaunched and lost the mirrored session, and
  /// any end the Watch never got.
  let watchRecording: WatchRecordingMarker
  @ObservationIgnored private var loadedWatchDiscardStore: WorkspaceStore?
  @ObservationIgnored private var watchDiscardRows: [UUID: CommittedWatchDiscard] = [:]
  /// The mirrored session the marker's workout started alongside, so the
  /// recording it names can be filled in once that session says which it is.
  @ObservationIgnored private(set) var markedInstance: UUID?
  /// The iPhone is locking. Training files in `StoreProtection.level` stay
  /// open; any still Complete-protected (an earlier build's, not yet moved)
  /// close, and then the Watch is told it can't log a set until unlock.
  @ObservationIgnored var protectedDataLocking = false
  private var presentWorkoutAfterSheet = false
  /// Only touched on the main actor and in `deinit`, as in `WidgetSnapshotBridge`.
  @ObservationIgnored nonisolated(unsafe) private var protectedDataObserver: (any NSObjectProtocol)?
  @ObservationIgnored nonisolated(unsafe) private var protectedDataLockObserver:
    (any NSObjectProtocol)?

  init(
    liveActivity: WorkoutLiveActivityController = .makeDefault(),
    watchRecording: WatchRecordingMarker = WatchRecordingMarker()
  ) {
    self.liveActivity = liveActivity
    self.watchRecording = watchRecording
    account.app = self
    watch.onWatchStarted = { [weak self] routineID in
      guard let self, let request = self.pendingStart,
        self.approvedWatchLink == request.id, request.routine.id == routineID
      else {
        return
      }
      let watchTarget = self.watchStartTarget
      Task {
        await self.startPending(request, alongside: watchTarget, fromWatch: true)
      }
    }
    watch.onConfirmedWatchSummary = { [weak self] summary, recording in
      self?.queueWatchSummaryReceipt(recording: recording, summary: summary)
    }
    watch.onRecordingDiscarded = { [weak self] recording, _ in
      self?.queueWatchSummaryReceipt(recording: recording, summary: nil)
    }
    watch.onRecordingIdentified = { [weak self] recording, instance in
      guard let self else { return }
      // The session is now known: the Watch can be told which set is next.
      defer { self.syncWatchSetProgress(force: true) }
      guard instance == self.markedInstance, let id = self.workspace?.active?.id,
        self.watchRecording.isRecording(id), self.watchRecording.recording(for: id) == nil
      else { return }
      self.watchRecording.remember(id, recording: recording)
    }
    watch.onSetRequest = { [weak self] request, instance in
      guard let self else { return }
      Task { await self.handleWatchSetRequest(request, from: instance) }
    }
    watch.onWatchEnded = { [weak self] event in
      self?.watchEnded(event)
    }
    watch.onSetProgressNeeded = { [weak self] in
      self?.syncWatchSetProgress(force: true)
    }
    // A Finish or Discard the Watch never got outlives this app being
    // terminated, so a later Finish can never save a discarded recording (RN2-02).
    restoreOwedWatchState()
    watch.onOwedStateChanged = { [weak self] ends, reportUnread in
      self?.watchRecording.keepOwedState(ends, reportUnread: reportUnread)
    }
    watch.onDiscardResolved = { [weak self] recording in
      self?.acknowledgeCommittedWatchDiscards(recording: recording)
    }
    // A launch or a write refused while the training couldn't be read (before
    // the first unlock, or an earlier build's Complete files on a locked
    // iPhone) is tried again as soon as it unlocks.
    protectedDataObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in await self?.protectedDataBecameAvailable() }
    }
    protectedDataLockObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.protectedDataWillBecomeUnavailableNotification, object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor [weak self] in
        LockedAccessProbe.shared.invalidate()
        self?.protectedDataLocking = true
        self?.syncWatchSetProgress()
      }
    }
  }

  deinit {
    if let protectedDataObserver {
      NotificationCenter.default.removeObserver(protectedDataObserver)
    }
    if let protectedDataLockObserver {
      NotificationCenter.default.removeObserver(protectedDataLockObserver)
    }
  }

  /// Unlock, or a return to the foreground: finish what the lock held up.
  func protectedDataBecameAvailable() async {
    protectedDataLocking = false
    watch.restoreSaveVetoes()
    LockedAccessProbe.shared.invalidate()
    // The Watch can log sets again.
    syncWatchSetProgress()
    // Sets saved while locked (from the Watch or the Lock Screen) couldn't
    // update the Complete-protected widget snapshot: publish it again.
    if widgets.status != nil, workspace != nil { widgets.publish(workspace) }
    if waitingForProtectedData { await load() }
    // A launch before the first unlock (a background launch to follow the
    // Watch after a restart) reads the app's defaults as empty: read the owed
    // Watch ends again now that they can be read (review RN3-03).
    restoreOwedWatchState()
    await restoreCommittedWatchDiscards()
    // The workout the Watch ended couldn't be finished while locked: now it can.
    if watchEndedRequest != nil, !workoutPresented { await finishAfterWatchEnd() }
    await applyWatchSummaryReceipts()
  }

  /// Hands the Watch ends kept from an earlier run, and an unread report, to
  /// the coordinator, which ignores ends when it already holds some.
  func restoreOwedWatchState() {
    seedPersistedWatchEnd()
    let owed = watchRecording.owedState
    guard !owed.ends.isEmpty || owed.reportUnread else { return }
    watch.restoreOwedState(owed.ends, reportUnread: owed.reportUnread)
  }

  /// Replays only the open owner's canonical store, never a set-aside or
  /// imported snapshot. Recheck the store after the actor hop before sending.
  func restoreCommittedWatchDiscards() async {
    guard workspace != nil, let store, loadedWatchDiscardStore !== store else { return }
    do {
      let rows = try await store.pendingWatchDiscards()
      guard workspace != nil, self.store === store, loadedWatchDiscardStore !== store else {
        return
      }
      loadedWatchDiscardStore = store
      for row in rows { registerCommittedWatchDiscard(row, store: store) }
    } catch {
      // Keep the rows. Another unlock or subsequent launch can read them.
      Self.watchDiscardLog.error(
        "Watch discard outbox unreadable: \(error.localizedDescription, privacy: .private)")
    }
  }

  private static let watchDiscardLog = Logger(
    subsystem: "dev.raoufabedini.forma", category: "watch")

  private func registerCommittedWatchDiscard(_ row: CommittedWatchDiscard, store: WorkspaceStore) {
    guard self.store === store else { return }
    guard watchDiscardRows[row.id] == nil else { return }
    watchDiscardRows[row.id] = row
    // Mark the discard owed synchronously before sign-out or another workout
    // can try to finish the same recording. The radio send can happen later.
    guard watch.registerCommittedDiscard(row) else { return }
    Task { [weak self] in
      guard let self, self.store === store else { return }
      await self.watch.deliverCommittedDiscard(row.recording)
    }
  }

  private func acknowledgeCommittedWatchDiscards(recording: WatchRecordingKey) {
    guard let store else { return }
    let matching = watchDiscardRows.values.filter { $0.recording.relation(to: recording) == .same }
    guard !matching.isEmpty else { return }
    Task { [weak self] in
      for row in matching {
        guard let self, self.store === store else { return }
        do {
          try await store.acknowledgeWatchDiscard(row.id, recording: recording)
          if self.store === store { self.watchDiscardRows.removeValue(forKey: row.id) }
        } catch {
          Self.watchDiscardLog.error(
            "Watch discard acknowledgement not stored: \(error.localizedDescription, privacy: .private)"
          )
        }
      }
    }
  }

  private func rollBackWatchVeto(
    _ newlyStaged: Bool, discard: CommittedWatchDiscard?, store: WorkspaceStore
  ) async {
    guard newlyStaged, let discard,
      (try? await store.hasCommittedWatchDiscard(discard.id)) == false
    else { return }
    watch.rollBackStagedSaveVeto(for: discard.recording)
  }

  /// Cached when the routines change; views read it several times per render.
  private(set) var routines: [Routine] = []
  private(set) var history: [WorkoutSession] = []
  static var now: Double { Date.now.timeIntervalSince1970 * 1_000 }

  func exercise(_ id: String) -> Exercise? { exercisesByID[id] }

  #if DEBUG
    /// Tests that commit engine changes without a launch supply the catalogue.
    func useCatalogForTesting(_ catalog: [Exercise]) {
      self.catalog = catalog
      exercisesByID = Dictionary(
        catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }
  #endif

  private func rebuildHistory() {
    history = (workspace?.history ?? []).map { (session: $0, date: TrainingDate.date($0)) }
      .sorted { $0.date > $1.date }.map(\.session)
  }

  nonisolated static func resource<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
      throw AppFailure(
        "A bundled training resource is missing. Rebuild the app resources; your saved data has not been replaced."
      )
    }
    return try JSONDecoder().decode(type, from: Data(contentsOf: url))
  }

  /// Everything the first screen needs, prepared away from the main thread.
  private struct LaunchPayload: Sendable {
    let catalog: [Exercise]
    let selectable: [Exercise]
    let exercisesByID: [String: Exercise]
    let guestStore: WorkspaceStore
    /// The store the first screen edits: the guest store, or the member's.
    let store: WorkspaceStore
    /// Nil only for a signed-in member whose copy has not been downloaded yet.
    let workspace: Workspace?
    let seed: Workspace
    let account: AccountEnvironment?
    let directory: URL
  }

  /// Startup work shows in Instruments under Points of Interest.
  nonisolated private static let signposter = OSSignposter(
    subsystem: "dev.raoufabedini.forma", category: .pointsOfInterest)

  func load() async {
    await load(continuingStartFresh: false)
  }

  private func load(continuingStartFresh: Bool) async {
    guard !loading, workspace == nil,
      recoveryOperation == nil || (continuingStartFresh && recoveryOperation == .startingFresh)
    else { return }
    if launched {
      // Launch already ran. Only a store that failed to reopen afterwards (the
      // guest store after a sign-out) is opened again here.
      if loadFailure != nil, accountGate == nil { await reopenGuestStore() }
      return
    }
    // A background launch from the Watch or a Lock Screen button while the
    // training can't be read (not unlocked since a restart, or an earlier
    // build's Complete-protected files on a locked iPhone): wait for unlock
    // rather than report a failure, which would also end the running Live
    // Activity. After the first unlock the store opens while locked.
    guard protectedDataAvailable() else {
      waitingForProtectedData = true
      syncWatchSetProgress()
      return
    }
    waitingForProtectedData = false
    loading = true
    defer { loading = false }
    loadFailure = nil
    launchRecovery = nil
    do {
      // Decoding the catalogue and opening SQLite took about half a second on
      // the main thread, blocking the first frame. Apple's launch guidance:
      // keep the main thread free to draw, and prepare data elsewhere.
      let payload = try await Self.prepareLaunch()
      // Launch moved the files' protection and rewrote the probe.
      LockedAccessProbe.shared.invalidate()
      preferencesURL = payload.directory.appendingPathComponent("presentation.json")
      loadPreferences()
      exercisesByID = payload.exercisesByID
      catalog = payload.catalog
      selectableExercises = payload.selectable
      guestStore = payload.guestStore
      store = payload.store
      seedWorkspace = payload.seed
      dataDirectory = payload.directory
      accountEnvironment = payload.account
      account.attach(payload.account)
      if let restored = payload.account?.restored {
        activeMember = restored.id
        accountGate = payload.workspace == nil ? .loading : nil
        startSync(profile: restored, store: payload.store, initial: false)
      }
      widgets.configure(directory: payload.directory, owner: widgetOwnerIdentity)
      launched = true
      workspace = payload.workspace
      // WatchConnectivity activation isn't needed for the first frame.
    } catch {
      // Failed while the iPhone is locked (it locked while launch ran, or a
      // locked launch the probe allowed couldn't open a file): the same wait
      // as above, never the recovery screen. On unlock launch runs again, and
      // a store that really can't be read is reported then.
      guard deviceUnlocked() else {
        waitingForProtectedData = true
        syncWatchSetProgress()
        return
      }
      widgets.publishUnavailable()
      if let failure = error as? StoreOpenFailure {
        launchRecovery = StoreRecovery(store: failure.store, catalog: failure.catalog)
      }
      loadFailure = Self.launchFailureMessage(error)
    }
  }

  /// "Try again" after the guest store failed to reopen once launch had run.
  private func reopenGuestStore() async {
    guard activeMember == nil, let store, let seedWorkspace else { return }
    guard protectedDataAvailable() else { return }
    loading = true
    defer { loading = false }
    do {
      let opened = try await store.load(seed: seedWorkspace)
      loadFailure = nil
      workspace = opened
    } catch {
      loadFailure = Self.launchFailureMessage(error)
    }
  }

  /// The launch failure screen's text: what happened in FORMA's words, never a
  /// save message (nothing was being changed) or the system's own wording.
  nonisolated static func launchFailureMessage(_ error: any Error) -> String {
    let underlying = (error as? StoreOpenFailure)?.underlying ?? error
    let kept = "Nothing on this iPhone has been replaced or deleted."
    switch underlying {
    case FormaError.corruptStore:
      return
        "Your saved training couldn't be read. The original is kept on this iPhone and has not been replaced with starter data."
    case FormaError.unsupportedVersion, FormaError.unsupportedStoreSchema:
      return
        "Your saved training was written by a newer version of FORMA. Update FORMA from the App Store. \(kept)"
    case let failure as AppFailure:
      return failure.message
    case is DecodingError:
      return
        "FORMA's built-in exercise list couldn't be read. Reinstall FORMA; your saved training has not been touched."
    default:
      return "FORMA couldn't open the training saved on this iPhone. \(kept) Try again."
    }
  }

  @concurrent
  nonisolated private static func prepareLaunch() async throws -> LaunchPayload {
    let state = signposter.beginInterval("Prepare training space")
    defer { signposter.endInterval("Prepare training space", state) }
    let catalog: [Exercise] = try resource("catalog", as: [Exercise].self)
    let seed: Workspace = try resource("seed-workspace", as: Workspace.self)
    let directory = try dataDirectory()
    let guestURL = directory.appendingPathComponent(guestStoreName)
    let guestStore: WorkspaceStore
    do {
      guestStore = try WorkspaceStore(url: guestURL, catalog: catalog)
    } catch {
      throw StoreOpenFailure(store: guestURL, catalog: catalog, underlying: error)
    }
    // A test launch never reads or writes the Keychain session.
    let testing = LaunchIsolation.current.usesMemorySession
    let account = await AccountEnvironment.make(directory: directory, testing: testing)
    var store = guestStore
    var workspace: Workspace?
    if let account, let restored = account.restored {
      // Signed in at the last launch: open the member's own saved copy, offline.
      do {
        let opened = try await openMemberStore(
          directory: account.storage.directory, member: restored.id, catalog: catalog)
        store = opened.store
        workspace = opened.downloaded ? opened.workspace : nil
      } catch {
        let url = WorkspaceStore.memberStoreURL(
          directory: account.storage.directory, memberReference: restored.id)
        throw StoreOpenFailure(store: url, catalog: catalog, underlying: error)
      }
    } else {
      do {
        workspace = try await guestStore.load(seed: seed)
      } catch {
        throw StoreOpenFailure(store: guestURL, catalog: catalog, underlying: error)
      }
    }
    protectFiles(in: directory)
    return LaunchPayload(
      catalog: catalog,
      selectable: catalog.filter(\.selectable),
      exercisesByID: Dictionary(
        catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
      guestStore: guestStore, store: store, workspace: workspace, seed: seed, account: account,
      directory: directory)
  }

  /// The guest store's file in the data directory.
  nonisolated static let guestStoreName = "workspace.sqlite"

  /// Where `dataDirectory()` is, without creating anything.
  nonisolated static func dataDirectoryLocation() -> URL? {
    guard
      let support = try? FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
    else { return nil }
    return support.appendingPathComponent(LaunchIsolation.current.directoryName, isDirectory: true)
  }

  nonisolated private static func dataDirectory() throws -> URL {
    let support = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    let isolation = LaunchIsolation.current
    var directory = support.appendingPathComponent(isolation.directoryName, isDirectory: true)
    #if DEBUG
      // Only the UI-test partition can be reset by an argument; the member's
      // real training never can.
      if isolation == .uiTests,
        ProcessInfo.processInfo.arguments.contains("--reset-workspace"),
        FileManager.default.fileExists(atPath: directory.path)
      {
        try FileManager.default.removeItem(at: directory)
      }
    #endif
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true,
      attributes: [.protectionKey: StoreProtection.level])
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try directory.setResourceValues(values)
    return directory
  }

  /// Puts the directory and everything in it in `StoreProtection.level`,
  /// which moves an earlier build's Complete-protected files. Best effort and
  /// never fatal: an item it can't change stays protected as it was, and is
  /// tried again at the next launch.
  nonisolated static func protectFiles(in directory: URL) {
    StoreProtection.apply(to: directory)
  }

  /// `reportingFailure: false` is for background writes nobody asked for (the
  /// Watch's final reading): they retry on their own rather than raise an alert.
  @discardableResult
  func commit(
    forActiveSession expectedSessionID: String? = nil,
    forDisplayedRest expectedRest: RestControlTarget? = nil,
    forOwnerEpoch expectedOwnerEpoch: String? = nil,
    reportingFailure: Bool = true,
    watchDiscard: CommittedWatchDiscard? = nil,
    watchSummaryRecording: WatchRecordingKey? = nil,
    _ change: (inout Workspace) throws -> Void
  ) async -> Bool {
    let owner = storeIdentity
    pendingMutations += 1
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      pendingMutations -= 1
    }
    // A task created by a dismissed guest/member screen can be queued behind
    // a store switch. It must never apply its edit to the next owner's data.
    guard owner == storeIdentity, var candidate = workspace, let store else { return false }
    if let expectedRest {
      // A replacement rest can have the same paused length. Bind the press to
      // the saved revision the dock drew, checked only after any queued saves.
      guard expectedRest.owner == owner, expectedRest.revision == candidate.revision,
        expectedRest.sessionID == candidate.active?.id
      else { return false }
    }
    // Live Activity actions can also outlive a reset or consent change without a member switch.
    // Recheck their epoch after the queue, before touching either canonical or persisted data.
    if let expectedOwnerEpoch {
      guard !expectedOwnerEpoch.isEmpty, expectedOwnerEpoch == widgets.epoch else { return false }
    }
    var stagedVeto = false
    do {
      if let expectedSessionID, candidate.active?.id != expectedSessionID {
        throw AppFailure("This workout has changed. Reopen your active session before editing it.")
      }
      let revision = candidate.revision
      try change(&candidate)
      // Unchanged fenced controls do not need another durable revision.
      if expectedOwnerEpoch != nil || expectedRest != nil, candidate == workspace { return false }
      if let watchDiscard { stagedVeto = try watch.stageSaveVeto(for: watchDiscard.recording) }
      // A signed-in store records "not yet sent" in the same transaction.
      let committed = try await store.save(
        candidate, expectedRevision: revision, markingDirty: activeMember != nil,
        watchDiscard: watchDiscard,
        watchSummaryRecording: watchSummaryRecording.flatMap { watch.wasDiscarded($0) ? nil : $0 })
      if let watchDiscard { registerCommittedWatchDiscard(watchDiscard, store: store) }
      workspace = committed
      // Skip the write when already nil: it would invalidate every view that
      // reads the message (the root alert) on each logged set.
      if errorMessage != nil { errorMessage = nil }
      // Saved on the phone first; sending to the account never delays this.
      sendAfterCommit()
      return true
    } catch {
      await rollBackWatchVeto(stagedVeto, discard: watchDiscard, store: store)
      if case FormaError.conflictingRevision = error {
        // The account's newer copy replaced this store while the screen held an
        // older revision: show the current copy before anything else is saved.
        Task { await reloadWorkspaceFromStore() }
      }
      guard reportingFailure else { return false }
      errorMessage = Self.failureMessage(
        "This change was not saved. Your last saved workout is intact.", error)
      haptic(.failed)
      return false
    }
  }

  struct RestControlTarget {
    let owner: String
    let revision: Int
    let sessionID: String
  }

  enum RestControl {
    case pause, resume, addFifteen, skip, dismiss
  }

  func applyRestControl(_ control: RestControl, target: RestControlTarget) async {
    var feedback: FormaHaptic?
    let saved = await commit(forDisplayedRest: target) { value in
      switch control {
      case .pause:
        value = try WorkoutEngine.pauseRest(in: value, now: Self.now)
        feedback = .stopped
      case .resume:
        value = try WorkoutEngine.resumePausedRest(in: value, now: Self.now)
        feedback = .started
      case .addFifteen:
        value = try WorkoutEngine.adjustRest(in: value, by: 15, now: Self.now)
        feedback = .increased
      case .skip, .dismiss:
        value = try WorkoutEngine.skipRest(in: value)
        if control == .skip { feedback = .stopped }
      }
    }
    if saved, let feedback { haptic(feedback) }
  }

  /// Plays `kind` once, if haptics are on. Call it after the change it
  /// confirms has happened, never before.
  func haptic(_ kind: FormaHaptic) {
    hapticEvent = FormaHapticEvent(kind: kind)
  }

  /// Start buttons come here. With a paired Apple Watch the start sheet waits
  /// for its Start button; without one, the workout starts on this iPhone.
  func requestStart(_ routine: Routine) async {
    guard let workspace else { return }
    do {
      let request = try WorkoutStart(
        source: routine, restSeconds: workspace.profile.restSeconds,
        owner: storeIdentity, epoch: widgets.epoch)
      await requestStart(request)
    } catch {
      reportFailure("Review your routine", WorkoutStart.changed)
    }
  }

  func requestStart(_ request: WorkoutStart) async {
    guard !checkingWatchForStart, pendingStart == nil,
      request.owner == storeIdentity, request.epoch == widgets.epoch
    else { return }
    if workspace?.active != nil {
      receipt = nil
      workoutPresented = true
      return
    }
    watch.reset()
    checkingWatchForStart = true
    defer { checkingWatchForStart = false }
    await restoreCommittedWatchDiscards()
    await watch.refresh()
    guard request.owner == storeIdentity, request.epoch == widgets.epoch else { return }
    guard request.matches(workspace, owner: storeIdentity, epoch: widgets.epoch) else {
      reportFailure("Review your routine", WorkoutStart.changed)
      return
    }
    if watch.availability.hasPairedWatch {
      pendingStart = request
    } else {
      await start(request, alongside: nil, requiresSheet: false, linkWatch: false)
    }
  }

  @discardableResult
  func approveWatchLink(for request: WorkoutStart) -> Bool {
    guard pendingStart?.id == request.id, workspace?.active == nil,
      request.matches(workspace, owner: storeIdentity, epoch: widgets.epoch)
    else { return false }
    approvedWatchLink = request.id
    return true
  }

  func startPending(
    _ request: WorkoutStart, alongside selectedWatch: WatchStartTarget?, fromWatch: Bool = false
  ) async {
    guard pendingStart?.id == request.id, request.owner == storeIdentity,
      request.epoch == widgets.epoch
    else { return }
    let link = fromWatch || selectedWatch != nil
    if link {
      guard approvedWatchLink == request.id else { return }
    } else {
      // A phone-only tap withdraws an earlier invitation, even if a Watch
      // callback is already waiting for the database gate.
      approvedWatchLink = nil
    }
    await start(request, alongside: selectedWatch, requiresSheet: true, linkWatch: link)
  }

  struct WatchStartTarget {
    let instance: UUID
    let recording: WatchRecordingKey?

    func matches(_ live: WatchStartTarget) -> Bool {
      if let recording {
        return live.recording.map { recording.relation(to: $0) == .same } ?? false
      }
      return instance == live.instance
    }
  }

  var watchStartTarget: WatchStartTarget? {
    let recording = watch.followedRecording
    guard watch.isFollowingLiveRecording, let instance = watch.followedInstance,
      !watch.isOwedAnEnd(recording: recording, instance: instance)
    else { return nil }
    return WatchStartTarget(instance: instance, recording: recording)
  }

  private func start(
    _ request: WorkoutStart, alongside selectedWatch: WatchStartTarget?,
    requiresSheet: Bool, linkWatch: Bool
  ) async {
    if workspace?.active != nil {
      receipt = nil
      presentWorkout()
      return
    }
    let routine = request.routine
    var startedSessionID: String?
    if await commit(
      forOwnerEpoch: request.epoch,
      { value in
        guard !requiresSheet || pendingStart?.id == request.id,
          !linkWatch || approvedWatchLink == request.id
        else { return }
        guard request.matches(value, owner: storeIdentity, epoch: widgets.epoch)
        else { throw AppFailure(WorkoutStart.changed) }
        guard value.active == nil else { return }
        let session = try WorkoutEngine.start(
          routine: routine, now: Self.now, restSeconds: value.profile.restSeconds, catalog: catalog)
        startedSessionID = session.id
        value.active = session
      })
    {
      receipt = nil
      guard let id = startedSessionID, workspace?.active?.id == id else {
        presentWorkout()
        return
      }
      watchEndNotice = nil
      lastBoundWatchEnd = nil
      markedInstance = nil
      // A different recording can appear while SQLite saves. Only the
      // recording chosen when Start was offered may be linked to this workout.
      if let selectedWatch, let live = watchStartTarget, selectedWatch.matches(live) {
        watchRecording.remember(id, recording: live.recording)
        markedInstance = live.instance
        syncWatchSetProgress()
      }
      haptic(.started)
      presentWorkout()
    }
  }

  /// A full-screen cover can't present while the start sheet is still
  /// dismissing, so it opens once the sheet has gone.
  private func presentWorkout() {
    if pendingStart != nil {
      presentWorkoutAfterSheet = true
      pendingStart = nil
    } else {
      workoutPresented = true
    }
  }

  func startSheetDismissed() {
    watch.cancelWaiting()
    if presentWorkoutAfterSheet {
      presentWorkoutAfterSheet = false
      workoutPresented = true
    }
  }

  /// A workout may affect only its own recording. Before its first Watch
  /// snapshot the original mirror instance is the only binding available.
  private func boundWatchTarget(for sessionID: String) -> (
    recording: WatchRecordingKey?, instance: UUID?
  )? {
    guard watchRecording.isRecording(sessionID) else { return nil }
    if let recording = watchRecording.recording(for: sessionID) { return (recording, nil) }
    guard let markedInstance, markedInstance == watch.followedInstance,
      watch.isFollowingLiveRecording
    else { return nil }
    if let recording = watch.followedRecording { return (recording, nil) }
    return (nil, markedInstance)
  }

  /// A nearby recording can belong to a different workout. Never show its
  /// heart rate or energy inside a phone-only session.
  var showsLinkedWatchReadings: Bool {
    guard let id = workspace?.active?.id, let target = boundWatchTarget(for: id) else {
      return false
    }
    if let recording = target.recording {
      return watch.followedRecording?.relation(to: recording) == .same
    }
    return target.instance != nil && target.instance == watch.followedInstance
  }

  func willRequestWatchEnd(for session: WorkoutSession) -> Bool {
    boundSavedWatchEnd(for: session) == nil && boundWatchTarget(for: session.id) != nil
  }

  /// Discarding the FORMA workout discards the Watch recording too. A discard
  /// the Watch didn't get is shown at the app root (`watch.unsentEnd`).
  func discardActive(expecting basis: WorkoutDraftBasis? = nil) async -> Bool {
    guard let id = workspace?.active?.id,
      basis?.matches(workspace, generation: workoutReloadGeneration) != false
    else { return false }
    // The Watch may have ended (and saved) this recording already: it can't
    // be asked to discard it, and the person is told it may be in Health.
    let watchSaved = workspace?.active.flatMap { boundSavedWatchEnd(for: $0) } != nil
    let target = boundWatchTarget(for: id)
    let durable =
      watchSaved
      ? nil
      : target?.recording.map {
        CommittedWatchDiscard(sessionID: id, recording: $0, requestedAt: .now)
      }
    let discarded = await commit(forActiveSession: id, watchDiscard: durable) { value in
      try requireWorkoutBasis(basis, in: value)
      value.active = nil
    }
    guard discarded else { return false }
    watchEndNotice = nil
    watchEndedRequest = nil
    lastBoundWatchEnd = nil
    if watchSaved { watch.reportEndedBeforeDiscard() }
    if !watchSaved, durable == nil, let target {
      await watch.end(
        save: false, recordingExpected: true, expectedRecording: target.recording,
        expectedInstance: target.instance)
    }
    // The workout is gone; an end the Watch didn't get stays in the marker.
    watchRecording.forget(id)
    return true
  }

  /// `ended`: the Watch already ended the recording this workout was logged
  /// alongside, so nothing is asked of it and its final numbers go in with
  /// the workout. Without it, a recording of this workout that is known to
  /// have ended is found from `lastBoundWatchEnd`.
  @discardableResult
  func finish(
    afterWatchEnd given: WatchEndEvent? = nil, expecting basis: WorkoutDraftBasis? = nil,
    watchRequestID: UUID? = nil, editorReady: () -> Bool = { true }
  ) async -> Bool {
    guard let active = workspace?.active,
      basis?.matches(workspace, generation: workoutReloadGeneration) != false,
      editorReady()
    else { return false }
    let id = active.id
    // iOS may have woken the app only to deliver the Watch's note: keep it
    // awake until the workout is saved.
    let allowance = BackgroundAllowance(name: "forma.watch.finish")
    defer { allowance.end() }
    // Only a workout still logged alongside that recording.
    if let given, !isLoggedAlongside(given, active) { return false }
    let ended = given ?? boundSavedWatchEnd(for: active)
    let target = boundWatchTarget(for: id)
    let recording = ended?.recording ?? target?.recording
    // Finish on the iPhone saves the sets immediately. Only the Watch's confirmed
    // save can add its summary, even when it arrives after an app relaunch.
    let waitingForSummary = ended?.summary == nil && recording?.isKnown == true ? recording : nil
    if await commit(
      forActiveSession: id, reportingFailure: watchRequestID == nil,
      watchSummaryRecording: waitingForSummary,
      { value in
        try requireWorkoutBasis(basis, in: value)
        if let watchRequestID {
          guard let request = watchEndedRequest, request.id == watchRequestID,
            let current = value.active, isLoggedAlongside(request.event, current)
          else { throw CancellationError() }
        }
        guard editorReady() else {
          throw AppFailure("Keep your newest edits before finishing this workout.")
        }
        let summary = ended.flatMap { event in
          event.discarded || watch.wasDiscarded(event.recording) ? nil : event.summary
        }
        value = try WorkoutEngine.finish(value, now: Self.now, catalog: catalog, watch: summary)
      })
    {
      receipt = workspace?.history.first { $0.id == id }
      // The Watch ends its recording and saves it to Apple Health. If it can't
      // be told (out of range, or this app was relaunched and lost the
      // session), `watch.unsentEnd` says so at the app root, and the marker
      // keeps it across a relaunch.
      // Never asked again once the Watch ended it: a recording that is live now
      // would be a different one.
      if ended == nil, boundSavedWatchEnd(for: active) == nil, let target {
        await watch.end(
          save: true, recordingExpected: true, expectedRecording: target.recording,
          expectedInstance: target.instance)
      }
      watchRecording.forget(id)
      watchEndNotice = nil
      lastBoundWatchEnd = nil
      watchEndedRequest = nil
      return true
    }
    if given != nil, watchRequestID == nil || watchEndedRequest?.id == watchRequestID {
      // The Watch ended its recording but this workout couldn't be finished
      // yet (a failed save, or the iPhone locked). The request is kept, and
      // the person is told: Finish workout under the strip tries again.
      watchEndNotice = Self.watchEndFinishFailedNotice
    }
    return false
  }

  private func queueWatchSummaryReceipt(
    recording: WatchRecordingKey, summary: WorkoutWatchSummary?
  ) {
    guard recording.isKnown else { return }
    pendingWatchSummaryReceipts.append(
      WatchSummaryReceipt(recording: recording, summary: summary, store: store))
    if workspace == nil, store == nil, !launched {
      // A WatchConnectivity receipt can launch the process without a scene.
      // Open training while iOS still allows work on this receipt.
      let allowance = BackgroundAllowance(name: "forma.watch.open-summary")
      Task {
        defer { allowance.end() }
        await finishOpening()
        await applyWatchSummaryReceipts()
      }
    } else {
      Task { await applyWatchSummaryReceipts() }
    }
  }

  /// The same gate as Finish: a receipt racing SQLite sees the committed
  /// binding. Scope queued work to the store that was open when it arrived.
  private func applyWatchSummaryReceipts() async {
    guard !applyingWatchSummaryReceipts, !pendingWatchSummaryReceipts.isEmpty, workspace != nil
    else { return }
    applyingWatchSummaryReceipts = true
    let allowance = BackgroundAllowance(name: "forma.watch.summary")
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      allowance.end()
      applyingWatchSummaryReceipts = false
    }
    guard workspace != nil, let store else { return }
    var deferred: [WatchSummaryReceipt] = []
    while !pendingWatchSummaryReceipts.isEmpty {
      var watchReceipt = pendingWatchSummaryReceipts.removeFirst()
      guard watchReceipt.store == nil || watchReceipt.store === store else { continue }
      watchReceipt.store = store
      if let active = workspace?.active, let marked = watchRecording.recording(for: active.id),
        marked.relation(to: watchReceipt.recording) == .same
      {
        // Watch-led Finish can still be waiting for the screen to save what
        // the person typed. Keep the receipt until the workout leaves active.
        deferred.append(watchReceipt)
        continue
      }
      do {
        if let saved = try await store.applyWatchSummaryReceipt(
          recording: watchReceipt.recording, summary: watchReceipt.summary,
          markingDirty: activeMember != nil)
        {
          // The receipt updates history from the current store. It can also
          // carry an account replacement that the editor has yet to see.
          installReloadedWorkspace(saved)
          if let id = receipt?.id { receipt = saved.history.first { $0.id == id } }
          sendAfterCommit()
        }
      } catch {
        // First unlock or the next foreground visit can retry without losing
        // the recording's binding or reporting an error the user cannot fix here.
        deferred.append(watchReceipt)
      }
    }
    pendingWatchSummaryReceipts = deferred
  }

  func exportData() throws -> Data {
    guard let workspace else { throw AppFailure("Your workspace is still opening.") }
    return try WorkspaceExport.encode(workspace)
  }

  func deleteLocalData() async {
    pendingMutations += 1
    await mutationGate.acquire()
    defer {
      mutationGate.release()
      pendingMutations -= 1
    }
    // Signed in, the open store is the member's synced copy: resetting it would
    // empty the account. Deleting an account's data goes through account deletion.
    guard activeMember == nil, let workspace, let store else { return }
    let watchSaved = workspace.active.flatMap { boundSavedWatchEnd(for: $0) } != nil
    let target = workspace.active.flatMap { boundWatchTarget(for: $0.id) }
    let durable = workspace.active.flatMap { active in
      watchSaved
        ? nil
        : target?.recording.map {
          CommittedWatchDiscard(sessionID: active.id, recording: $0, requestedAt: .now)
        }
    }
    var stagedVeto = false
    do {
      if let durable { stagedVeto = try watch.stageSaveVeto(for: durable.recording) }
      let emptied = try await store.reset(
        expectedRevision: workspace.revision, watchDiscard: durable)
      if let durable { registerCommittedWatchDiscard(durable, store: store) }
      self.workspace = emptied
      receipt = nil
      workoutPresented = false
      errorMessage = nil
      if watchSaved { watch.reportEndedBeforeDiscard() }
      if !watchSaved, durable == nil, let target {
        await watch.end(save: false, recordingExpected: true, expectedInstance: target.instance)
      }
      watchRecording.forget()
      // `reset` removed the preserved snapshot copies; a database set aside
      // by "Start with empty training" holds training too.
      if let dataDirectory {
        await Self.removeSetAside(
          for: dataDirectory.appendingPathComponent(Self.guestStoreName))
      }
    } catch {
      await rollBackWatchVeto(stagedVeto, discard: durable, store: store)
      // The reset is one transaction, so a failure leaves everything in place.
      reportFailure(
        "Couldn’t delete your training", "Nothing on this iPhone was deleted. Try again from You.")
    }
  }

  private func loadPreferences() {
    #if DEBUG
      // A review tour can start in either appearance without changing the
      // device or a previous workspace. This branch is absent from Release.
      if LaunchIsolation.current == .uiTests,
        ProcessInfo.processInfo.arguments.contains("--reset-workspace"),
        let value = ProcessInfo.processInfo.environment["FORMA_REVIEW_APPEARANCE"],
        let requested = AppearancePreference(rawValue: value), requested != .system
      {
        loadingPreferences = true
        appearance = requested
        loadingPreferences = false
        return
      }
    #endif
    guard let preferencesURL, let data = try? Data(contentsOf: preferencesURL),
      let preferences = try? JSONDecoder().decode(PresentationPreferences.self, from: data)
    else { return }
    loadingPreferences = true
    defer { loadingPreferences = false }
    hapticsEnabled = preferences.hapticsEnabled
    liveActivityEnabled = preferences.liveActivityEnabled ?? true
    motion = preferences.motion
    appearance = preferences.appearance
  }

  private func savePreferences() {
    guard !loadingPreferences, let preferencesURL else { return }
    do {
      let preferences = PresentationPreferences(
        hapticsEnabled: hapticsEnabled, liveActivityEnabled: liveActivityEnabled, motion: motion,
        appearance: appearance)
      try JSONEncoder().encode(preferences).write(
        to: preferencesURL, options: [.atomic, StoreProtection.writing])
    } catch {
      reportFailure(
        "Couldn’t save this setting",
        "The change applies now, but FORMA may go back to the previous setting the next time it opens. Try changing it again."
      )
    }
  }
}

// MARK: - Recovering a store that won't open

extension AppModel {
  enum RecoveryExportResult {
    case ready(RecoveryExport)
    /// No readable copy exists to hand over (the store file itself is gone).
    case nothingKept
    case failed
  }

  func reportMemberRecoveryNotice(_ notice: StoreSetAside.MemberNotice, for store: URL) {
    let message =
      notice == .confirmed
      ? "This iPhone’s copy of your account couldn’t be read. Unsynced changes couldn’t be recovered and weren’t sent. The unreadable copy is kept on this iPhone."
      : "This iPhone’s copy of your account couldn’t be read. If there were unsynced changes, they couldn’t be recovered and weren’t sent. The unreadable copy is kept on this iPhone."
    presentedRecoveryNotice = (store, message)
    reportFailure("Some changes weren’t sent", message)
  }

  func dismissFailureAlert() {
    if let notice = presentedRecoveryNotice, errorMessage == notice.message {
      presentedRecoveryNotice = nil
      do { try StoreSetAside.acknowledgeMemberNotice(for: notice.store) } catch {
        Logger(subsystem: "dev.raoufabedini.forma", category: "storage").error(
          "Member recovery notice remains on disk: \(error.localizedDescription, privacy: .private)"
        )
      }
    }
    errorMessage = nil
  }

  /// Copies of what this iPhone kept for the store that failed to open, in a
  /// fresh temporary folder for the share sheet. Nothing in the store changes.
  func prepareRecoveryExport() async -> RecoveryExportResult {
    guard !loading, recoveryOperation == nil else { return .failed }
    guard let launchRecovery else { return .nothingKept }
    recoveryOperation = .exporting
    defer { recoveryOperation = nil }
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
      "FORMA-Recovery-\(UUID().uuidString)", isDirectory: true)
    do {
      let files = try await Self.recoveryCopies(launchRecovery, into: folder)
      guard !files.isEmpty else {
        try? FileManager.default.removeItem(at: folder)
        return .nothingKept
      }
      return .ready(RecoveryExport(folder: folder, files: files))
    } catch {
      try? FileManager.default.removeItem(at: folder)
      return .failed
    }
  }

  /// "Start with empty training": the unreadable store is renamed and kept
  /// beside the new one, then launch runs again. A guest gets the starter
  /// workspace; a member's copy downloads again from the account. The renamed
  /// files go with Delete local data (guest) or removing the saved copy
  /// (member); see `StoreSetAside` for how an interrupted archive is resumed.
  func startFresh() async {
    guard let launchRecovery, !launched, !loading, recoveryOperation == nil else { return }
    recoveryOperation = .startingFresh
    defer { recoveryOperation = nil }
    do {
      try await Self.setAside(launchRecovery)
    } catch {
      loadFailure =
        "FORMA couldn’t finish archiving the unreadable training. Try again."
      return
    }
    self.launchRecovery = nil
    await load(continuingStartFresh: true)
  }

  @concurrent
  nonisolated private static func recoveryCopies(
    _ recovery: StoreRecovery, into folder: URL
  ) async throws -> [URL] {
    try await StoreRecovery.exportCopies(
      of: recovery.store, catalog: recovery.catalog, into: folder)
  }

  @concurrent
  nonisolated private static func setAside(_ recovery: StoreRecovery) async throws {
    try StoreSetAside.setAside(
      recovery.store, stamp: Int(Date.now.timeIntervalSince1970),
      memberNotice: recovery.isMemberCopy ? .possible : nil)
  }

  /// Best effort: the deletion itself has committed. A copy left behind is
  /// removed by the next Delete local data.
  @concurrent
  nonisolated private static func removeSetAside(for store: URL) async {
    do { try StoreSetAside.removeSetAside(for: store) } catch {
      Logger(subsystem: "dev.raoufabedini.forma", category: "storage")
        .error("Set-aside copy not removed: \(error.localizedDescription, privacy: .private)")
    }
  }
}

/// A store that couldn't be opened at launch, with what went wrong.
struct StoreOpenFailure: Error {
  let store: URL
  let catalog: [Exercise]
  let underlying: any Error
}

/// The store the launch failure screen can export and set aside.
struct StoreRecovery: Sendable {
  let store: URL
  let catalog: [Exercise]

  /// A signed-in member's saved copy, which downloads again from the account.
  var isMemberCopy: Bool { store.lastPathComponent.hasPrefix("member-") }

  /// Writes, into `folder`: the last good save as an ordinary FORMA backup (it
  /// imports on the website), each preserved copy of a snapshot that couldn't
  /// be read, and, only when neither exists, the original SQLite file family.
  /// SQLite may recover or migrate files on open, so open a private working copy.
  static func exportCopies(of store: URL, catalog: [Exercise], into folder: URL) async throws
    -> [URL]
  {
    let files = FileManager.default
    try files.createDirectory(
      at: folder, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    let evidence = folder.appendingPathComponent("evidence", isDirectory: true)
    let working = folder.appendingPathComponent("working", isDirectory: true)
    try files.createDirectory(
      at: evidence, withIntermediateDirectories: false,
      attributes: [.protectionKey: FileProtectionType.complete])
    defer {
      try? files.removeItem(at: working)
      try? files.removeItem(at: evidence)
    }
    let filename = "FORMA training store.sqlite"
    let rawCopies = try StoreSetAside.copyForRecovery(
      store, to: evidence.appendingPathComponent(filename))
    var copies: [URL] = []
    func write(_ data: Data, as name: String) throws {
      let url = folder.appendingPathComponent(name)
      try data.write(to: url, options: [.atomic, .completeFileProtection])
      copies.append(url)
    }
    if rawCopies.contains(where: { $0.lastPathComponent == filename }),
      (try? files.copyItem(at: evidence, to: working)) != nil,
      let opened = try? WorkspaceStore(
        url: working.appendingPathComponent(filename), catalog: catalog),
      let previous = try? await opened.previousSnapshot(),
      let data = try? WorkspaceExport.encode(previous)
    {
      try write(data, as: "FORMA last good save.json")
    }
    let directory = store.deletingLastPathComponent()
    let prefix = store.lastPathComponent + ".recovery-"
    let listed = (try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil))
    let preserved = (listed ?? [])
      .filter {
        $0.lastPathComponent.hasPrefix(prefix) && WorkspaceStore.isLocalArtifact($0, for: store)
      }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
    for (index, file) in preserved.enumerated() {
      try write(Data(contentsOf: file), as: "FORMA unreadable save \(index + 1).json")
    }
    if copies.isEmpty {
      for file in rawCopies.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
        let destination = folder.appendingPathComponent(file.lastPathComponent)
        try files.moveItem(at: file, to: destination)
        copies.append(destination)
      }
    }
    return copies
  }
}

/// Files written for one share sheet. Deleted once the sheet closes.
struct RecoveryExport: Identifiable {
  let id = UUID()
  let folder: URL
  let files: [URL]

  func discard() { try? FileManager.default.removeItem(at: folder) }
}

/// Which data a launch may touch. DEBUG builds keep test runs away from the
/// member's real training and Keychain session: UI tests (`--ui-testing`) and
/// hosted unit tests (FORMAAppTests, which launch this app without arguments)
/// each get their own folder and an in-memory session (`usesMemorySession`,
/// passed to `AccountEnvironment.make(directory:testing:)`). Release builds are
/// always `.standard`.
enum LaunchIsolation: Equatable, Sendable {
  case standard, uiTests, hostedTests

  static let current: LaunchIsolation = {
    #if DEBUG
      return resolve(
        arguments: ProcessInfo.processInfo.arguments,
        environment: ProcessInfo.processInfo.environment)
    #else
      return .standard
    #endif
  }()

  static func resolve(arguments: [String], environment: [String: String]) -> LaunchIsolation {
    if arguments.contains("--ui-testing") { return .uiTests }
    // XCTest sets these in the host app it injects unit tests into.
    let hosted = ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"]
    if hosted.contains(where: { environment[$0] != nil }) { return .hostedTests }
    return .standard
  }

  var directoryName: String {
    switch self {
    case .standard: "FORMA"
    case .uiTests: "FORMA-UITests"
    case .hostedTests: "FORMA-AppTests"
    }
  }

  /// Test launches never read or write the Keychain session.
  var usesMemorySession: Bool { self != .standard }
}

/// Which active workout the Apple Watch was recording and which recording that
/// is, and a Finish or Discard the Watch never got. Opaque identifiers, times
/// and a yes or no only, in the app's defaults rather than the training
/// store, so a relaunch can still tell that Finish should
/// ask that recording, and no other, to stop, and that a recording the person
/// discarded must never be saved (review RN2-02).
///
/// One key (`watchRecordingSessionID`), a `WatchRecordingRecord`. Values an
/// earlier build wrote still read. Hosted XCTest runs keep it in memory and
/// never touch the app's real defaults.
@MainActor
final class WatchRecordingMarker {
  private let defaults: UserDefaults?
  private let key: String
  private var memory: String?

  init(
    defaults: UserDefaults? = WatchRecordingMarker.defaultStore(),
    key: String = "watchRecordingSessionID"
  ) {
    self.defaults = defaults
    self.key = key
  }

  /// Nil (memory only) for hosted unit tests; the app's defaults otherwise.
  nonisolated static func defaultStore(
    isolation: LaunchIsolation = .current
  ) -> UserDefaults? {
    isolation == .hostedTests ? nil : .standard
  }

  private var value: String? {
    get { defaults.map { $0.string(forKey: key) } ?? memory }
    set {
      guard let defaults else {
        memory = newValue
        return
      }
      if let newValue {
        defaults.set(newValue, forKey: key)
      } else {
        defaults.removeObject(forKey: key)
      }
    }
  }

  private var record: WatchRecordingRecord {
    get { value.flatMap(WatchRecordingRecord.init(stored:)) ?? WatchRecordingRecord() }
    set { value = newValue.stored() }
  }

  /// `recording` nil: the Watch hasn't said which recording yet.
  func remember(_ sessionID: String, recording: WatchRecordingKey?) {
    var record = record
    record.session = sessionID
    record.recording = recording?.isKnown == true ? recording : nil
    // A new binding: whatever ended before belongs to no workout of this one.
    record.endedRecording = nil
    record.endedDiscarded = nil
    record.endedHandled = nil
    self.record = record
  }

  /// The Watch said the recording this workout is logged alongside ended.
  /// Kept (with whether it was discarded, and no measurement) so a relaunch
  /// before the workout is finished knows the Watch has nothing left to be
  /// asked, and can finish the workout the person ended on the Watch. Only
  /// while a workout is bound, and gone with it (`forget`).
  func noteEnded(
    _ recording: WatchRecordingKey, discarded: Bool, fromOriginalInstance: Bool = false
  ) {
    var record = record
    guard record.session != nil, recording.isKnown else { return }
    if let bound = record.recording {
      guard bound.relation(to: recording) == .same else { return }
    } else {
      guard fromOriginalInstance else { return }
    }
    if let kept = record.endedRecording, kept.relation(to: recording) == .same,
      record.endedHandled == true
    {
      return
    }
    let bound = WatchRecordingKey(
      id: record.recording?.id ?? recording.id, start: record.recording?.start ?? recording.start)
    record.recording = bound
    record.endedRecording = bound
    record.endedDiscarded = discarded
    record.endedHandled = nil
    self.record = record
  }

  /// The app dealt with the end `noteEnded` kept: a launch must not act on it again.
  func markEndedHandled() {
    var record = record
    guard record.endedRecording != nil else { return }
    record.endedHandled = true
    self.record = record
  }

  /// What `noteEnded` kept, when the bound workout's recording is the one.
  func endedRecording(
    for sessionID: String
  ) -> (recording: WatchRecordingKey, discarded: Bool, handled: Bool)? {
    let record = record
    guard record.session == sessionID, let ended = record.endedRecording,
      record.recording?.relation(to: ended) == .same
    else { return nil }
    return (ended, record.endedDiscarded == true, record.endedHandled == true)
  }
  func isRecording(_ sessionID: String) -> Bool { record.session == sessionID }
  /// The workout the marker is bound to, whether or not it is open yet.
  var boundSessionID: String? { record.session }
  /// The recording `sessionID` was logged alongside, when it is known.
  func recording(for sessionID: String) -> WatchRecordingKey? {
    let record = record
    guard record.session == sessionID else { return nil }
    return record.recording
  }
  /// Forgets the workout. An end the Watch never got is kept.
  func forget(_ sessionID: String? = nil) {
    var record = record
    if let sessionID, record.session != sessionID { return }
    record.session = nil
    record.recording = nil
    record.endedRecording = nil
    record.endedDiscarded = nil
    record.endedHandled = nil
    self.record = record
  }

  /// The Finish or Discard requests the Watch never got (oldest first), and
  /// whether a report that a Discard never arrived is unread.
  var owedState: (ends: [OwedWatchEnd], reportUnread: Bool) {
    let record = record
    return (record.ends, record.discardReportUnread == true)
  }

  func keepOwedState(_ ends: [OwedWatchEnd], reportUnread: Bool) {
    var record = record
    record.ends = ends
    record.discardReportUnread = reportUnread ? true : nil
    self.record = record
  }

  /// The latest end the Watch never got. Setting it replaces them all (tests).
  var unsentEnd: (pending: PendingWatchEnd, acknowledged: Bool)? {
    get { record.ends.last.map { ($0.pending, $0.acknowledged) } }
    set {
      record.ends =
        newValue.map { [OwedWatchEnd(pending: $0.pending, acknowledged: $0.acknowledged)] } ?? []
    }
  }
}

extension AppModel {
  /// The root alert's title for the current `errorMessage`, or nil for the
  /// generic "Couldn’t save this change".
  var errorTitle: String? {
    guard let reportedFailure, reportedFailure.message == errorMessage else { return nil }
    return reportedFailure.title
  }

  /// Reports a failure the root alert shows with its own title, for a failure
  /// that is not a change being saved (a deletion, a setting, a sign-out).
  func reportFailure(_ title: String, _ message: String) {
    reportedFailure = ReportedFailure(title: title, message: message)
    errorMessage = message
  }

  /// `summary`, followed by the error's own explanation when FORMA wrote it.
  /// A system error's wording ("The operation couldn’t be completed.
  /// (NSCocoaErrorDomain …)") explains nothing to the person, so it is left out.
  nonisolated static func failureMessage(_ summary: String, _ error: any Error) -> String {
    guard let detail = ownWording(error), !detail.isEmpty, detail != summary else { return summary }
    return "\(summary) \(detail)"
  }

  /// A copy of the training that couldn't be prepared for export: FORMA's own
  /// explanation (the workspace is still opening), never a system error's
  /// wording (OPUS-04 F8).
  nonisolated static func exportFailureMessage(_ error: any Error) -> String {
    ownWording(error) ?? "The copy couldn’t be prepared. Try again."
  }

  /// The explanation of an error FORMA defines, or nil for a system error.
  nonisolated static func ownWording(_ error: any Error) -> String? {
    if let failure = error as? AppFailure { return failure.message }
    if let failure = error as? FormaError { return failure.errorDescription }
    return nil
  }
}

/// A failure reported with its own alert title.
struct ReportedFailure: Equatable {
  let title: String
  let message: String
}

struct AppFailure: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

enum MotionPreference: String, CaseIterable, Codable {
  case system = "System"
  case minimal = "Minimal"
  case off = "Off"
}
enum AppearancePreference: String, CaseIterable, Codable {
  case system = "System"
  case light = "Light"
  case dark = "Dark"
}
private struct PresentationPreferences: Codable {
  var hapticsEnabled: Bool
  /// Absent in files written before the Live Activity existed, which means on.
  var liveActivityEnabled: Bool?
  var motion: MotionPreference
  var appearance: AppearancePreference
}

/// Formatters are expensive to create, and history rebuilds and journal rows
/// call these once per session, so they are created once on the main actor.
@MainActor
enum TrainingDate {
  static let calendar = TrainingCalendar.calendar
  static func date(_ session: WorkoutSession) -> Date {
    TrainingCalendar.completionDate(session.date, startedAt: session.startedAt)
  }
  nonisolated static func parseUTC(_ text: String) -> Date? {
    TrainingCalendar.parseUTC(text)
  }
  private static var labelFormatters: [String: DateFormatter] = [:]
  static func label(_ date: Date, template: String = "d MMM") -> String {
    if let formatter = labelFormatters[template] { return formatter.string(from: date) }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_AU")
    formatter.timeZone = calendar.timeZone
    formatter.setLocalizedDateFormatFromTemplate(template)
    labelFormatters[template] = formatter
    return formatter.string(from: date)
  }
  static func completedThisWeek(_ history: [WorkoutSession], at now: Date = .now)
    -> [WorkoutSession]
  {
    guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
    return history.filter {
      let date = date($0)
      return date >= interval.start && date < interval.end && date <= now
    }
  }
}
