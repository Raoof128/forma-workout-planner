import Foundation
import XCTest

@testable import FORMACore

/// A18-04: VoiceOver reads a set in words, so "m" is never taken for minutes.
final class SpokenMeasurementTests: XCTestCase {
  private let locale = Locale(identifier: "en_AU")

  private func exercise(id: String = "movement", metric: String = "load_reps", loadType: String = "load")
    -> Exercise
  {
    Exercise(
      id: id, name: "Movement", muscle: "Full body", equipment: "Equipment", description: "",
      metric: metric, loadType: loadType)
  }

  func testTimeAndDistanceUseWholeWords() {
    let set = LoggedSet(weight: 25, reps: 1, durationSeconds: 30, distanceMeters: 400, done: true)
    XCTAssertEqual(
      MeasurementText.spokenSummary(set, exercise: exercise(metric: "duration_distance"), locale: locale),
      "30 seconds, 400 metres, 25 kilograms")
    let unloaded = LoggedSet(weight: 0, reps: 1, durationSeconds: 1, distanceMeters: 1, done: true)
    XCTAssertEqual(
      MeasurementText.spokenSummary(
        unloaded, exercise: exercise(metric: "duration_distance"), locale: locale),
      "1 second, 1 metre")
    XCTAssertEqual(
      MeasurementText.spokenSummary(set, exercise: exercise(metric: "duration"), locale: locale),
      "30 seconds, 25 kilograms")
    XCTAssertEqual(
      MeasurementText.spokenSummary(set, exercise: exercise(metric: "load_distance"), locale: locale),
      "25 kilograms, 400 metres")
  }

  func testLiftsSidesAndThePlank() {
    XCTAssertEqual(
      MeasurementText.spokenSummary(
        LoggedSet(weight: 12.5, reps: 8, done: true), exercise: exercise(), locale: locale),
      "12.5 kilograms, 8 reps")
    XCTAssertEqual(
      MeasurementText.spokenSummary(
        LoggedSet(weight: 1, reps: 1, done: true), exercise: exercise(), locale: locale),
      "1 kilogram, 1 rep")
    XCTAssertEqual(
      MeasurementText.spokenSummary(
        LoggedSet(weight: 20, reps: 19, sides: SetSides(left: 12, right: 7), done: true),
        exercise: exercise(), locale: locale),
      "20 kilograms, 12 left, 7 right")
    XCTAssertEqual(
      MeasurementText.spokenSummary(
        LoggedSet(weight: 0, reps: 6, done: true),
        exercise: exercise(id: "plank", loadType: "none"), locale: locale),
      "6 reps, 10 seconds per rep")
    for text in [
      MeasurementText.spokenSummary(
        LoggedSet(weight: 0, reps: 1, durationSeconds: 45, distanceMeters: 80, done: true),
        exercise: exercise(metric: "duration_distance"), locale: locale)
    ] {
      let words = text.split { !$0.isLetter }.map(String.init)
      XCTAssertFalse(words.contains("m"), text)
      XCTAssertFalse(words.contains("sec"), text)
    }
  }
}
