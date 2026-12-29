import FORMACore
import XCTest

@testable import FORMA

@MainActor
final class SessionPrintTests: XCTestCase {
  func testOnlyCompletedAndPlannedCountsCanChangeAPrint() {
    let row = SessionEntry(
      exerciseId: "squat",
      sets: [LoggedSet(weight: 60, done: true), LoggedSet(weight: 64, done: false)])
    let workout = WorkoutSession(name: "Legs", startedAt: 100, exercises: [row])
    var redacted = workout
    redacted.name = "Other name"
    redacted.startedAt = 4_500
    redacted.watch = WorkoutWatchSummary(elapsedSeconds: 100, averageHeartRate: 90)
    redacted.exercises[0].sets[0].weight = 80
    redacted.exercises[0].sets[0].reps = 11
    XCTAssertEqual(SessionPrintArt(workout), SessionPrintArt(redacted))
    redacted.exercises[0].sets[1].done = true
    XCTAssertNotEqual(SessionPrintArt(workout), SessionPrintArt(redacted))
  }

  func testLargestSupportedPrintGroupsAdjacentExercisesWithoutLosingCounts() {
    let input = (0..<100).map { $0 + 1 }
    let art = SessionPrintArt(counts: input, completed: input.map { $0 - 1 })
    XCTAssertTrue(art.grouped)
    XCTAssertEqual(art.rows, 100)
    XCTAssertEqual(art.bands.count, 16)
    XCTAssertEqual(art.total, 5050)
    XCTAssertEqual(art.done, 4950)
    XCTAssertEqual(art.bands.first, .init(done: 15, total: 21))
    XCTAssertEqual(art.bands.last, .init(done: 672, total: 679))
  }

  func testInvalidDimensionsAndCountsStayBounded() async {
    let art = SessionPrintArt(counts: [Int.max, -1, 3], completed: [Int.max, 5])
    XCTAssertEqual(art.total, 103)
    XCTAssertEqual(art.done, 100)
    let empty = SessionPrintArt(counts: [], completed: [Int.max])
    XCTAssertTrue(empty.bands.isEmpty)
    let image = await SessionPrintRenderer.shared.image(for: empty, finish: .lime, size: .poster)
    XCTAssertNil(image)
  }

  func testTurningThePrintTakesTheShortArcAndWraps() {
    let first = SessionPrintAngle()
    let last = SessionPrintAngle(-1)
    XCTAssertEqual(last.index, 7)
    XCTAssertEqual(first, SessionPrintAngle(8))
    XCTAssertEqual(SessionPrintAngle(Int.min), first)
    XCTAssertEqual(SessionPrintAngle(Int.max), last)
    XCTAssertEqual(last.description, "View 8 of 8")
    XCTAssertEqual(last.angle(from: first, progress: .nan), first.radians)
    XCTAssertEqual(last.angle(from: first, progress: -1), first.radians)
    XCTAssertEqual(last.angle(from: first, progress: 1), last.radians)
    XCTAssertEqual(last.angle(from: first, progress: 0.5), -.pi / 8, accuracy: 1e-10)
    XCTAssertEqual(first.angle(from: last, progress: 0.5), 15 * .pi / 8, accuracy: 1e-10)
  }

  func testEveryPrintAngleRendersDifferentGeometryAtTheSameSize() async throws {
    let art = SessionPrintArt(counts: [3, 2, 1], completed: [1, 2, 1])
    let renderer = SessionPrintRenderer.shared
    let invalid = await renderer.image(for: art, finish: .ice, size: .turning, rotation: .nan)
    XCTAssertNil(invalid)
    var frames = Set<Data>()
    for index in 0..<SessionPrintAngle.count {
      let plate = await renderer.image(
        for: art, finish: .ice, size: .turning, rotation: SessionPrintAngle(index).radians)
      let image = try XCTUnwrap(plate)
      XCTAssertEqual(image.width, 498)
      XCTAssertEqual(image.height, 435)
      let bytes = try XCTUnwrap(image.dataProvider?.data)
      XCTAssertTrue(frames.insert(bytes as Data).inserted)
    }
    XCTAssertEqual(frames.count, 8)
  }

  func testPosterUsesFixedSizeAndAllFinishesRender() async throws {
    let art = SessionPrintArt(counts: [3, 2, 2, 1, 1, 1], completed: [3, 1, 1, 0, 0, 1])
    XCTAssertEqual(art.spokenSummary, "6 of 10 sets completed across 6 exercises.")
    var data = Set<Data>()
    for color in SessionPrintArt.Finish.allCases {
      let plate = await SessionPrintRenderer.shared.image(for: art, finish: color, size: .poster)
      let image = try XCTUnwrap(
        SessionPrintPoster.render(art: art, finish: color, plate: XCTUnwrap(plate)))
      XCTAssertEqual(image.cgImage?.width, 1080)
      XCTAssertEqual(image.cgImage?.height, 1350)
      let bytes = try XCTUnwrap(image.pngData())
      XCTAssertTrue(data.insert(bytes).inserted)
      let evidence = XCTAttachment(image: image)
      evidence.name = "30-print-\(color.rawValue.lowercased())"
      evidence.lifetime = .keepAlways
      add(evidence)
    }
  }

  func testWatchDisclosureExplainsDestinationAndChoice() {
    let guest = StartWorkoutSheet.watchDisclosure(signedIn: false)
    let member = StartWorkoutSheet.watchDisclosure(signedIn: true)
    XCTAssertTrue(guest.contains("guest history"))
    XCTAssertTrue(member.contains("sync to your FORMA account"))
    for description in [guest, member] {
      XCTAssertTrue(description.contains("heart rate"))
      XCTAssertTrue(description.contains("active energy"))
      XCTAssertTrue(description.contains("iPhone only"))
    }
  }
}
