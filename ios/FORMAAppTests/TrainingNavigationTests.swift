import FORMACore
import SwiftUI
import XCTest

@testable import FORMA

final class TrainingNavigationTests: XCTestCase {
  func testSetProgressCanReverseMidFillWithoutMovingOtherExercises() {
    let prior = SetMapFill(groups: [3, 3, 1], completed: [2, 1, 0])
    let next = SetMapFill(groups: [3, 3, 1], completed: [2, 0, 1])
    var change = next - prior
    XCTAssertEqual(change.magnitudeSquared, 2)
    change.scale(by: 0.25)
    let mid = prior + change
    XCTAssertEqual(mid.fraction(group: 0, set: 1), 1)
    XCTAssertEqual(mid.fraction(group: 0, set: 2), 0)
    XCTAssertEqual(mid.fraction(group: 1, set: 0), 0.75)
    XCTAssertEqual(mid.fraction(group: 2, set: 0), 0.25)
    XCTAssertEqual(mid - change, prior)
    XCTAssertEqual(next - next, .zero)
    XCTAssertEqual(.zero + prior, prior)
  }

  func testMissingCountsAndInvalidIndicesCannotCreateSets() {
    let fill = SetMapFill(groups: [3, 0, 1, 2], completed: [.max, 3, -1])
    XCTAssertEqual(fill.fraction(group: 0, set: 2), 1)
    XCTAssertEqual(fill.fraction(group: 0, set: 3), 0)
    for group in [-1, 1, 2, 3, 4] {
      XCTAssertEqual(fill.fraction(group: group, set: 0), 0)
    }
    XCTAssertEqual(fill.fraction(group: 0, set: -1), 0)
  }

  @MainActor
  func testOnlyFullMotionWithoutAssistiveFocusCanHideTheFourTabs() {
    func compact(
      collapsed: Bool = true, motion: FormaMotionLevel = .full, size: DynamicTypeSize = .large,
      voiceOver: Bool = false, scanning: Bool = false
    ) -> Bool {
      TrainingBarLayout.isCompact(
        collapsed: collapsed, motion: motion, textSize: size,
        voiceOver: voiceOver, switchControl: scanning)
    }
    XCTAssertTrue(compact())
    XCTAssertFalse(compact(collapsed: false))
    XCTAssertFalse(compact(motion: .off))
    XCTAssertFalse(compact(motion: .minimal))
    XCTAssertFalse(compact(size: .accessibility1))
    XCTAssertFalse(compact(size: .accessibility5))
    XCTAssertFalse(compact(voiceOver: true))
    XCTAssertFalse(compact(scanning: true))
  }

  @MainActor
  func testAnInvalidMeasurementCannotLoseTheLastSafeClearance() {
    let navigation = TrainingNavigation()
    navigation.measureBar(height: 76.25)
    for badHeight in [CGFloat.nan, .infinity, -.infinity, -3, 0] {
      navigation.measureBar(height: badHeight)
      XCTAssertEqual(navigation.bottomClearance, 77)
    }
    navigation.keyboardVisible = true
    navigation.measureBar(height: 136)
    XCTAssertEqual(navigation.bottomClearance, 0)
    navigation.keyboardVisible = false
    XCTAssertEqual(navigation.bottomClearance, 136)
  }

  @MainActor
  func testEveryTabGlyphRendersDistinctInkAtRestAndDuringSelection() throws {
    func artwork(_ tab: TrainingTab, phase: Double, selected: Bool = true) throws -> Data {
      let renderer = ImageRenderer(
        content: TrainingTabDrawing(tab: tab, selected: selected, phase: phase)
          .frame(width: 24, height: 24).foregroundStyle(.black).background(.white))
      renderer.scale = 3
      let image = try XCTUnwrap(renderer.uiImage)
      XCTAssertEqual(image.size, CGSize(width: 24, height: 24))
      return try XCTUnwrap(image.pngData())
    }
    var settled = Set<Data>()
    for tab in TrainingTab.allCases {
      let finished = try artwork(tab, phase: 1)
      XCTAssertTrue(settled.insert(finished).inserted, "\(tab) must have its own silhouette")
      XCTAssertNotEqual(finished, try artwork(tab, phase: 0.25))
      XCTAssertNotEqual(finished, try artwork(tab, phase: 1, selected: false))
      XCTAssertEqual(finished, try artwork(tab, phase: 1.25))
    }
  }

  func testAccessibilityMotionSignalsAndExplicitOffRetainTheirPriority() {
    XCTAssertEqual(
      FormaMotionLevel(preference: .system, reduceMotion: false, prefersCrossFade: true), .minimal)
    XCTAssertEqual(
      FormaMotionLevel(preference: .system, reduceMotion: true, prefersCrossFade: false), .minimal)
    XCTAssertEqual(
      FormaMotionLevel(preference: .system, reduceMotion: false, prefersCrossFade: false), .full)
    XCTAssertEqual(
      FormaMotionLevel(preference: .off, reduceMotion: true, prefersCrossFade: true), .off)
    XCTAssertEqual(
      FormaMotionLevel(preference: .minimal, reduceMotion: false, prefersCrossFade: false), .minimal
    )
  }

  func testScrollNeedsSustainedMovementAndReversesBeforeReachingTheTop() {
    var state = TabBarScrollState()
    state.observe(offset: 100, limit: 1_000)
    state.observe(offset: 110, limit: 1_000)
    XCTAssertFalse(state.collapsed)
    state.observe(offset: 135, limit: 1_000)
    XCTAssertTrue(state.collapsed)
    state.observe(offset: 130, limit: 1_000)
    XCTAssertTrue(state.collapsed)
    state.observe(offset: 118, limit: 1_000)
    XCTAssertFalse(state.collapsed)
  }

  func testOverscrollAtTheBottomDoesNotLookLikeAnUpwardScroll() {
    var state = TabBarScrollState()
    state.observe(offset: 950, limit: 1_000)
    state.observe(offset: 1_000, limit: 1_000)
    XCTAssertTrue(state.collapsed)
    state.observe(offset: 1_090, limit: 1_000)
    state.observe(offset: 1_000, limit: 1_000)
    XCTAssertTrue(state.collapsed)
    state.observe(offset: 980, limit: 1_000)
    XCTAssertFalse(state.collapsed)
  }

  func testShortContentAndReturningToTheTopKeepNavigationExpanded() {
    var state = TabBarScrollState()
    state.observe(offset: 50, limit: 1_000)
    state.observe(offset: 100, limit: 1_000)
    state.observe(offset: -50, limit: 1_000)
    XCTAssertFalse(state.collapsed)
    state.observe(offset: 5, limit: 20)
    state.observe(offset: 15, limit: 20)
    XCTAssertFalse(state.collapsed)
  }

  @MainActor
  func testSelectingAnotherTabExpandsNavigationAndDropsTheOldScrollDirection() {
    let navigation = TrainingNavigation()
    navigation.observe(offset: 100, limit: 1_000)
    navigation.observe(offset: 150, limit: 1_000)
    XCTAssertTrue(navigation.collapsed)
    navigation.select(.you)
    XCTAssertEqual(navigation.selection, .you)
    XCTAssertFalse(navigation.collapsed)
    navigation.observe(offset: 200, limit: 1_000)
    XCTAssertFalse(navigation.collapsed)
  }

  @MainActor
  func testReselectingATabWithScreensPushedPopsToTheRootAndDoesNotScroll() {
    let navigation = TrainingNavigation()
    navigation.paths[.plan] = [.routine("push"), .guide("bench-press")]
    navigation.paths[.today] = [.session("s1")]
    navigation.observe(offset: 100, limit: 1_000)
    navigation.observe(offset: 150, limit: 1_000)
    XCTAssertTrue(navigation.collapsed)
    XCTAssertEqual(navigation.reselect(.plan), .poppedToRoot)
    XCTAssertEqual(navigation.paths[.plan], [])
    XCTAssertEqual(navigation.paths[.today], [.session("s1")], "Other tabs keep their screens")
    XCTAssertEqual(navigation.scrollToTopEvents[.plan, default: 0], 0)
    XCTAssertFalse(navigation.collapsed, "Re-tapping a tab brings the full bar back")
  }

  @MainActor
  func testReselectingATabAtItsRootScrollsToTheTop() {
    let navigation = TrainingNavigation()
    navigation.paths[.today] = []
    XCTAssertEqual(navigation.reselect(.today), .scrolledToTop)
    XCTAssertEqual(navigation.reselect(.today), .scrolledToTop)
    XCTAssertEqual(navigation.scrollToTopEvents[.today], 2)
    XCTAssertNil(navigation.scrollToTopEvents[.you], "Other tabs are untouched")
  }

  /// Re-tapping a tab whose root already rests at the top moves nothing, so
  /// the caller plays no haptic for it.
  @MainActor
  func testReselectingATabAlreadyAtItsTopDoesNothing() {
    let navigation = TrainingNavigation()
    navigation.observeRoot(.plan, offset: 0)
    XCTAssertEqual(navigation.reselect(.plan), .alreadyAtTop)
    XCTAssertNil(navigation.scrollToTopEvents[.plan])
    navigation.observeRoot(.plan, offset: 240)
    XCTAssertEqual(navigation.reselect(.plan), .scrolledToTop)
    XCTAssertEqual(navigation.scrollToTopEvents[.plan], 1)
    navigation.observeRoot(.plan, offset: .nan)
    XCTAssertEqual(navigation.reselect(.plan), .scrolledToTop, "A bad reading keeps the last one")
    navigation.observeRoot(.today, offset: 0)
    navigation.paths[.today] = [.session("s1")]
    XCTAssertEqual(navigation.reselect(.today), .poppedToRoot, "A pushed screen pops first")
  }

  /// The bar steps aside for the keyboard and every tab screen stops keeping
  /// room for it, so the keyboard does not cost the bar's height as well.
  @MainActor
  func testTheKeyboardReleasesTheBarsClearance() {
    let navigation = TrainingNavigation()
    navigation.barInset = 130
    XCTAssertEqual(navigation.bottomClearance, 130)
    navigation.keyboardVisible = true
    XCTAssertEqual(navigation.bottomClearance, 0)
    navigation.keyboardVisible = false
    XCTAssertEqual(navigation.bottomClearance, 130)
  }

  @MainActor
  func testTheSecondReselectionAfterAPopScrollsToTheTop() {
    let navigation = TrainingNavigation()
    XCTAssertEqual(navigation.reselect(.progress), .scrolledToTop, "No path yet means the root")
    navigation.paths[.progress] = [.session("s1")]
    XCTAssertEqual(navigation.reselect(.progress), .poppedToRoot)
    XCTAssertEqual(navigation.reselect(.progress), .scrolledToTop)
    XCTAssertEqual(navigation.scrollToTopEvents[.progress], 2)
  }

  @MainActor
  func testPoppingEverythingEmptiesEveryTabsPath() {
    let navigation = TrainingNavigation()
    navigation.paths[.today] = [.routine("push")]
    navigation.paths[.you] = [.privacy]
    navigation.popAllToRoot()
    XCTAssertTrue(navigation.paths.values.allSatisfy(\.isEmpty))
  }

  func testCountPhraseAgreesWithTheCount() {
    XCTAssertEqual(countPhrase(0, "routine"), "0 routines")
    XCTAssertEqual(countPhrase(1, "routine"), "1 routine")
    XCTAssertEqual(countPhrase(2, "exercise"), "2 exercises")
    XCTAssertEqual(countPhrase(1, "completed set"), "1 completed set")
  }
}

final class NextRoutineTests: XCTestCase {
  private let push = Routine(id: "push", name: "Push")
  private let pull = Routine(id: "pull", name: "Pull")
  private let legs = Routine(id: "legs", name: "Legs")
  private var rotation: [Routine] { [push, pull, legs] }

  func testWithoutRoutinesThereIsNothingToStart() {
    XCTAssertNil(NextRoutine.select(from: [], preferredID: nil, lastRoutineID: nil))
    XCTAssertNil(NextRoutine.select(from: [], preferredID: "push", lastRoutineID: "pull"))
  }

  func testWithoutHistoryTheFirstRoutineIsNext() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: nil, lastRoutineID: nil)?.id, "push")
  }

  func testTheRoutineAfterTheLastTrainedOneIsNext() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: nil, lastRoutineID: "push")?.id, "pull")
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: nil, lastRoutineID: "pull")?.id, "legs")
  }

  func testTheRotationWrapsAfterTheLastRoutine() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: nil, lastRoutineID: "legs")?.id, "push")
  }

  func testAnUnknownOrArchivedLastRoutineStartsTheRotationAgain() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: nil, lastRoutineID: "gone")?.id, "push")
    XCTAssertEqual(
      NextRoutine.select(from: [pull, legs], preferredID: nil, lastRoutineID: "push")?.id, "pull")
  }

  func testAChosenRoutineBeatsTheRotation() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: "legs", lastRoutineID: "push")?.id, "legs")
  }

  func testAChosenRoutineThatIsGoneFallsBackToTheRotation() {
    XCTAssertEqual(
      NextRoutine.select(from: rotation, preferredID: "gone", lastRoutineID: "push")?.id, "pull")
  }

  func testASingleRoutineIsAlwaysNext() {
    XCTAssertEqual(
      NextRoutine.select(from: [push], preferredID: nil, lastRoutineID: "push")?.id, "push")
  }
}
