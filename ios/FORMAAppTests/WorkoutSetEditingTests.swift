import FORMACore
import FORMASurfaces
import XCTest

@testable import FORMA

/// Deleting a set moves the sets after it up one, so every piece of screen
/// state keyed by set position must move with them.
final class WorkoutSetRenumberingTests: XCTestCase {
  func testTheDeletedSetsDraftGoesAndLaterDraftsMoveUp() {
    let drafts = ["bench-0": "a", "bench-1": "b", "bench-2": "c", "row-1": "other"]
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "bench", deleting: 1),
      ["bench-0": "a", "bench-1": "c", "row-1": "other"])
  }

  /// Entry IDs are often UUIDs with dashes, and one entry ID may start with
  /// another's. Only "<this entry>-<whole number>" keys move.
  func testEntryIDsWithDashesAreNotConfusedWithOneAnother() {
    let drafts = ["a-1": 1, "a-2": 2, "a-1-0": 10, "a-1-1": 11]
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "a", deleting: 1),
      ["a-1": 2, "a-1-0": 10, "a-1-1": 11])
    XCTAssertEqual(
      WorkoutView.renumbered(drafts, entryID: "a-1", deleting: 0),
      ["a-1": 1, "a-2": 2, "a-1-0": 11])
  }

  func testAFieldKeyNamesItsSet() {
    XCTAssertEqual(WorkoutView.rowIndex(of: "bench-2-weight", entryID: "bench"), 2)
    XCTAssertEqual(WorkoutView.rowIndex(of: "bench-12", entryID: "bench"), 12)
    XCTAssertNil(WorkoutView.rowIndex(of: "row-2-weight", entryID: "bench"))
  }
}

extension WorkoutSetRenumberingTests {
  /// Sets reopened to correct them are remembered by key, and move the same way.
  func testReopenedSetsMoveWithTheirSets() {
    XCTAssertNil(WorkoutView.renumberedKey("bench-1", entryID: "bench", deleting: 1))
    XCTAssertEqual(WorkoutView.renumberedKey("bench-3", entryID: "bench", deleting: 1), "bench-2")
    XCTAssertEqual(WorkoutView.renumberedKey("bench-0", entryID: "bench", deleting: 1), "bench-0")
    XCTAssertEqual(WorkoutView.renumberedKey("row-3", entryID: "bench", deleting: 1), "row-3")
  }
}

/// Review M1: drafts are keyed by set position. A draft save that waited
/// behind a set delete must not write the deleted set's text onto the set that
/// moved into its slot.
@MainActor
final class WorkoutDraftLayoutTests: XCTestCase {
  private let english = Locale(identifier: "en_AU")

  private func isolatedModel(_ session: WorkoutSession) async throws -> (AppModel, [Exercise]) {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
    let catalog = [
      Exercise(id: "squat", name: "Squat", muscle: "Legs", equipment: "Barbell", description: "")
    ]
    let store = try WorkspaceStore(
      url: directory.appendingPathComponent("draft-layout.sqlite"), catalog: catalog)
    let model = AppModel(liveActivity: WorkoutLiveActivityController(host: NoActivities()))
    model.store = store
    model.workspace = try await store.load(seed: Workspace(revision: 1, active: session))
    return (model, catalog)
  }

  private var session: WorkoutSession {
    WorkoutSession(
      id: "layout-session", name: "Legs", startedAt: Date.now.timeIntervalSince1970 * 1_000,
      exercises: [
        SessionEntry(
          exerciseId: "squat",
          sets: [
            LoggedSet(weight: 40, reps: 10),
            LoggedSet(weight: 40, reps: 10),
            LoggedSet(weight: 60, reps: 5, done: true),
          ])
      ])
  }

  private func basis(for model: AppModel) -> WorkoutDraftBasis {
    WorkoutDraftBasis(
      sessionID: "layout-session", reloadGeneration: model.workoutReloadGeneration)
  }

  func testADraftSaveQueuedBehindASetDeleteLeavesTheMovedSetAlone() async throws {
    let (model, catalog) = try await isolatedModel(session)
    // "12" typed into set 2, captured (with its layout) as saveDrafts captures it,
    // while the delete of set 2 is already on its way to the store.
    var typed = MeasurementDraft(session.exercises[0].sets[1], locale: english)
    typed.reps = "12"
    let submitted = ["squat-1": typed]
    let layout = WorkoutView.setLayout(model.workspace)
    let basis = basis(for: model)

    // Saves run one at a time, so a save queued behind the delete runs its
    // closure against the workspace the delete left behind.
    let deleteFinished = await model.commit(forActiveSession: "layout-session") {
      $0 = try WorkoutEngine.removeSet(in: $0, entryID: "squat", setIndex: 1, catalog: catalog)
    }
    let draftsSaved = await model.commit(forActiveSession: "layout-session") {
      try WorkoutView.applyDrafts(
        submitted, basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: self.english, to: &$0)
    }

    XCTAssertTrue(deleteFinished)
    XCTAssertFalse(draftsSaved, "drafts typed against three sets must not land on two")
    let sets = try XCTUnwrap(model.workspace?.active?.exercises.first?.sets)
    XCTAssertEqual(sets, [LoggedSet(weight: 40, reps: 10), LoggedSet(weight: 60, reps: 5, done: true)])
    model.errorMessage = nil
  }

  /// Drafts renumbered by the delete, captured against the new layout, save.
  func testDraftsCapturedAgainstTheCurrentLayoutSave() async throws {
    let (model, _) = try await isolatedModel(session)
    var typed = MeasurementDraft(session.exercises[0].sets[0], locale: english)
    typed.weight = "45"
    let layout = WorkoutView.setLayout(model.workspace)
    let basis = basis(for: model)
    let saved = await model.commit(forActiveSession: "layout-session") {
      try WorkoutView.applyDrafts(
        ["squat-0": typed], basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: self.english, to: &$0)
    }
    XCTAssertTrue(saved)
    XCTAssertEqual(model.workspace?.active?.exercises.first?.sets.first?.weight, 45)
  }

  /// A set ticked on the Apple Watch (or the Lock Screen) while the iPhone's
  /// workout screen holds unsaved text for it: the later draft save writes the
  /// typed numbers onto the stored set and keeps its tick and its rest.
  func testADraftSavedAfterAWatchTickKeepsTheTickAndTheRest() async throws {
    let (model, catalog) = try await isolatedModel(session)
    var typed = MeasurementDraft(session.exercises[0].sets[0], locale: english)
    typed.reps = "12"
    let submitted = ["squat-0": typed]
    let layout = WorkoutView.setLayout(model.workspace)
    let basis = basis(for: model)

    let ticked = await model.commit(forActiveSession: "layout-session") {
      $0 = try WorkoutEngine.setCompletion(
        in: $0, entryIndex: 0, setIndex: 0, done: true, now: AppModel.now, catalog: catalog)
    }
    let restEnd = try XCTUnwrap(model.workspace?.active?.restEnd)
    let draftsSaved = await model.commit(forActiveSession: "layout-session") {
      try WorkoutView.applyDrafts(
        submitted, basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: self.english, to: &$0)
    }

    XCTAssertTrue(ticked)
    XCTAssertTrue(draftsSaved)
    let first = try XCTUnwrap(model.workspace?.active?.exercises.first?.sets.first)
    XCTAssertTrue(first.done, "the Watch's tick survives the iPhone's draft")
    XCTAssertEqual(first.reps, 12)
    XCTAssertEqual(model.workspace?.active?.restEnd, restEnd)
  }

  func testAccountRefreshRejectsDraftsAfterShiftingSetsEvenWithTheSameCount() async throws {
    let (model, _) = try await isolatedModel(session)
    let store = try XCTUnwrap(model.store)
    model.activeMember = "member-test"
    let basis = basis(for: model)
    let original = try XCTUnwrap(model.workspace)
    var draft = MeasurementDraft(session.exercises[0].sets[1], locale: english)
    draft.reps = "12"
    let submitted = ["squat-1": draft]
    var replacement = original
    replacement.active?.exercises[0].sets.remove(at: 1)
    replacement.active?.exercises[0].sets.append(LoggedSet(weight: 20, reps: 6))
    _ = try await store.replaceWorkspace(with: replacement, serverRevision: 3)
    let sync = AccountSync(store: store, transport: DraftRefreshTransport())
    model.sync = sync
    defer { model.stopSync() }
    await model.reloadWorkspaceFromStore()

    let reloaded = try XCTUnwrap(model.workspace)
    let layout = WorkoutView.setLayout(reloaded)
    XCTAssertEqual(layout, WorkoutView.setLayout(original))
    XCTAssertFalse(basis.matches(reloaded, generation: model.workoutReloadGeneration))
    let saved = await model.commit(forActiveSession: basis.sessionID) {
      try WorkoutView.applyDrafts(
        submitted, basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: self.english, to: &$0)
    }
    XCTAssertFalse(saved)
    let stored = try await store.load(seed: Workspace())
    XCTAssertEqual(stored, reloaded)
    XCTAssertEqual(WorkoutView.recoveryValues(draft, fields: ["reps"]), "Reps: 12")

    let staleFinish = await model.finish(expecting: basis)
    let staleDiscard = await model.discardActive(expecting: basis)
    XCTAssertFalse(staleFinish)
    XCTAssertFalse(staleDiscard)
    XCTAssertEqual(model.workspace, reloaded)
  }

  func testDraftBasisRejectsReplacementWorkoutUsingTheSameRoutineRows() async throws {
    let (model, _) = try await isolatedModel(session)
    let basis = basis(for: model)
    let original = try XCTUnwrap(model.workspace)
    let workout = try XCTUnwrap(original.active)
    var replacement = original
    replacement.active = WorkoutSession(
      id: "other-session", name: workout.name, startedAt: workout.startedAt,
      exercises: workout.exercises)
    var draft = MeasurementDraft(workout.exercises[0].sets[0], locale: english)
    draft.weight = "52.5"
    let layout = WorkoutView.setLayout(replacement)
    XCTAssertEqual(layout, WorkoutView.setLayout(original))

    XCTAssertThrowsError(
      try WorkoutView.applyDrafts(
        ["squat-0": draft], basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: english, to: &replacement))
    XCTAssertEqual(replacement.active?.exercises, workout.exercises)

    replacement.active = nil
    model.installReloadedWorkspace(replacement)
    XCTAssertFalse(basis.matches(model.workspace, generation: model.workoutReloadGeneration))
    XCTAssertEqual(WorkoutView.recoveryValues(draft, fields: ["weight"]), "Weight (kg): 52.5")
  }

  func testReloadingAnUnrelatedChangeKeepsTheDraftBasis() async throws {
    let (model, _) = try await isolatedModel(session)
    let basis = basis(for: model)
    var replacement = try XCTUnwrap(model.workspace)
    replacement.profile.goal += 1
    replacement.revision += 1
    model.installReloadedWorkspace(replacement)
    XCTAssertTrue(basis.matches(model.workspace, generation: model.workoutReloadGeneration))
  }

  func testOwnerAndStoreChangesInvalidateBasisEvenWithTheSameWorkoutID() async throws {
    let (model, _) = try await isolatedModel(session)
    let (otherStoreModel, _) = try await isolatedModel(session)
    model.activeMember = "member-test"
    let memberBasis = basis(for: model)
    model.activeMember = nil
    XCTAssertFalse(memberBasis.matches(model.workspace, generation: model.workoutReloadGeneration))

    let guestBasis = basis(for: model)
    model.store = otherStoreModel.store
    XCTAssertFalse(guestBasis.matches(model.workspace, generation: model.workoutReloadGeneration))
    XCTAssertEqual(model.workspace?.active?.id, session.id)
  }

  func testEvenAnEqualDraftCannotAcknowledgeAnOlderSQLiteRevision() async throws {
    let (model, _) = try await isolatedModel(session)
    let store = try XCTUnwrap(model.store)
    let basis = basis(for: model)
    let original = try XCTUnwrap(model.workspace)
    let draft = MeasurementDraft(session.exercises[0].sets[0], locale: english)
    let layout = WorkoutView.setLayout(original)
    var preview = original
    try WorkoutView.applyDrafts(
      ["squat-0": draft], basis: basis, generation: model.workoutReloadGeneration,
      typedAgainst: layout, locale: english, to: &preview)
    XCTAssertEqual(preview, original)

    var replacement = original
    replacement.active?.exercises[0].sets[0].reps = 7
    let externallySaved = try await store.replaceWorkspace(with: replacement, serverRevision: 3)
    XCTAssertNotNil(externallySaved)
    XCTAssertEqual(model.workspace, original, "The account refresh has yet to reload the editor")
    let acknowledged = await model.commit(forActiveSession: basis.sessionID) {
      try WorkoutView.applyDrafts(
        ["squat-0": draft], basis: basis, generation: model.workoutReloadGeneration,
        typedAgainst: layout, locale: self.english, to: &$0)
    }

    XCTAssertFalse(acknowledged)
    let stored = try await store.load(seed: Workspace())
    XCTAssertEqual(stored, externallySaved)
  }
}

private struct DraftRefreshTransport: WorkspaceTransport {
  func fetch() async throws -> RemoteWorkspace { throw WorkspaceTransportError.offline }
  func put(_ request: WorkspacePut) async throws -> RemoteWorkspace {
    throw WorkspaceTransportError.offline
  }
}

/// Live Activities switched off, so these tests never put one on the Lock Screen.
private struct NoActivities: WorkoutActivityHost {
  var isForeground: Bool { true }
  var areActivitiesEnabled: Bool { false }
  func running() -> [RunningWorkoutActivity] { [] }
  func request(sessionID: String, ownerEpoch: String, state: WorkoutActivityState, staleDate: Date)
    throws -> RunningWorkoutActivity
  {
    throw CocoaError(.featureUnsupported)
  }
  func update(id: String, state: WorkoutActivityState, staleDate: Date) async {}
  func end(id: String) async {}
  func phases(of id: String) -> AsyncStream<RunningWorkoutActivity.Phase> {
    AsyncStream { $0.finish() }
  }
}
