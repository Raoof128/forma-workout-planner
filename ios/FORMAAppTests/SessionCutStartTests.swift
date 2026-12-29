import FORMACore
import Foundation
import XCTest

@testable import FORMA

@MainActor
final class SessionCutStartTests: XCTestCase {
  private func fixture() async throws -> (AppModel, Routine, WorkoutStart) {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    let catalog = try AppModel.resource("catalog", as: [Exercise].self)
    let seed = try AppModel.resource("seed-workspace", as: Workspace.self)
    let original = try XCTUnwrap(seed.routines.first)
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("test.sqlite"), catalog: catalog)
    let model = AppModel(
      liveActivity: WorkoutLiveActivityController(host: InertWorkoutActivityHost()),
      watchRecording: WatchRecordingMarker(defaults: nil))
    model.useCatalogForTesting(catalog)
    model.store = store
    model.workspace = try await store.load(seed: seed)
    let cut = SessionCut.make(
      routine: original, catalog: catalog, restSeconds: seed.profile.restSeconds, minutes: 20,
      pinned: [0], excludedEquipment: [])
    let request = try WorkoutStart(
      source: original, cut: cut, restSeconds: seed.profile.restSeconds,
      owner: model.storeIdentity, epoch: model.widgets.epoch)
    return (model, original, request)
  }

  func testPairedWatchStartsExactlyTheReviewedCopyAndLeavesTemplateUntouched() async throws {
    let (model, original, request) = try await fixture()
    model.pendingStart = request
    XCTAssertTrue(model.approveWatchLink(for: request))
    model.watch.onWatchStarted?(original.id)
    for _ in 0..<200 where model.workspace?.active == nil {
      try await Task.sleep(for: .milliseconds(10))
    }
    let active = try XCTUnwrap(model.workspace?.active)
    XCTAssertEqual(active.routineId, original.id)
    XCTAssertEqual(active.exercises.map { $0.sets.count }, request.routine.exercises.map(\.sets))
    XCTAssertEqual(active.exercises.flatMap(\.sets).count, 10)
    XCTAssertEqual(active.exercises.first?.sets.count, 3)
    XCTAssertEqual(model.workspace?.routines.first, original)
    XCTAssertNil(model.pendingStart)
    model.startSheetDismissed()
    XCTAssertTrue(model.workoutPresented)
  }

  func testOldWatchStartCannotSubstituteAnotherCutWithTheSameRoutineID() async throws {
    let (model, original, request) = try await fixture()
    model.pendingStart = request
    XCTAssertTrue(model.approveWatchLink(for: request))
    model.watch.onWatchStarted?(original.id)
    let replacement = try WorkoutStart(
      source: original, restSeconds: request.restSeconds, owner: request.owner, epoch: request.epoch
    )
    model.pendingStart = replacement
    await model.startPending(request, alongside: nil)
    await Task.yield()
    XCTAssertEqual(model.pendingStart, replacement)
    XCTAssertNil(model.workspace?.active)
    XCTAssertFalse(model.workoutPresented)
  }

  func testRestOrSourceChangeRejectsStaleCutAtCommit() async throws {
    let (model, original, request) = try await fixture()
    model.pendingStart = request
    model.workspace?.profile.restSeconds += 5
    await model.startPending(request, alongside: nil)
    XCTAssertNil(model.workspace?.active)
    XCTAssertTrue(model.errorMessage?.contains(WorkoutStart.changed) == true)
    model.workspace?.profile.restSeconds = request.restSeconds
    model.workspace?.routines[0].name = "Changed"
    model.errorMessage = nil
    await model.startPending(request, alongside: nil)
    XCTAssertNil(model.workspace?.active)
    XCTAssertNotNil(model.errorMessage)
    XCTAssertEqual(model.pendingStart?.source, original)
  }

  func testEquipmentCutPersistsWithNoBarbellAcrossReopen() async throws {
    let (model, original, request) = try await fixture()
    let cut = SessionCut.make(
      routine: original, catalog: model.catalog, restSeconds: request.restSeconds, minutes: 20,
      pinned: [], excludedEquipment: ["Barbell"])
    let abbreviated = try WorkoutStart(
      source: original, cut: cut, restSeconds: request.restSeconds, owner: request.owner,
      epoch: request.epoch)
    XCTAssertFalse(
      abbreviated.matches(model.workspace, owner: "someone else", epoch: request.epoch))
    XCTAssertFalse(abbreviated.matches(model.workspace, owner: request.owner, epoch: "other"))
    model.pendingStart = abbreviated
    await model.startPending(abbreviated, alongside: nil)
    let store = try XCTUnwrap(model.store)
    let reopened = try await store.load(seed: Workspace())
    let session = try XCTUnwrap(reopened.active)
    XCTAssertEqual(session.exercises.first?.exerciseId, "row")
    XCTAssertEqual(session.exercises.count, 5)
    XCTAssertEqual(reopened.routines.first, original)
  }

  func testUnapprovedAndReplacedWatchInvitationsDoNotStartOnCallback() async throws {
    let (model, original, request) = try await fixture()
    model.pendingStart = request
    model.watch.onWatchStarted?(original.id)
    await model.startPending(request, alongside: nil, fromWatch: true)
    XCTAssertNil(model.workspace?.active)
    XCTAssertTrue(model.approveWatchLink(for: request))
    let replacement = try WorkoutStart(
      source: original, restSeconds: request.restSeconds, owner: request.owner, epoch: request.epoch
    )
    model.pendingStart = replacement
    XCTAssertFalse(model.approveWatchLink(for: request))
    model.watch.onWatchStarted?(original.id)
    await model.startPending(replacement, alongside: nil, fromWatch: true)
    XCTAssertNil(model.workspace?.active)
    await model.startPending(replacement, alongside: nil)
    XCTAssertEqual(model.workspace?.active?.exercises.flatMap(\.sets).count, 18)
    XCTAssertFalse(model.showsLinkedWatchReadings)
  }

  func testChangedRestDoesNotAllowLinkApproval() async throws {
    let (model, _, request) = try await fixture()
    model.pendingStart = request
    model.workspace?.profile.restSeconds += 15
    XCTAssertFalse(model.approveWatchLink(for: request))
    XCTAssertNil(model.workspace?.active)
  }
}
