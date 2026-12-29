import XCTest

@testable import FORMACore

final class MovementMatchTests: XCTestCase {
  private func movement(_ id: String, _ name: String, _ equipment: String) -> Exercise {
    Exercise(
      id: id, name: name, muscle: "Chest", equipment: equipment,
      description: "", guide: "Technique for \(name)")
  }

  private var source: Exercise { movement("bench", "Barbell bench press", "Barbell") }

  func testPrefersNameOverlapAndDistinctEquipmentInCatalogueOrder() {
    let catalog = [
      source,
      movement("fly", "Cable fly", "Cable"),
      movement("decline", "Decline dumbbell bench press", "Dumbbell"),
      movement("db", "Dumbbell bench press", "Bench + Dumbbell"),
      movement("machine", "Machine bench press", "Chest press machine"),
      movement("smith", "Smith machine bench press", "Smith machine"),
      movement("band", "Band chest press", "Band"),
    ]
    XCTAssertEqual(
      MovementMatch.options(for: source, in: catalog).map(\.id), ["db", "machine", "band"])
  }

  func testNoUnrelatedExerciseDisplacesAnotherMatchForEquipmentVariety() {
    let catalog = [
      source, movement("a", "Machine press", "Machine"), movement("b", "Chest press", "Machine"),
      movement("c", "Incline press", "Machine"), movement("d", "Cable fly", "Cable"),
    ]
    XCTAssertEqual(MovementMatch.options(for: source, in: catalog).map(\.id), ["a", "b", "c"])
  }

  func testOnlyConsidersDifferentFamiliesAndSelectableGuides() {
    let match = movement("db", "Dumbbell bench press", "Bench + Dumbbell")
    var retired = movement("retired", "Retired exercise", "Cable")
    retired.selectable = false
    var alias = movement("alias", "Renamed exercise", "Machine")
    alias.canonicalId = source.id
    var shared = movement("shared", "Shared guide", "Machine")
    shared.guideId = source.guideId
    var unavailable = movement("missing", "Unavailable", "Cable")
    unavailable.guideUnavailable = true
    var blank = movement("empty", "Empty", "Machine")
    blank.guide = "  \n"
    var otherMuscle = movement("back", "Back", "Cable")
    otherMuscle.muscle = "Back"
    let rejected = [
      retired, alias, shared, unavailable, blank, otherMuscle,
      movement("mixed", "Mixed", "Dumbbell + SZ-Bar"), movement("ez", "EZ", "EZ bar"),
      movement("band", "With bands", "Barbell + Band"), movement("none", "No label", "  "),
      movement("special", "Special", "Specialty equipment"),
    ]
    for invalid in rejected {
      XCTAssertTrue(
        MovementMatch.options(for: source, in: [source, invalid]).isEmpty, invalid.id)
    }
    XCTAssertEqual(MovementMatch.options(for: source, in: [source, match, match]), [match])
    XCTAssertTrue(MovementMatch.options(for: source, in: [match]).isEmpty)
    XCTAssertTrue(MovementMatch.options(for: retired, in: [retired, match]).isEmpty)
  }

  func testRequiresExactKnownTrackingSideAndTimerSemantics() {
    for metric in ["load_reps", "duration", "duration_distance", "load_distance"] {
      var original = source
      original.metric = metric
      var other = movement("other", "Cable fly", "Cable")
      other.metric = metric
      XCTAssertEqual(MovementMatch.options(for: original, in: [original, other]), [other])
      let changes: [(inout Exercise) -> Void] = [
        { $0.metric = "unknown" }, { $0.loadType = "added" },
        { $0.perSide = true }, { $0.side = "leg" }, { $0.usesHoldTimer = true },
        { $0.holdUnit.seconds = 60 }, { $0.holdUnit.key = "reps" },
      ]
      for change in changes {
        var incompatible = other
        change(&incompatible)
        XCTAssertTrue(MovementMatch.options(for: original, in: [original, incompatible]).isEmpty)
      }
    }
    var original = source
    original.metric = "unknown"
    var unknown = movement("unknown", "Cable fly", "Cable")
    unknown.metric = "unknown"
    XCTAssertTrue(MovementMatch.options(for: original, in: [original, unknown]).isEmpty)
  }

  func testBundledBenchOffersTheDumbbellGuideAndKeepsItsOwnDefaults() throws {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("FORMA/Resources/catalog.json")
    let catalog = try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
    let bench = try XCTUnwrap(catalog.first { $0.id == "bench" })
    let dumbbell = try XCTUnwrap(catalog.first { $0.id == "db-dumbbell-bench-press" })
    let options = MovementMatch.options(for: bench, in: catalog)
    XCTAssertEqual(options.first, dumbbell)
    XCTAssertLessThanOrEqual(options.count, 3)
    XCTAssertEqual(Set(options.map(\.id)).count, options.count)
  }
}
