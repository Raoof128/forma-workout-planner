import Foundation
import XCTest

@testable import FORMASurfaces

final class TrainingSnapshotTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_793_200_000)

  private func fixture() -> TrainingSnapshot {
    TrainingSnapshot(
      epoch: "installation-owner-epoch", revision: 7, generatedAt: now,
      expiresAt: now.addingTimeInterval(3600), state: .ready,
      routine: .init(id: "legacy/تست?1&x=✓", name: "Upper body", exercises: 4, minutes: 35),
      active: .init(id: "active", name: "Upper body", completedSets: 2, totalSets: 12),
      week: .init(sessions: 3, goal: 4, days: [true, false, true, false, false, false, false]))
  }

  func testRoundTripAndCarryWindowEndRemoveAllPersonalContent() throws {
    let value = fixture()
    let data = try JSONEncoder().encode(value)
    XCTAssertEqual(try TrainingSnapshot.decode(data, at: now), value)
    let carryEnd = value.expiresAt.addingTimeInterval(TrainingSnapshot.carryWindow)
    let expired = try TrainingSnapshot.decode(data, at: carryEnd)
    XCTAssertEqual(expired.state, .stale)
    XCTAssertNil(expired.active)
    XCTAssertNil(expired.routine)
    XCTAssertNil(expired.week)
  }

  func testNextRoutineSurvivesMidnightButSavedWorkoutDoesNot() throws {
    let value = fixture()
    let data = try JSONEncoder().encode(value)
    let carried = try TrainingSnapshot.decode(data, at: value.expiresAt)
    XCTAssertEqual(carried.state, .ready)
    XCTAssertTrue(carried.carriedOver)
    XCTAssertEqual(carried.routine, value.routine)
    XCTAssertNil(carried.active)
    XCTAssertEqual(carried.week, value.week)
    // The carried flag is presentation state and never enters the file contract.
    XCTAssertFalse(
      String(decoding: try JSONEncoder().encode(carried), as: UTF8.self).contains("carriedOver"))
    XCTAssertEqual(
      value.visibilityBoundaries(after: now),
      [value.expiresAt, value.expiresAt.addingTimeInterval(TrainingSnapshot.carryWindow)])
    XCTAssertEqual(value.visibilityBoundaries(after: value.expiresAt).count, 1)
  }

  func testWeeklyCountRollsOverOnANewTrainingWeekOnly() throws {
    // Sunday 2026-10-04 22:00 Sydney; the next training week starts Monday 00:00 Sydney.
    let sunday = Date(timeIntervalSince1970: 1_791_111_600)
    var value = fixture()
    value.generatedAt = sunday
    value.expiresAt = sunday.addingTimeInterval(3600)
    value.week = .init(sessions: 3, goal: 4, days: [true, true, true, false, false, false, false])
    let lateSunday = value.visible(at: sunday.addingTimeInterval(5400))
    XCTAssertTrue(lateSunday.carriedOver)
    XCTAssertEqual(lateSunday.week?.sessions, 3)
    let week = try XCTUnwrap(
      TrainingCalendar.calendar.dateInterval(of: .weekOfYear, for: sunday))
    XCTAssertTrue(TrainingCalendar.isSameWeek(sunday, week.end.addingTimeInterval(-0.001)))
    XCTAssertFalse(TrainingCalendar.isSameWeek(sunday, week.end))
    XCTAssertFalse(TrainingCalendar.isSameWeek(week.end, sunday))
    let midnight = value.visible(at: week.end)
    XCTAssertEqual(
      midnight.week, .init(sessions: 0, goal: 4, days: Array(repeating: false, count: 7)))
    let monday = value.visible(at: sunday.addingTimeInterval(3 * 3600))
    XCTAssertEqual(
      monday.week, .init(sessions: 0, goal: 4, days: Array(repeating: false, count: 7)))
    XCTAssertEqual(monday.routine, value.routine)

    let plan = TrainingTimelinePlan.make(from: .snapshot(value), at: sunday)
    let carryEnd = value.expiresAt.addingTimeInterval(TrainingSnapshot.carryWindow)
    XCTAssertEqual(
      plan.entries.map(\.date), [sunday, value.expiresAt, week.end, carryEnd])
    XCTAssertEqual(plan.entries[2].snapshot.week, midnight.week)
    XCTAssertEqual(plan.entries[2].snapshot.routine, value.routine)
    XCTAssertEqual(value.visibilityBoundaries(after: week.end).count, 1)
  }

  func testCorruptFutureUnsupportedAndUnboundedPayloadsFailClosed() throws {
    XCTAssertThrowsError(try TrainingSnapshot.decode(Data("{}".utf8), at: now))
    XCTAssertThrowsError(try TrainingSnapshot.decode(Data(repeating: 32, count: 32_769), at: now))
    for kind in 0..<5 {
      var value = fixture()
      switch kind {
      case 0: value.version = 2
      case 1: value.generatedAt = now.addingTimeInterval(120)
      case 2: value.week?.days = []
      case 3: value.active?.completedSets = 100
      default: value.state = .hidden  // Hidden snapshots may not carry a previous owner's data.
      }
      XCTAssertThrowsError(try TrainingSnapshot.decode(JSONEncoder().encode(value), at: now))
    }
  }

  func testRoutesPreserveCanonicalIDsAndRejectAmbiguity() {
    let id = "legacy/تست?1&x=✓ #+%"
    let route = WidgetRoute.routine(id: id, epoch: "random-epoch")
    XCTAssertEqual(WidgetRoute(url: route.url), route)
    XCTAssertEqual(
      WidgetRoute(url: WidgetRoute.active(id: id, epoch: "epoch").url),
      .active(id: id, epoch: "epoch"))
    XCTAssertEqual(
      WidgetRoute(url: WidgetRoute.workout(id: id, epoch: "epoch").url),
      .workout(id: id, epoch: "epoch"))
    for text in [
      "https://widget/routine?id=a&epoch=b", "forma://widget/routine?id=a&id=b",
      "forma://widget/active?id=&epoch=x", "forma://widget/today?extra=x",
      "forma://widget/workout?id=a", "forma://widget/workout?id=a&epoch=b&x=c",
      "forma://widget/workout?id=a&epoch=", "forma://widget/workout/extra?id=a&epoch=b",
      "forma://attacker/today", "forma://widget/progress#x",
      "forma://user@widget/today", "forma://widget:80/today",
    ] {
      XCTAssertNil(WidgetRoute(url: URL(string: text)!))
    }
  }

  /// The Live Activity's link (audit 2026-11-02 H1) is its own path, so the app can route it
  /// without the widget-sharing gate that guards `active`.
  func testWorkoutRouteIsDistinctFromTheWidgetResumeRoute() throws {
    let workout = WidgetRoute.workout(id: "s1", epoch: "owner")
    XCTAssertEqual(workout.url.absoluteString, "forma://widget/workout?id=s1&epoch=owner")
    XCTAssertNotEqual(workout, .active(id: "s1", epoch: "owner"))
    XCTAssertEqual(
      WidgetRoute(url: try XCTUnwrap(URL(string: "forma://widget/active?id=s1&epoch=owner"))),
      .active(id: "s1", epoch: "owner"))
  }

  func testOlderPublicationCannotRestorePreviousOwnerEvenWithLargerRevision() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let writer = SnapshotFileWriter(url: url)
    var old = fixture()
    old.revision = 900
    let first = try await writer.publish(old, sequence: 1)
    try writer.invalidate(epoch: "new-owner", at: now, sequence: 3)
    let delayed = try await writer.publish(old, sequence: 2)
    XCTAssertTrue(first)
    XCTAssertFalse(delayed)
    let hidden = try TrainingSnapshot.decode(Data(contentsOf: url), at: now)
    XCTAssertEqual(hidden.state, .hidden)
    XCTAssertEqual(hidden.epoch, "new-owner")
    XCTAssertNil(hidden.routine)
    XCTAssertNil(hidden.active)
    XCTAssertNil(hidden.week)
  }

  func testInvalidationRemovesOldSnapshotWhenReplacingItFails() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let url = directory.appendingPathComponent(TrainingSnapshot.filename)
    let old = fixture()
    try JSONEncoder().encode(old).write(to: url)
    let writer = SnapshotFileWriter(url: url) { _, _ in
      throw CocoaError(.fileWriteNoPermission)
    }

    try writer.invalidate(epoch: "new-owner", at: now, sequence: 3)

    XCTAssertEqual(SnapshotReader.read(url: url, at: now), .unavailable)
    let delayed = try await writer.publish(old, sequence: 2)
    XCTAssertFalse(delayed)
  }
}
