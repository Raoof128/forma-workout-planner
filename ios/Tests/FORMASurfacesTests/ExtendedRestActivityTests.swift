import Foundation
import XCTest

@testable import FORMASurfaces

/// LA-1: "+15 s" moves the rest's end without changing its programmed length. The Lock Screen,
/// Dynamic Island and Smart Stack count down `restStart...restEnd`, so a range shorter than the
/// time left would show less than is left and park the ring until the extra time ran out.
final class ExtendedRestActivityTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_793_200_000)

  private func input(restEnd: Date?, restSeconds: Int) -> WorkoutActivityState.Input {
    .init(
      sessionID: "session-1", title: "Upper body", exercise: "Bench press", exerciseIndex: 0,
      exerciseCount: 3, exerciseDoneSets: 1, exerciseSetCount: 3, doneSets: 1, totalSets: 9,
      startedAt: now.addingTimeInterval(-600), restEnd: restEnd, restPausedSeconds: nil,
      restSeconds: restSeconds)
  }

  func testARestExtendedPastItsProgrammedLengthStartsNoLaterThanNow() throws {
    // 90 s programmed, +15 s pressed at once: 105 s left.
    let end = now.addingTimeInterval(105)
    let state = WorkoutActivityState(input(restEnd: end, restSeconds: 90), now: now)
    let start = try XCTUnwrap(state.restStart)
    XCTAssertLessThanOrEqual(start, now)
    XCTAssertEqual(state.restTotalSeconds, 105)
    XCTAssertEqual(state.restEnd, end)
  }

  func testAPausedRestPushedToTenMinutesThenResumedShowsAllOfIt() throws {
    let end = now.addingTimeInterval(600)
    let state = WorkoutActivityState(input(restEnd: end, restSeconds: 90), now: now)
    XCTAssertEqual(state.restTotalSeconds, 600)
    XCTAssertEqual(try XCTUnwrap(state.restStart), now)
  }

  func testAFractionalDeadlineRoundsUpSoTheRangeStillCoversNow() throws {
    let end = now.addingTimeInterval(104.4)
    let state = WorkoutActivityState(input(restEnd: end, restSeconds: 90), now: now)
    XCTAssertEqual(state.restTotalSeconds, 105)
    XCTAssertLessThanOrEqual(try XCTUnwrap(state.restStart), now)
  }

  func testAnOrdinaryRestKeepsItsProgrammedLengthWhateverTheClock() {
    let end = now.addingTimeInterval(80)
    let earlier = WorkoutActivityState(input(restEnd: end, restSeconds: 90), now: now)
    let later = WorkoutActivityState(
      input(restEnd: end, restSeconds: 90), now: now.addingTimeInterval(30))
    XCTAssertEqual(earlier.restTotalSeconds, 90)
    XCTAssertEqual(earlier, later)
  }
}

/// A18-03: the widget's weekday names follow the app's own language, like Today's week strip,
/// rather than the device's region, so a VoiceOver label never mixes two languages.
final class WidgetWeekdayLanguageTests: XCTestCase {
  func testDefaultWeekdayNamesUseTheAppLanguage() {
    let app = TrainingPresentation.appLocale
    XCTAssertEqual(TrainingPresentation.weekdayNames(), TrainingPresentation.weekdayNames(locale: app))
    XCTAssertEqual(
      TrainingPresentation.weekdayInitials(), TrainingPresentation.weekdayInitials(locale: app))
    XCTAssertEqual(
      app.identifier, Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en").identifier)
  }
}
