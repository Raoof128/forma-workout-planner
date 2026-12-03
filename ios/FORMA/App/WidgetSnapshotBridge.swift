import FORMACore
import FORMASurfaces
import Foundation
import Observation
import UIKit
import WidgetKit

/// Private preferences never enter the group container. Consent is scoped to the current owner.
@MainActor @Observable
final class WidgetSnapshotBridge {
  private struct Consent: Codable {
    var owner: String
    var epoch: String
    var sharing: Bool
  }

  private enum SnapshotRevocation: Equatable {
    case ownerSelection
    case explicitOptOut
  }

  private(set) var sharing = false
  private(set) var epoch = UUID().uuidString
  private var consentError: String?
  private var pendingRevocation: SnapshotRevocation?
  private var publicationError: String?
  var status: String? {
    switch pendingRevocation {
    case .ownerSelection:
      "The widget’s previous data couldn’t be cleared. FORMA will retry after unlock. Remove the widget to hide it now."
    case .explicitOptOut:
      "The widget’s previous data couldn’t be cleared. Unlock your iPhone and try again. Remove the widget to hide it now."
    case nil:
      consentError ?? publicationError
    }
  }
  @ObservationIgnored private let writeConsent: (Data, URL) throws -> Void
  @ObservationIgnored private let removeConsent: (URL) throws -> Void
  @ObservationIgnored private let reloadTimelines: () -> Void
  @ObservationIgnored private let notifications: NotificationCenter
  @ObservationIgnored private let invalidateSnapshot:
    (SnapshotFileWriter, String, UInt64) throws
      -> Void
  /// Only touched on the main actor and in `deinit`, when nothing else can reference the bridge.
  @ObservationIgnored nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

  init(
    // The consent file is in the app's data directory, with the training's
    // protection (`StoreProtection`), so a launch on a locked iPhone reads it.
    // The snapshot in the App Group keeps Complete protection.
    writeConsent: @escaping (Data, URL) throws -> Void = {
      try $0.write(to: $1, options: [.atomic, StoreProtection.writing])
    },
    removeConsent: @escaping (URL) throws -> Void = {
      let values = try $0.resourceValues(forKeys: [.isRegularFileKey])
      guard values.isRegularFile == true else { throw CocoaError(.fileWriteNoPermission) }
      try FileManager.default.removeItem(at: $0)
    },
    reloadTimelines: @escaping () -> Void = {
      // A hosted unit-test run must not make the real widget reload.
      guard LaunchIsolation.current != .hostedTests else { return }
      WidgetCenter.shared.reloadTimelines(ofKind: TrainingSnapshot.kind)
    },
    notifications: NotificationCenter = .default,
    writer: SnapshotFileWriter? = nil,
    invalidateSnapshot: @escaping (SnapshotFileWriter, String, UInt64) throws -> Void = {
      try $0.invalidate(epoch: $1, sequence: $2)
    }
  ) {
    self.writeConsent = writeConsent
    self.removeConsent = removeConsent
    self.reloadTimelines = reloadTimelines
    self.notifications = notifications
    self.writer = writer
    self.invalidateSnapshot = invalidateSnapshot
  }

  deinit { observers.forEach(notifications.removeObserver) }
  @ObservationIgnored private var consent: Consent?
  @ObservationIgnored private var preferencesURL: URL?
  @ObservationIgnored private var writer: SnapshotFileWriter?
  @ObservationIgnored private var sequence: UInt64 = 0
  @ObservationIgnored private var publicationTask: Task<Void, Never>?
  @ObservationIgnored private var suppressPersonalPublication = false

  /// The group file uses Complete protection, so a widget read while the iPhone is locked fails
  /// and the extension shows a short-lived "updating" tile (see `TrainingTimelinePlan`). The
  /// extension retries on its own with a back-off (2, 5, 15, then 30 minutes by time since the
  /// last publish) because timeline reloads are budgeted; these two signals are not budgeted and
  /// make the first look after unlocking correct sooner when the app is alive to hear them.
  ///
  /// Trade-off, kept deliberately: Complete protection means the Lock Screen widget never has
  /// readable data while locked (it shows the privacy tile), and the Home Screen tile may show
  /// "updating" for up to the retry interval after an unlock that happened with the app suspended.
  /// `CompleteUntilFirstUserAuthentication` would remove that gap but also lets the widget read
  /// the file on a locked, already-unlocked-once device, which weakens the privacy guarantee.
  func observeProtectedDataAvailability() {
    guard observers.isEmpty else { return }
    for name in [
      UIApplication.protectedDataDidBecomeAvailableNotification,
      UIApplication.didBecomeActiveNotification,
    ] {
      observers.append(
        notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
          MainActor.assumeIsolated { self?.refreshAfterUnlockOrActivation() }
        })
    }
  }

  func configure(directory: URL, owner: String) {
    observeProtectedDataAvailability()
    preferencesURL = directory.appendingPathComponent("widget-consent.json")
    if let preferencesURL {
      do {
        consent = try JSONDecoder().decode(Consent.self, from: Data(contentsOf: preferencesURL))
      } catch { consent = nil }
    }
    prepareWriter()
    selectOwner(owner)
  }

  private func prepareWriter() {
    guard writer == nil else { return }
    let group = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: TrainingSnapshot.group)
    if let url = Self.snapshotURL(group: group, isolation: .current) {
      writer = SnapshotFileWriter(url: url)
    } else {
      publicationError = "Widgets are unavailable in this build. Your training is saved in the app."
    }
  }

  /// Where the widget snapshot is written. A hosted unit-test run writes to a
  /// temporary file, never the App Group file the real widget reads.
  nonisolated static func snapshotURL(group: URL?, isolation: LaunchIsolation) -> URL? {
    if isolation == .hostedTests {
      return FileManager.default.temporaryDirectory
        .appendingPathComponent("FORMA-AppTests", isDirectory: true)
        .appendingPathComponent(TrainingSnapshot.filename)
    }
    return group?.appendingPathComponent(TrainingSnapshot.filename)
  }

  func requestReload() {
    // A failed invalidation may leave the old snapshot readable after unlocking.
    guard pendingRevocation == nil else { return }
    reloadTimelines()
  }

  private func refreshAfterUnlockOrActivation() {
    if pendingRevocation == .ownerSelection {
      // Store switching can leave the workspace unavailable. The snapshot can be cleared
      // independently, and a successful retry requests a reload only after it is safe to read.
      _ = revokeSnapshot(epoch: epoch, reason: .ownerSelection)
    } else {
      requestReload()
    }
  }

  func publishUnavailable() {
    prepareWriter()
    publish(nil, unavailable: true)
  }

  func selectOwner(_ owner: String) {
    if consent?.owner != owner {
      consent = Consent(owner: owner, epoch: UUID().uuidString, sharing: false)
      suppressPersonalPublication = false
    }
    sharing = consent?.sharing ?? false
    epoch = consent?.epoch ?? UUID().uuidString
    if !sharing { _ = revokeSnapshot(epoch: epoch, reason: .ownerSelection) }
    if !persistConsent(), sharing {
      sharing = false
      _ = revokeSnapshot(epoch: epoch, reason: .ownerSelection)
    }
  }

  func setSharing(_ value: Bool, workspace: Workspace?) {
    guard let previous = consent else { return }
    let nextEpoch = value ? previous.epoch : UUID().uuidString
    if !value {
      suppressPersonalPublication = true
      let reason: SnapshotRevocation = sharing ? .explicitOptOut : .ownerSelection
      guard revokeSnapshot(epoch: nextEpoch, reason: reason) else { return }
    } else if let pendingRevocation {
      guard revokeSnapshot(epoch: nextEpoch, reason: pendingRevocation) else { return }
    }
    consent?.sharing = value
    consent?.epoch = nextEpoch
    if persistConsent() {
      sharing = value
    } else if !value, let preferencesURL {
      do {
        // Deletion is a durable fail-closed fallback if replacing the preference fails.
        try removeConsent(preferencesURL)
        sharing = false
        consentError = nil
      } catch {
        consent = previous
        sharing = previous.sharing
        consentError =
          "Sharing couldn’t be turned off on disk. Unlock your iPhone and try again. Remove the widget if you need to hide it now."
      }
    } else {
      consent = previous
      sharing = previous.sharing
    }
    epoch = consent?.epoch ?? UUID().uuidString
    if value && sharing {
      suppressPersonalPublication = false
      publish(workspace)
    }
  }

  /// Disk invalidation is synchronous. WidgetKit can still show a cached view until it reloads.
  private func revokeSnapshot(epoch: String, reason: SnapshotRevocation) -> Bool {
    guard let writer else { return false }
    publicationTask?.cancel()
    sequence += 1
    do {
      try invalidateSnapshot(writer, epoch, sequence)
      pendingRevocation = nil
      publicationError = nil
      reloadTimelines()
      return true
    } catch {
      pendingRevocation = reason
      return false
    }
  }

  @discardableResult
  private func persistConsent() -> Bool {
    guard let preferencesURL, let consent else { return false }
    do {
      try writeConsent(JSONEncoder().encode(consent), preferencesURL)
      consentError = nil
      return true
    } catch {
      consentError = "The widget privacy preference couldn’t be saved. Try again after unlocking."
      return false
    }
  }

  func publish(_ workspace: Workspace?, at now: Date = .now, unavailable: Bool = false) {
    guard let writer, pendingRevocation == nil else { return }
    guard !sharing || !suppressPersonalPublication || unavailable else { return }
    sequence += 1
    let publication = sequence
    let enabled = sharing
    let ownerEpoch = epoch
    publicationTask?.cancel()
    publicationTask = Task {
      // Up to10,000 saved dates must not be parsed on the input/UI actor.
      let snapshot =
        unavailable
        ? TrainingSnapshot.unavailable(at: now)
        : await Self.prepare(workspace, sharing: enabled, epoch: ownerEpoch, at: now)
      guard !Task.isCancelled, publication == sequence else { return }
      do {
        let published = try await writer.publish(snapshot, sequence: publication)
        guard publication == sequence else { return }
        if published { requestReload() }
        publicationError = nil
      } catch {
        if publication == sequence {
          publicationError =
            "Widgets couldn’t update. Your saved training is intact. Open FORMA after unlocking to retry."
        }
      }
    }
  }

  /// Only committed in-memory workspaces enter here. No drafts, Health data or sync credentials.
  @concurrent
  nonisolated private static func prepare(
    _ workspace: Workspace?, sharing: Bool, epoch: String,
    at now: Date
  ) async -> TrainingSnapshot {
    project(workspace, sharing: sharing, epoch: epoch, at: now)
  }

  nonisolated static func project(
    _ workspace: Workspace?, sharing: Bool, epoch: String, at now: Date
  )
    -> TrainingSnapshot
  {
    let midnight =
      TrainingCalendar.calendar.date(
        byAdding: .day, value: 1,
        to: TrainingCalendar.calendar.startOfDay(for: now)) ?? now.addingTimeInterval(3600)
    guard sharing else {
      return TrainingSnapshot(epoch: epoch, generatedAt: now, expiresAt: midnight, state: .hidden)
    }
    guard let workspace else {
      return TrainingSnapshot(
        epoch: epoch, generatedAt: now, expiresAt: midnight, state: .unavailable)
    }
    // The same "next session" Today offers: the routine after the last trained
    // one, so the widget and the app never disagree.
    // One date per session: history can hold thousands of workouts.
    var latest: (routineId: String?, date: Date)?
    for session in workspace.history {
      let date = TrainingCalendar.completionDate(session.date, startedAt: session.startedAt)
      if latest.map({ date > $0.date }) ?? true { latest = (session.routineId, date) }
    }
    let routine = NextRoutine.select(
      from: workspace.routines.filter { $0.archivedAt == nil }, preferredID: nil,
      lastRoutineID: latest?.routineId)
    let interval = TrainingCalendar.calendar.dateInterval(of: .weekOfYear, for: now)
    let completed = workspace.history.filter {
      let date = TrainingCalendar.completionDate($0.date, startedAt: $0.startedAt)
      guard let interval else { return false }
      return date >= interval.start && date < interval.end && date <= now
    }
    let weekdays = Set(
      completed.map {
        (TrainingCalendar.calendar.component(
          .weekday, from: TrainingCalendar.completionDate($0.date, startedAt: $0.startedAt)) + 5)
          % 7
      })
    let active = workspace.active.map { session in
      TrainingSnapshot.ActiveSummary(
        id: session.id, name: session.name,
        completedSets: session.exercises.reduce(0) { $0 + $1.sets.filter(\.done).count },
        totalSets: session.exercises.reduce(0) { $0 + $1.sets.count })
    }
    let empty = routine == nil && active == nil && workspace.history.isEmpty
    return TrainingSnapshot(
      epoch: epoch, revision: workspace.revision, generatedAt: now,
      expiresAt: active == nil ? midnight : min(midnight, now.addingTimeInterval(1800)),
      state: empty ? .empty : .ready,
      routine: routine.map {
        .init(
          id: $0.id, name: $0.name,
          exercises: $0.exercises.count, minutes: $0.minutes)
      }, active: active,
      week: empty
        ? nil
        : .init(
          sessions: completed.count, goal: workspace.profile.goal,
          days: (0..<7).map { weekdays.contains($0) }))
  }
}
