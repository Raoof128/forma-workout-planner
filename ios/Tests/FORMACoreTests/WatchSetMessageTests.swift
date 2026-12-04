import Foundation
import XCTest

@testable import FORMACore

/// Set logging from the Apple Watch: the wire shape both ways, what older
/// builds make of it, and how the iPhone describes and matches a set.
final class WatchSetMessageTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)
  private let locale = Locale(identifier: "en_AU")
  private let squat = Exercise(
    id: "squat", name: "Back Squat", muscle: "Legs", equipment: "Barbell", description: "")
  private let plankHold = Exercise(
    id: "forma-side-plank", name: "Side Plank Hold", muscle: "Core", equipment: "None",
    description: "", metric: "duration", loadType: "none")
  private let row = Exercise(
    id: "row", name: "Rowing Machine", muscle: "Back", equipment: "Machine", description: "",
    metric: "duration_distance", loadType: "none")

  private func exercise(_ id: String) -> Exercise? {
    [squat, plankHold, row].first { $0.id == id }
  }

  private func session(
    done: [Bool] = [true, false, false], restEnd: Double? = nil, restPaused: Double? = nil
  ) -> WorkoutSession {
    WorkoutSession(
      id: "workout-1", name: "Legs", startedAt: now.timeIntervalSince1970 * 1_000 - 600_000,
      restSeconds: 90, restEnd: restEnd, restPaused: restPaused,
      exercises: [
        SessionEntry(
          exerciseId: "squat", entryId: "entry-squat", restSeconds: 120,
          sets: done.map { LoggedSet(weight: 60, reps: 8, done: $0) }),
        SessionEntry(
          exerciseId: "forma-side-plank", entryId: "entry-plank",
          sets: [LoggedSet(weight: 0, reps: 1, durationSeconds: 45)]),
      ])
  }

  private func progress(_ session: WorkoutSession, at date: Date? = nil) -> WatchSetProgress {
    WatchSetProgress(session: session, exercise: exercise, now: date ?? now, locale: locale)
  }

  // MARK: - Describing the workout

  func testTheOfferedSetIsTheFirstUntickedOneWithItsTargetInItsOwnMeasure() throws {
    let described = progress(session())
    XCTAssertEqual(described.sessionID, "workout-1")
    XCTAssertEqual(described.exercise, "Back Squat")
    let set = try XCTUnwrap(described.set)
    XCTAssertEqual(set.number, 2)
    XCTAssertEqual(set.count, 3)
    XCTAssertEqual(set.target, "60 kg × 8 reps")
    XCTAssertEqual(set.spokenTarget, "60 kilograms, 8 reps")
    XCTAssertEqual(set.identity.entryID, "entry-squat")
    XCTAssertEqual(set.identity.setIndex, 1)

    // Every squat ticked: the hold comes next, in seconds, without a weight.
    let hold = try XCTUnwrap(progress(session(done: [true, true, true])).set)
    XCTAssertEqual(hold.target, "45 sec")
    XCTAssertEqual(hold.spokenTarget, "45 seconds")
    XCTAssertEqual(hold.number, 1)
    XCTAssertEqual(progress(session(done: [true, true, true])).exercise, "Side Plank Hold")
  }

  func testEverySetTickedOffersNoSet() {
    var finished = session(done: [true, true, true])
    finished.exercises[1].sets[0].done = true
    let described = progress(finished)
    XCTAssertNil(described.set, "Finishing is the iPhone's")
    XCTAssertEqual(described.exercise, "Side Plank Hold")
  }

  func testClearedMeasurementBlocksCompletionAndChangesTheOfferedSetIdentity() throws {
    var workout = session()
    workout.exercises[0].sets[1] = try JSONDecoder().decode(
      LoggedSet.self, from: Data(#"{"weight":"","reps":8,"done":false}"#.utf8))
    let incomplete = progress(workout)
    let incompleteSet = try XCTUnwrap(incomplete.set)
    XCTAssertEqual(incomplete.blocked, .incompleteMeasurements)
    XCTAssertEqual(incompleteSet.target, "Measurements needed")
    XCTAssertEqual(incompleteSet.spokenTarget, "Measurements needed")
    let message = WatchSetMessage.progress(incomplete)
    XCTAssertEqual(WatchSetMessage(data: try message.encoded()), message)

    workout.exercises[0].sets[1].weight = 0
    XCTAssertNil(progress(workout).blocked)
    XCTAssertNil(WatchSetProgress.place(of: incompleteSet.identity, in: workout))
  }

  func testOmittedRequiredDurationBlocksCompletionOnWatch() throws {
    var workout = session(done: [true, true, true])
    workout.exercises[1].sets[0].durationSeconds = nil
    let incomplete = progress(workout)
    XCTAssertEqual(incomplete.blocked, .incompleteMeasurements)
    XCTAssertEqual(try XCTUnwrap(incomplete.set).target, "Measurements needed")
  }

  func testRestIsADeadlinePausedSecondsOrNothing() throws {
    let end = now.addingTimeInterval(75)
    let running = try XCTUnwrap(
      progress(session(restEnd: end.timeIntervalSince1970 * 1_000)).rest)
    XCTAssertEqual(running.endsAt, end)
    XCTAssertNil(running.pausedSeconds)
    XCTAssertEqual(running.totalSeconds, 120, "The squat's own rest, not the session's")

    // "+15 s" past the programmed rest: the span grows to the time left.
    let extended = try XCTUnwrap(
      progress(session(restEnd: now.addingTimeInterval(150).timeIntervalSince1970 * 1_000)).rest)
    XCTAssertEqual(extended.totalSeconds, 150)

    let paused = try XCTUnwrap(progress(session(restPaused: 40.2)).rest)
    XCTAssertNil(paused.endsAt)
    XCTAssertEqual(paused.pausedSeconds, 41)

    XCTAssertNil(
      progress(session(restEnd: now.addingTimeInterval(-1).timeIntervalSince1970 * 1_000)).rest,
      "An expired rest is not resting")
    XCTAssertNil(progress(session()).rest)
  }

  func testLongNamesAreClipped() {
    var long = session()
    long.exercises[0].exerciseId = "long"
    let name = String(repeating: "Bulgarian split squat ", count: 6)
    let described = WatchSetProgress(
      session: long,
      exercise: { _ in
        Exercise(id: "long", name: name, muscle: "", equipment: "", description: "")
      }, now: now, locale: locale)
    XCTAssertLessThanOrEqual(described.exercise.count, 40)
    XCTAssertNotNil(WatchSetMessage(data: try! WatchSetMessage.progress(described).encoded()))
  }

  // MARK: - Matching a Watch tap

  func testATapMatchesOnlyTheSetStillOnOffer() throws {
    let current = session()
    let identity = try XCTUnwrap(progress(current).set?.identity)
    let place = try XCTUnwrap(WatchSetProgress.place(of: identity, in: current))
    XCTAssertEqual(place.entryIndex, 0)
    XCTAssertEqual(place.setIndex, 1)

    // The same tap again once the set is ticked: ignored.
    var ticked = current
    ticked.exercises[0].sets[1].done = true
    XCTAssertNil(WatchSetProgress.place(of: identity, in: ticked))

    // The target was edited on the iPhone after the Watch showed it: ignored.
    var edited = current
    edited.exercises[0].sets[1].weight = 62.5
    XCTAssertNil(WatchSetProgress.place(of: identity, in: edited))

    // A set was removed, so another set now sits at that position: ignored.
    var shorter = current
    shorter.exercises[0].sets.remove(at: 2)
    XCTAssertNil(WatchSetProgress.place(of: identity, in: shorter))

    // Another workout with the same shape: ignored.
    var other = current
    other.id = "workout-2"
    XCTAssertNil(WatchSetProgress.place(of: identity, in: other))

    // A set further on, which the iPhone isn't offering: ignored.
    let later = WatchSetIdentity(session: current, entryIndex: 0, setIndex: 2)
    XCTAssertNil(WatchSetProgress.place(of: later, in: current))
  }

  func testTheTokenIsStableForTheSameSet() {
    let first = WatchSetIdentity(session: session(), entryIndex: 0, setIndex: 1)
    let again = WatchSetIdentity(session: session(), entryIndex: 0, setIndex: 1)
    XCTAssertEqual(first, again)
    XCTAssertEqual(first.token.count, 16)
    XCTAssertEqual(WatchSetIdentity.token(["a"]), "af63dc4c8601ec8c", "FNV-1a, fixed forever")
  }

  // MARK: - The wire

  func testEveryMessageReadsBack() throws {
    let deadline = now.addingTimeInterval(60).timeIntervalSince1970 * 1_000
    let resting = progress(session(restEnd: deadline))
    let identity = try XCTUnwrap(resting.set?.identity)
    let messages: [WatchSetMessage] = [
      .progress(resting),
      .progress(WatchSetProgress(
        sessionID: "w", sentAt: now, exercise: "Squat", set: nil, rest: nil,
        blocked: .iPhoneLocked)),
      .cleared(sentAt: now),
      .unavailable(sentAt: now, reason: .iPhoneLocked),
      .complete(identity),
      .answer(identity, .logged),
      .answer(identity, .alreadyLogged),
      .answer(identity, .changed),
      .answer(identity, .notSaved),
      .answer(identity, .locked),
      .skipRest(sessionID: "workout-1"),
      .skipRestAtRevision(sessionID: "workout-1", revision: 42),
      .skipRestAtRevision(sessionID: "workout-1", revision: 4_294_967_296),
      .requestProgress,
    ]
    for message in messages {
      XCTAssertEqual(WatchSetMessage(data: try message.encoded()), message)
    }
  }

  func testItIsVersionedAndNamesItsKind() throws {
    let data = try WatchSetMessage.requestProgress.encoded()
    let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    XCTAssertEqual(object["formaSet"] as? Int, 1)
    XCTAssertEqual(object["kind"] as? String, "requestProgress")
  }

  func testUnknownKindsAndFieldsFromALaterBuild() throws {
    XCTAssertNil(WatchSetMessage(data: Data(#"{"formaSet":1,"kind":"undoSet"}"#.utf8)))
    XCTAssertNil(WatchSetMessage(data: Data(#"{"kind":"requestProgress"}"#.utf8)))
    XCTAssertNil(WatchSetMessage(data: Data(#"{"formaSet":0,"kind":"requestProgress"}"#.utf8)))
    // A later version that only added fields still reads.
    let later = #"""
      {"formaSet":2,"kind":"progress","colour":"lime","progress":{"sessionID":"w","sentAt":1800000000,
      "exercise":"Squat","heartZone":3,"blocked":"watchBusy","set":{"identity":{"sessionID":"w",
      "entryID":"e","setIndex":0,"token":"0123456789abcdef"},"number":1,"count":3,"target":"60 kg × 8 reps",
      "spokenTarget":"60 kilograms, 8 reps","icon":"dumbbell"}}}
      """#
    guard case .progress(let progress)? = WatchSetMessage(data: Data(later.utf8)) else {
      return XCTFail("A later version's progress should read")
    }
    XCTAssertEqual(progress.set?.number, 1)
    XCTAssertEqual(progress.blocked, .iPhoneLocked, "An unknown reason still blocks the tap")

    let answer = #"""
      {"formaSet":1,"kind":"answer","outcome":"queued","identity":{"sessionID":"w","entryID":"e",
      "setIndex":0,"token":"0123456789abcdef"}}
      """#
    guard case .answer(_, let outcome)? = WatchSetMessage(data: Data(answer.utf8)) else {
      return XCTFail("An answer with a later outcome should read")
    }
    XCTAssertEqual(outcome, .notSaved, "Never confirmed as ticked")
  }

  func testMalformedOrOutOfBoundsMessagesAreDropped() throws {
    let base = progress(session())
    var wrongSession = base
    wrongSession.set?.identity.sessionID = "someone-else"
    var badNumber = base
    badNumber.set?.number = 9
    var emptyName = base
    emptyName.exercise = ""
    var bothRests = base
    bothRests.rest = WatchRest(endsAt: now, pausedSeconds: 10, totalSeconds: 90)
    for bad in [wrongSession, badNumber, emptyName, bothRests] {
      XCTAssertNil(WatchSetMessage(data: try WatchSetMessage.progress(bad).encoded()))
    }
    XCTAssertNil(WatchSetMessage(data: Data("not json".utf8)))
    XCTAssertNil(WatchSetMessage(data: Data(count: 9_000)))
    let invalidSkip = WatchSetMessage.skipRestAtRevision(sessionID: "workout-1", revision: -1)
    XCTAssertNil(WatchSetMessage(data: try invalidSkip.encoded()))
  }

  /// What an older iPhone or Watch build makes of the new messages, and what
  /// this build makes of the existing ones: neither reads the other.
  func testOlderBuildsAndTheExistingMessagesNeverMixUp() throws {
    let all: [WatchSetMessage] = [
      .progress(progress(session())), .cleared(sentAt: now),
      .unavailable(sentAt: now, reason: .iPhoneLocked),
      .complete(WatchSetIdentity(session: session(), entryIndex: 0, setIndex: 1)),
      .answer(WatchSetIdentity(session: session(), entryIndex: 0, setIndex: 1), .logged),
      .skipRest(sessionID: "workout-1"), .requestProgress,
    ]
    for message in all {
      let data = try message.encoded()
      XCTAssertNil(
        try? JSONDecoder().decode(LegacyWorkoutMessage.self, from: data),
        "An older build's message decoder drops \(message)")
    }
    // `WatchWorkoutMessage`'s own shapes, as Swift encodes that enum.
    let existing = [
      #"{"metrics":{"_0":{"state":"running","startedAt":0,"elapsed":12}}}"#,
      #"{"pause":{}}"#, #"{"resume":{}}"#, #"{"end":{"save":true}}"#,
    ]
    for json in existing {
      XCTAssertNotNil(try? JSONDecoder().decode(LegacyWorkoutMessage.self, from: Data(json.utf8)))
      XCTAssertNil(WatchSetMessage(data: Data(json.utf8)), json)
    }
  }

  func testSameContentIgnoresOnlyWhenItWasSent() {
    let first = progress(session())
    let later = progress(session(), at: now.addingTimeInterval(30))
    XCTAssertTrue(later.sameContent(as: first))
    var ticked = session()
    ticked.exercises[0].sets[1].done = true
    XCTAssertFalse(progress(ticked).sameContent(as: first))
    XCTAssertFalse(first.sameContent(as: nil))
  }
}

/// The shape `WatchWorkoutMessage` (Shared, not in this package) has on
/// builds that predate set logging: Swift's synthesized enum coding with
/// these four cases.
private enum LegacyWorkoutMessage: Codable {
  case metrics(LegacyMetrics)
  case pause
  case resume
  case end(save: Bool, recording: UUID? = nil)
}

private struct LegacyMetrics: Codable {
  var state: String
  var startedAt: Date
  var elapsed: TimeInterval
}
