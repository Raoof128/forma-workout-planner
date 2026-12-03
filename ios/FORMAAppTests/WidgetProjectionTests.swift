import FORMACore
import FORMASurfaces
import Foundation
import UIKit
import XCTest

@testable import FORMA

@MainActor
final class WidgetProjectionTests: XCTestCase {
  private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
  private func session(_ id: String, _ text: String) -> WorkoutSession {
    WorkoutSession(
      id: id, name: "Private name", startedAt: date(text).timeIntervalSince1970 * 1000,
      notes: "PRIVATE NOTE NEVER SHARED", exercises: [], date: text)
  }

  func testWidgetOffersTheSameNextRoutineAsToday() {
    let now = date("2026-10-05T14:00:00Z")
    var older = session("older", "2026-10-03T08:00:00Z")
    older.routineId = "b"
    var latest = session("latest", "2026-10-04T08:00:00Z")
    latest.routineId = "a"
    // History out of order: the newest workout decides, not the first entry.
    let workspace = Workspace(
      routines: [.init(id: "a", name: "A"), .init(id: "b", name: "B"), .init(id: "c", name: "C")],
      history: [older, latest])
    let value = WidgetSnapshotBridge.project(workspace, sharing: true, epoch: "test", at: now)
    XCTAssertEqual(value.routine?.id, "b")
    XCTAssertEqual(
      NextRoutine.select(from: workspace.routines, preferredID: nil, lastRoutineID: "a")?.id,
      value.routine?.id)
  }

  func testSydneyMondayBoundaryFutureAndDuplicateTrainingDays() {
    // Sydney daylight time: Monday starts at Sunday 13:00 UTC.
    let now = date("2026-10-05T14:00:00Z")
    let history = [
      session("before", "2026-10-04T12:59:59Z"),
      session("monday", "2026-10-04T13:00:00Z"),
      session("same-day", "2026-10-04T14:00:00Z"),
      session("next-week", "2026-10-11T13:00:00Z"),
      session("future", "2026-10-06T13:00:00Z"),
    ]
    let workspace = Workspace(
      revision: 1, history: history, profile: Profile(name: "PRIVATE PROFILE", goal: 4))
    let snapshot = WidgetSnapshotBridge.project(workspace, sharing: true, epoch: "test", at: now)
    XCTAssertEqual(snapshot.week?.sessions, 2)
    XCTAssertEqual(snapshot.week?.days, [true, false, false, false, false, false, false])
    let before = date("2026-10-04T12:59:59Z")
    XCTAssertEqual(TrainingDate.completedThisWeek(history, at: before).map(\.id), ["before"])
  }

  func testDSTExpiryUsesCalendarMidnightRatherThan24Hours() {
    // Spring-forward day in Sydney lasts23 hours, fall-back day25.
    for (start, expected) in [
      ("2026-10-03T14:00:00Z", "2026-10-04T13:00:00Z"),
      ("2026-04-04T13:00:00Z", "2026-04-05T14:00:00Z"),
    ] {
      let snapshot = WidgetSnapshotBridge.project(
        nil, sharing: false, epoch: "test", at: date(start))
      XCTAssertEqual(snapshot.expiresAt, date(expected))
    }
  }

  func testProjectionExcludesProfileNotesHistoryHealthAndArchivedRoutines() throws {
    let now = date("2026-10-05T14:00:00Z")
    var workspace = Workspace(
      revision: 9,
      routines: [
        .init(id: "archived", name: "Hidden routine", archivedAt: 1),
        .init(id: "legacy/تمرین?&✓", name: "Next routine", minutes: 30),
      ],
      history: [session("history-private-id", "2026-10-04T13:00:00Z")],
      profile: Profile(name: "PRIVATE PROFILE", goal: 5))
    workspace.active = WorkoutSession(
      id: "active", name: "In progress", startedAt: 1,
      notes: "PRIVATE ACTIVE NOTE",
      exercises: [
        .init(
          exerciseId: "PRIVATE EXERCISE", note: "PRIVATE ENTRY NOTE",
          sets: [.init(done: true), .init(done: false)])
      ])
    let value = WidgetSnapshotBridge.project(workspace, sharing: true, epoch: "test", at: now)
    XCTAssertEqual(value.revision, 9)
    XCTAssertEqual(value.routine?.id, "legacy/تمرین?&✓")
    XCTAssertEqual(value.active?.completedSets, 1)
    XCTAssertEqual(value.active?.totalSets, 2)
    XCTAssertEqual(value.week?.goal, 5)
    let encoded = String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    for secret in [
      "PRIVATE", "history-private-id", "Hidden routine", "heartRate", "email", "cookie", "token",
    ] {
      XCTAssertFalse(encoded.contains(secret), secret)
    }
    let hidden = WidgetSnapshotBridge.project(workspace, sharing: false, epoch: "test", at: now)
    XCTAssertEqual(hidden.state, .hidden)
    XCTAssertNil(hidden.routine)
    XCTAssertNil(hidden.active)
    XCTAssertNil(hidden.week)
    let reset = WidgetSnapshotBridge.project(
      Workspace(revision: 10, profile: Profile(name: "Guest", goal: 4)),
      sharing: true, epoch: "test", at: now)
    XCTAssertEqual(reset.state, .empty)
    XCTAssertNil(reset.active)
    XCTAssertEqual(
      WidgetSnapshotBridge.project(nil, sharing: true, epoch: "test", at: now).state, .unavailable)
  }

  func testOwnerEpochAndDeletedTargetsRejectOldWidgetLinks() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let model = AppModel()
    model.workspace = Workspace(
      revision: 0, routines: [.init(id: "legacy/تمرین?&✓", name: "Routine")],
      profile: Profile(name: "Test", goal: 4))
    model.widgets.configure(directory: directory, owner: "first")
    model.widgets.setSharing(true, workspace: model.workspace)
    let route = WidgetRoute.routine(id: "legacy/تمرین?&✓", epoch: model.widgets.epoch)
    XCTAssertEqual(model.widgetDestination(for: route), .routine("legacy/تمرین?&✓"))
    model.workspace?.routines = []
    XCTAssertEqual(model.widgetDestination(for: route), .unavailable)
    model.widgets.selectOwner("second")
    XCTAssertFalse(model.widgets.sharing)
    XCTAssertEqual(model.widgetDestination(for: route), .unavailable)
    XCTAssertEqual(model.widgetDestination(for: .plan), .plan)
  }

  func testOwnerChangeInvalidatesPersonalSnapshotBeforeReturning() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let bridge = WidgetSnapshotBridge(writer: SnapshotFileWriter(url: url))
    let workspace = Workspace(
      routines: [.init(id: "first-routine", name: "First owner’s routine")],
      profile: .init(name: "Test", goal: 4))
    bridge.configure(directory: directory, owner: "first")
    bridge.setSharing(true, workspace: workspace)
    let now = Date.now
    let old = WidgetSnapshotBridge.project(workspace, sharing: true, epoch: bridge.epoch, at: now)
    try JSONEncoder().encode(old).write(to: url, options: .atomic)
    XCTAssertEqual(try TrainingSnapshot.decode(Data(contentsOf: url), at: now).state, .ready)

    bridge.selectOwner("second")

    let hidden = try TrainingSnapshot.decode(Data(contentsOf: url), at: .now)
    XCTAssertEqual(hidden.state, .hidden)
    XCTAssertNil(hidden.routine)
    XCTAssertNotEqual(hidden.epoch, old.epoch)
    XCTAssertEqual(hidden.epoch, bridge.epoch)
  }

  func testUnlockRetriesOwnerRevocationWithoutAWorkspace() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let center = NotificationCenter()
    var failsToClear = false
    var attempts = 0
    var reloads = 0
    let bridge = WidgetSnapshotBridge(
      reloadTimelines: { reloads += 1 }, notifications: center,
      writer: SnapshotFileWriter(url: url),
      invalidateSnapshot: { writer, epoch, sequence in
        attempts += 1
        // The writer reports failure after both replacement and fallback removal fail.
        if failsToClear { throw CocoaError(.fileWriteNoPermission) }
        try writer.invalidate(epoch: epoch, sequence: sequence)
      })
    bridge.configure(directory: directory, owner: "first")
    bridge.setSharing(true, workspace: nil)
    let now = Date.now
    let old = TrainingSnapshot(
      epoch: bridge.epoch, generatedAt: now, expiresAt: now.addingTimeInterval(3600), state: .ready,
      routine: .init(id: "first-routine", name: "First owner’s routine", exercises: 1, minutes: 10),
      week: .init(sessions: 1, goal: 4, days: [true, false, false, false, false, false, false]))
    try JSONEncoder().encode(old).write(to: url, options: .atomic)

    failsToClear = true
    bridge.selectOwner("second")
    bridge.publish(nil)
    bridge.requestReload()
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)

    XCTAssertFalse(bridge.sharing)
    XCTAssertNotEqual(bridge.epoch, old.epoch)
    XCTAssertTrue(bridge.status?.contains("retry after unlock") == true)
    XCTAssertEqual(attempts, 3, "One initial clear, one owner change, one foreground retry")
    XCTAssertEqual(reloads, 1, "Do not request a reload while the old snapshot is readable")
    XCTAssertEqual(try TrainingSnapshot.decode(Data(contentsOf: url), at: .now), old)

    failsToClear = false
    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)

    let recovered = try TrainingSnapshot.decode(Data(contentsOf: url), at: .now)
    XCTAssertEqual(recovered.state, .hidden)
    XCTAssertEqual(recovered.epoch, bridge.epoch)
    XCTAssertNil(recovered.routine)
    XCTAssertNil(bridge.status)
    XCTAssertEqual(attempts, 4)
    XCTAssertEqual(reloads, 2)

    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    XCTAssertEqual(attempts, 4, "Other notifications must not write a second hidden snapshot")
    XCTAssertEqual(reloads, 3, "Ordinary foreground reloads resume after revocation")
  }

  /// Audit 2026-11-02 H1: a tap on the Live Activity opens the workout even with widget sharing
  /// off, and only for the workout and owner it was drawn for.
  func testLiveActivityLinkOpensTheActiveWorkoutWithoutWidgetSharing() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let model = AppModel()
    var workspace = Workspace(revision: 0, profile: Profile(name: "Test", goal: 4))
    workspace.active = WorkoutSession(id: "session-1", name: "Legs", startedAt: 1_700_000_000_000)
    model.workspace = workspace
    model.widgets.configure(directory: directory, owner: "first")
    XCTAssertFalse(model.widgets.sharing)
    let epoch = model.widgets.epoch
    XCTAssertEqual(model.widgetDestination(for: .workout(id: "session-1", epoch: epoch)), .active)
    // The widget's own resume link stays behind the sharing consent.
    XCTAssertEqual(
      model.widgetDestination(for: .active(id: "session-1", epoch: epoch)), .unavailable)
    XCTAssertEqual(model.widgetDestination(for: .workout(id: "other", epoch: epoch)), .today)
    XCTAssertEqual(
      model.widgetDestination(for: .workout(id: "session-1", epoch: "old-owner")), .today)
    model.workspace?.active = nil
    XCTAssertEqual(model.widgetDestination(for: .workout(id: "session-1", epoch: epoch)), .today)
  }

  func testFailedConsentRevocationDeletesOldOptInBeforeRelaunch() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let original = WidgetSnapshotBridge()
    original.configure(directory: directory, owner: "test")
    original.setSharing(true, workspace: nil)
    XCTAssertTrue(original.sharing)
    let failedWrite = WidgetSnapshotBridge(writeConsent: { _, _ in
      throw CocoaError(.fileWriteNoPermission)
    })
    failedWrite.configure(directory: directory, owner: "test")
    failedWrite.setSharing(false, workspace: nil)
    XCTAssertFalse(failedWrite.sharing)
    let relaunched = WidgetSnapshotBridge()
    relaunched.configure(directory: directory, owner: "test")
    XCTAssertFalse(relaunched.sharing, "An earlier opt-in must not survive the deletion fallback")
  }

  func testOptOutRetriesWhenTheGroupSnapshotCannotBeCleared() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let center = NotificationCenter()
    let bridge = WidgetSnapshotBridge(notifications: center, writer: SnapshotFileWriter(url: url))
    bridge.configure(directory: directory, owner: "test")
    bridge.setSharing(true, workspace: nil)
    try FileManager.default.removeItem(at: url)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    let unexpectedFile = url.appendingPathComponent("unrelated")
    try Data([1]).write(to: unexpectedFile)

    bridge.setSharing(false, workspace: nil)

    XCTAssertTrue(bridge.sharing, "The toggle must report that opt-out has not completed")
    XCTAssertTrue(bridge.status?.contains("previous data couldn’t be cleared") == true)
    XCTAssertTrue(FileManager.default.fileExists(atPath: unexpectedFile.path))
    let relaunched = WidgetSnapshotBridge(writer: SnapshotFileWriter(url: url))
    relaunched.configure(directory: directory, owner: "test")
    XCTAssertTrue(relaunched.sharing)

    try FileManager.default.removeItem(at: url)
    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    XCTAssertTrue(bridge.sharing, "A lifecycle notification must not complete a failed opt-out")
    XCTAssertTrue(bridge.status?.contains("try again") == true)
    XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))

    bridge.setSharing(false, workspace: nil)

    XCTAssertFalse(bridge.sharing)
    XCTAssertNil(bridge.status)
    let snapshot = try TrainingSnapshot.decode(Data(contentsOf: url), at: .now)
    XCTAssertEqual(snapshot.state, .hidden)
    XCTAssertEqual(snapshot.epoch, bridge.epoch)
  }

  func testDoubleConsentIOFailureReportsActualPersistedState() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let original = WidgetSnapshotBridge()
    original.configure(directory: directory, owner: "test")
    original.setSharing(true, workspace: nil)
    let failed = WidgetSnapshotBridge(
      writeConsent: { _, _ in
        throw CocoaError(.fileWriteNoPermission)
      }, removeConsent: { _ in throw CocoaError(.fileWriteNoPermission) })
    failed.configure(directory: directory, owner: "test")
    failed.setSharing(false, workspace: nil)
    XCTAssertTrue(
      failed.sharing, "Do not report a durable opt-out when neither disk operation succeeded")
    XCTAssertTrue(failed.status?.contains("couldn’t be turned off") == true)
    let relaunched = WidgetSnapshotBridge()
    relaunched.configure(directory: directory, owner: "test")
    XCTAssertTrue(relaunched.sharing)
  }

  /// Wg-H2: unlocking or foregrounding must reload the timelines so the first look is a real tile.
  func testProtectedDataAndForegroundReloadTheTimelines() async {
    let center = NotificationCenter()
    var reloads = 0
    let reloaded = expectation(description: "timelines reloaded twice")
    reloaded.expectedFulfillmentCount = 2
    let bridge = WidgetSnapshotBridge(
      reloadTimelines: {
        reloads += 1
        reloaded.fulfill()
      }, notifications: center)
    bridge.observeProtectedDataAvailability()
    bridge.observeProtectedDataAvailability()  // a second call must not double-register
    center.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
    center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
    await fulfillment(of: [reloaded], timeout: 2)
    XCTAssertEqual(reloads, 2)
  }
}
