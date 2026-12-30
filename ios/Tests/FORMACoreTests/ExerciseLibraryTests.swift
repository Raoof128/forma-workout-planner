import XCTest

@testable import FORMACore

final class ExerciseLibraryTests: XCTestCase {
  private static let bundledCatalog: [Exercise] = {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("FORMA/Resources/catalog.json")
    guard let data = try? Data(contentsOf: url),
      let catalog = try? JSONDecoder().decode([Exercise].self, from: data)
    else { return [] }
    return catalog
  }()

  private func catalog() throws -> [Exercise] {
    let catalog = Self.bundledCatalog
    try XCTSkipIf(catalog.isEmpty, "bundled catalogue missing")
    return catalog
  }

  private func exercise(
    _ id: String, _ name: String, muscle: String = "Chest", equipment: String = "Barbell",
    selectable: Bool = true, aliases: [String] = []
  ) -> Exercise {
    Exercise(
      id: id, name: name, muscle: muscle, equipment: equipment, description: "",
      selectable: selectable, aliases: aliases)
  }

  func testExerciseAndGuideRetainTheirOwnCredits() throws {
    let entries = try catalog()
    XCTAssertEqual(entries.count, 1711)
    var selected = 0
    var repaired = 0
    var legacy = 0
    for exercise in entries {
      let record = exercise.separateRecordSource
      if exercise.rawSource == exercise.source || exercise.rawSource == nil {
        XCTAssertNil(record, exercise.id)
      } else {
        XCTAssertEqual(record, exercise.rawSource, exercise.id)
        if exercise.selectable {
          selected += 1
          if exercise.source == nil { repaired += 1 }
        } else {
          legacy += 1
        }
      }
    }
    XCTAssertEqual(selected, 36)
    XCTAssertEqual(repaired, 32)
    XCTAssertEqual(legacy, 260)
  }

  func testSameURLDoesNotHideDifferentCreditNotices() {
    var entry = exercise("test", "Example")
    entry.source = ExerciseSource(title: "A", url: "https://example.org", modified: "Shortened")
    entry.rawSource = entry.source
    XCTAssertNil(entry.separateRecordSource)
    entry.rawSource?.modified = "Original"
    XCTAssertEqual(entry.separateRecordSource?.modified, "Original")
    entry.rawSource = nil
    XCTAssertNil(entry.separateRecordSource)
  }

  // MARK: Equipment groups

  func testEquipmentGroupsCombinationsAndMachines() {
    XCTAssertEqual(EquipmentFamily.families(of: "Barbell"), [.barbell])
    XCTAssertEqual(EquipmentFamily.families(of: "Barbell + Band"), [.barbell, .band])
    XCTAssertEqual(EquipmentFamily.families(of: "Bench + Dumbbell"), [.dumbbell])
    XCTAssertEqual(EquipmentFamily.families(of: "EZ bar"), [.barbell])
    XCTAssertEqual(EquipmentFamily.families(of: "Dumbbell + SZ-Bar"), [.dumbbell, .barbell])
    XCTAssertEqual(EquipmentFamily.families(of: "Cable machine + Incline bench"), [.cable])
    XCTAssertEqual(EquipmentFamily.families(of: "Smith machine"), [.machine])
    XCTAssertEqual(EquipmentFamily.families(of: "Assisted dip / chin station"), [.machine])
    XCTAssertEqual(EquipmentFamily.families(of: "Resistance band"), [.band])
    XCTAssertEqual(
      EquipmentFamily.families(of: "Pull-up bar + none (bodyweight exercise)"), [.bodyweight])
    XCTAssertEqual(EquipmentFamily.families(of: "Kettlebell"), [.kettlebell])
    XCTAssertEqual(EquipmentFamily.families(of: "Specialty equipment"), [.other])
    // A bench, bar or mat on its own carries the body; beside a load it adds nothing.
    XCTAssertEqual(EquipmentFamily.families(of: "Bench"), [.bodyweight])
    XCTAssertEqual(EquipmentFamily.families(of: "Bench + Incline bench"), [.bodyweight])
    XCTAssertEqual(EquipmentFamily.families(of: "Pull-up bar"), [.bodyweight])
    XCTAssertEqual(
      EquipmentFamily.families(of: "Barbell + Dumbbell + Pull-up bar"), [.barbell, .dumbbell])
    XCTAssertEqual(EquipmentFamily.families(of: "Bench + Medicine ball"), [.other])
    XCTAssertEqual(EquipmentFamily.families(of: ""), [.other])
  }

  func testEveryBundledEquipmentValueHasAGroup() throws {
    let index = ExerciseLibraryIndex(catalog: try catalog())
    for family in EquipmentFamily.allCases {
      XCTAssertTrue(index.equipmentFamilies.contains(family), family.rawValue)
    }
    // Choosing every group shows the whole selectable catalogue.
    let all = index.results(for: ExerciseLibraryQuery(equipment: Set(EquipmentFamily.allCases)))
    XCTAssertEqual(all.map(\.id), index.exercises.map(\.id))
  }

  func testReviewedStationsAndSupportsAppearInTheirFilters() {
    for label in ["Parallel bars", "Decline bench", "Gymnastic rings", "Horizontal bar"] {
      XCTAssertEqual(EquipmentFamily.families(of: label), [.bodyweight], label)
    }
    for label in ["Treadmill", "Glute-ham developer", "Calf raise machine"] {
      XCTAssertEqual(EquipmentFamily.families(of: label), [.machine], label)
    }
    for label in ["Trap bar", "Axle bar", "T-bar"] {
      XCTAssertEqual(EquipmentFamily.families(of: label), [.barbell], label)
    }
    XCTAssertEqual(EquipmentFamily.families(of: "Dumbbell or barbell"), [.barbell, .dumbbell])
  }

  func testSessionCutOnlyExcludesTheRequestedEquipmentFromTheBundledCatalog() throws {
    let catalog = try catalog()
    let ropeID = "wger-cd51aa2a-52b3-43df-8011-0c8ef4b7ed11"
    let routine = Routine(
      name: "Conditioning",
      exercises: [
        Prescription(exerciseId: "db-sled-push", sets: 1, reps: 1, distanceMeters: 30),
        Prescription(exerciseId: ropeID, sets: 1, reps: 1, durationSeconds: 60),
      ])
    for (missing, retained) in [("Sled", ropeID), ("Jump rope", "db-sled-push")] {
      let cut = SessionCut.make(
        routine: routine, catalog: catalog, restSeconds: 60, minutes: 5, pinned: [],
        excludedEquipment: [missing])
      XCTAssertNil(cut.issue)
      XCTAssertEqual(cut.result?.exercises.map(\.exerciseId), [retained])
    }
  }

  func testStarterCutWithoutABenchKeepsOnlyIndependentExercises() throws {
    let seedURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("FORMA/Resources/seed-workspace.json")
    let seed = try JSONDecoder().decode(Workspace.self, from: Data(contentsOf: seedURL))
    let source = try XCTUnwrap(seed.routines.first)
    let catalog = try catalog()
    let cut = SessionCut.make(
      routine: source, catalog: catalog, restSeconds: seed.profile.restSeconds, minutes: 45,
      pinned: [], excludedEquipment: ["Bench"])
    XCTAssertNil(cut.issue)
    XCTAssertEqual(cut.counts, [0, 0, 0, 3, 3, 3])
    XCTAssertEqual(cut.result?.exercises.map(\.exerciseId), ["pulldown", "curl", "triceps"])
    XCTAssertEqual(source.exercises.map(\.sets), [3, 3, 3, 3, 3, 3])
    let conflict = SessionCut.make(
      routine: source, catalog: catalog, restSeconds: seed.profile.restSeconds, minutes: 45,
      pinned: [1], excludedEquipment: ["Bench"])
    XCTAssertNil(conflict.result)
    XCTAssertNotNil(conflict.issue)
  }

  // MARK: Index

  func testIndexHoldsOnlySelectableExercisesInCatalogueOrder() throws {
    let catalog = try catalog()
    let index = ExerciseLibraryIndex(catalog: catalog)
    XCTAssertEqual(index.exercises.map(\.id), catalog.filter(\.selectable).map(\.id))
    XCTAssertEqual(index.catalogCount, catalog.count)
    XCTAssertEqual(
      index.muscles, ["Chest", "Back", "Shoulders", "Arms", "Core", "Legs", "Full body"])
    let retired = try XCTUnwrap(catalog.first { !$0.selectable })
    XCTAssertNil(index.exercise(id: retired.id))
    XCTAssertFalse(
      index.results(for: ExerciseLibraryQuery(text: retired.name)).contains { !$0.selectable })
  }

  func testUnknownMusclesFollowTheKnownOnesAlphabetically() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("a", "A", muscle: "Neck"), exercise("b", "B", muscle: "Legs"),
      exercise("c", "C", muscle: "Hips"), exercise("d", "D", muscle: "Chest"),
    ])
    XCTAssertEqual(index.muscles, ["Chest", "Legs", "Hips", "Neck"])
  }

  // MARK: Results

  func testEmptyQueryIsTheWholeSelectableCatalogueInOrder() throws {
    let index = ExerciseLibraryIndex(catalog: try catalog())
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery()).map(\.id), index.exercises.map(\.id))
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "  \n")).map(\.id), index.exercises.map(\.id))
  }

  func testTextResultsHoldExactlyWhatSearchMatches() throws {
    let index = ExerciseLibraryIndex(catalog: try catalog())
    for text in [
      "press", "Dumbbell chest", "DEVELOPPE", "bar-bell row", "zzzz", "💪", "a b c", "legs",
    ] {
      let ranked = index.results(for: ExerciseLibraryQuery(text: text)).map(\.id)
      XCTAssertEqual(
        Set(ranked), Set(Exercise.filter(index.exercises, matching: text).map(\.id)), text)
      XCTAssertEqual(ranked.count, Set(ranked).count, "no duplicates for \(text)")
    }
  }

  func testRankingPutsNamesThatReadLikeTheQueryFirst() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("fly", "Cable fly", aliases: ["Bench fly"]),  // alias only
      exercise("incline", "Incline press on a bench"),  // words apart
      exercise("close", "Declinebench press"),  // inside a word
      exercise("bench", "Barbell bench press"),  // starts a word
      exercise("dips", "Bench press dips"),  // starts the name
    ])
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "bench press")).map(\.id),
      ["bench", "dips", "close", "incline"])
    // Ties keep catalogue order: a name start is no better than a word start.
    // The whole name, though, comes first.
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "bench")).map(\.id),
      ["incline", "bench", "dips", "close", "fly"])
  }

  func testAWholeNameMatchLeads() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("incline", "Push-up on a bench"),
      exercise("pushup", "Push-up"),
      exercise("wide", "Push-up wide"),
    ])
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "push up")).map(\.id),
      ["pushup", "incline", "wide"])
  }

  func testRankingIgnoresCaseAccentsAndPunctuation() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("other", "Floor press", aliases: ["Développé au sol"]),
      exercise("dev", "Développé couché"),
    ])
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "DEVELOPPE")).map(\.id), ["dev", "other"])
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "developpe-couche")).map(\.id), ["dev"])
  }

  func testTheBundledBenchPressLeadsItsSearch() throws {
    let index = ExerciseLibraryIndex(catalog: try catalog())
    XCTAssertEqual(
      index.results(for: ExerciseLibraryQuery(text: "barbell bench press")).first?.id, "bench")
    XCTAssertEqual(index.results(for: ExerciseLibraryQuery(text: "bench press")).first?.id, "bench")
    XCTAssertEqual(index.results(for: ExerciseLibraryQuery(text: "Bench")).first?.id, "bench")
  }

  func testFiltersAnyWithinAKindAndAllAcrossKinds() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("a", "Bench press", muscle: "Chest", equipment: "Barbell"),
      exercise("b", "Row", muscle: "Back", equipment: "Barbell"),
      exercise("c", "Fly", muscle: "Chest", equipment: "Dumbbell"),
      exercise("d", "Squat", muscle: "Legs", equipment: "Barbell + Band"),
      exercise("e", "Plank", muscle: "Core", equipment: "Bodyweight"),
    ])
    func ids(_ query: ExerciseLibraryQuery) -> [String] { index.results(for: query).map(\.id) }
    XCTAssertEqual(ids(ExerciseLibraryQuery(muscles: ["Chest"])), ["a", "c"])
    XCTAssertEqual(ids(ExerciseLibraryQuery(muscles: ["Chest", "Back"])), ["a", "b", "c"])
    XCTAssertEqual(ids(ExerciseLibraryQuery(equipment: [.band])), ["d"])
    XCTAssertEqual(
      ids(ExerciseLibraryQuery(equipment: [.barbell, .bodyweight])), ["a", "b", "d", "e"])
    XCTAssertEqual(ids(ExerciseLibraryQuery(muscles: ["Chest"], equipment: [.barbell])), ["a"])
    XCTAssertEqual(
      ids(ExerciseLibraryQuery(text: "row", muscles: ["Chest", "Back"], equipment: [.barbell])),
      ["b"])
    XCTAssertEqual(ids(ExerciseLibraryQuery(text: "row", muscles: ["Chest"])), [])
    XCTAssertTrue(ExerciseLibraryQuery(muscles: ["Chest"]).hasFilters)
    XCTAssertFalse(ExerciseLibraryQuery(text: " ").hasText)
  }

  func testRankingAFullCatalogueQueryIsFast() throws {
    let index = ExerciseLibraryIndex(catalog: try catalog())
    let start = Date()
    for text in ["p", "pr", "pre", "pres", "press", "press d", "press du", "press dum"] {
      _ = index.results(for: ExerciseLibraryQuery(text: text, muscles: ["Chest", "Shoulders"]))
    }
    // Eight keystrokes over 1,411 exercises; a generous bound for a debug build.
    XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
  }

  // MARK: Recent

  func testRecentListsHistoryThenRoutinesOnceEachSkippingRetired() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("a", "A"), exercise("b", "B"), exercise("c", "C"), exercise("d", "D"),
      exercise("old", "Old", selectable: false),
    ])
    let history = [
      WorkoutSession(
        name: "Newest", startedAt: 2,
        exercises: [SessionEntry(exerciseId: "c"), SessionEntry(exerciseId: "old")]),
      WorkoutSession(
        name: "Older", startedAt: 1,
        exercises: [SessionEntry(exerciseId: "a"), SessionEntry(exerciseId: "c")]),
    ]
    let routines = [
      Routine(name: "Archived", archivedAt: 5, exercises: [Prescription(exerciseId: "d")]),
      Routine(
        name: "Plan",
        exercises: [Prescription(exerciseId: "missing"), Prescription(exerciseId: "b")]),
    ]
    XCTAssertEqual(
      index.recent(history: history, routines: routines).map(\.id), ["c", "a", "b"])
    XCTAssertEqual(
      index.recent(history: history, routines: routines, limit: 2).map(\.id), ["c", "a"])
    XCTAssertEqual(index.recent(history: [], routines: [], limit: 8).map(\.id), [])
    XCTAssertEqual(index.recent(history: history, routines: routines, limit: 0).map(\.id), [])
  }

  func testRecentCountsARetiredIDAsItsReplacementOnce() {
    let index = ExerciseLibraryIndex(catalog: [
      exercise("bench", "Barbell bench press"),
      Exercise(
        id: "old-bench", name: "Bench press", muscle: "Chest", equipment: "Barbell",
        description: "", selectable: false, canonicalId: "bench"),
      Exercise(
        id: "gone", name: "Gone", muscle: "Chest", equipment: "Barbell", description: "",
        selectable: false, canonicalId: "also-gone"),
      exercise("row", "Row"),
    ])
    let history = [
      WorkoutSession(
        name: "Old", startedAt: 1,
        exercises: [
          SessionEntry(exerciseId: "old-bench"), SessionEntry(exerciseId: "gone"),
          SessionEntry(exerciseId: "bench"), SessionEntry(exerciseId: "row"),
        ])
    ]
    let recent = index.recent(history: history, routines: [])
    XCTAssertEqual(recent.map(\.id), ["bench", "row"])
    XCTAssertTrue(recent.allSatisfy(\.selectable))
    XCTAssertNil(index.exercise(id: "old-bench"), "a retired ID is never offered by itself")
  }

  func testBundledRetiredIDsResolveOnlyToSelectableReplacements() throws {
    let catalog = try catalog()
    let index = ExerciseLibraryIndex(catalog: catalog)
    let retired = catalog.filter { !$0.selectable }
    let session = WorkoutSession(
      name: "All", startedAt: 1, exercises: retired.map { SessionEntry(exerciseId: $0.id) })
    let recent = index.recent(history: [session], routines: [], limit: 10_000)
    let selectable = Set(catalog.filter(\.selectable).map(\.id))
    XCTAssertFalse(recent.isEmpty)
    XCTAssertTrue(recent.allSatisfy { selectable.contains($0.id) })
    let expected = Set(retired.map(\.canonicalId).filter(selectable.contains))
    XCTAssertEqual(Set(recent.map(\.id)), expected)
  }
}
