import FORMASurfaces
import SwiftUI
import UIKit
import XCTest

@testable import FORMA

/// Renders the real Lock Screen view. It proves the 160 pt height budget and that no state is
/// blank; how the system places, tints and redacts the activity is a device gate.
@MainActor
final class WorkoutActivityRenderingTests: XCTestCase {
  private func state(
    exercise: String = "Incline dumbbell press", rest: Rest = .none, allDone: Bool = false
  ) -> WorkoutActivityState {
    // XCTest can create the test case well before it runs. Start this fixture's clock here.
    let now = Date.now
    return WorkoutActivityState(
      .init(
        sessionID: "s1", title: "Upper body strength", exercise: exercise, exerciseIndex: 1,
        exerciseCount: 5, nextSetIndex: allDone ? nil : 2, exerciseSetCount: 4,
        doneSets: allDone ? 18 : 7, totalSets: 18, startedAt: now.addingTimeInterval(-1_800),
        restEnd: rest == .running ? now.addingTimeInterval(75) : nil,
        restPausedSeconds: rest == .paused ? 45 : nil, restSeconds: 90),
      now: now, actionRevision: 12)
  }

  enum Rest { case none, running, paused }

  private func render(
    _ value: WorkoutActivityState, scheme: ColorScheme, type: DynamicTypeSize = .large,
    stale: Bool = false
  ) throws -> UIImage {
    let view = WorkoutLockScreenView(
      sessionID: "s1", ownerEpoch: "render-fixture", state: value, isStale: stale
    )
    .environment(\.colorScheme, scheme)
    .environment(\.dynamicTypeSize, type)
    .frame(width: 360)
    .background(scheme == .dark ? Color.black : Color.white)
    let renderer = ImageRenderer(content: view)
    renderer.scale = 3
    return try XCTUnwrap(renderer.uiImage)
  }

  /// Sample the 30 pt timer icon in the default 360 pt fixture. Its trailing neighbors are
  /// the 12 pt gap, 96 pt timer and 14 pt inset. Exclude the header and set marks.
  private func checkRestIndicator(_ image: UIImage, scheme: ColorScheme) throws {
    let region = CGRect(x: image.size.width - 14 - 96 - 12 - 30, y: 38, width: 30, height: 38)
    let pixels = region.applying(CGAffineTransform(scaleX: image.scale, y: image.scale))
    let indicator = try XCTUnwrap(image.cgImage?.cropping(to: pixels))
    let width = Int(region.width)
    let height = Int(region.height)
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    try bytes.withUnsafeMutableBytes { buffer in
      let context = try XCTUnwrap(
        CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(indicator, in: CGRect(origin: .zero, size: region.size))
    }
    var ink = 0
    var background = 0
    var warning = 0
    for offset in stride(from: 0, to: bytes.count, by: 4) {
      guard bytes[offset + 3] >= 240 else { continue }
      let red = Int(bytes[offset])
      let green = Int(bytes[offset + 1])
      // Both ink and lime have more green than red. The placeholder has a red slash.
      if red > green + 80 { warning += 1 }
      if scheme == .dark ? green > 70 : green < 185 { ink += 1 }
      // A uniformly black failed rendering otherwise looks like ink in light mode.
      if scheme == .dark ? green < 30 : green > 225 { background += 1 }
    }
    XCTAssertLessThan(warning, 5, "\(scheme) rest indicator is a renderer placeholder")
    XCTAssertGreaterThan(min(ink, background), 8, "\(scheme) rest indicator lacks visible contrast")
  }

  func testLockScreenCardFitsTheHeightBudgetAtTheDefaultSizeInEveryState() throws {
    let states: [(String, WorkoutActivityState, Bool)] = [
      ("working", state(), false),
      ("resting", state(rest: .running), false),
      ("rest over", state(rest: .running), true),
      ("paused", state(rest: .paused), false),
      ("all done", state(allDone: true), false),
      ("idle stale", state(), true),
      ("paused idle", state(rest: .paused), true),
      (
        "long name",
        state(exercise: String(repeating: "Romanian deadlift ", count: 8)), false
      ),
    ]
    for scheme in [ColorScheme.light, .dark] {
      for (name, value, stale) in states {
        let image = try render(value, scheme: scheme, stale: stale)
        XCTAssertLessThanOrEqual(
          image.size.height, 160, "\(name) is taller than the Lock Screen allows (\(scheme))")
        XCTAssertGreaterThan(image.size.height, 60, "\(name) rendered empty (\(scheme))")
        let attachment = XCTAttachment(
          data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
        attachment.name = "workout-activity-\(scheme == .dark ? "dark" : "light")-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        if value.countdown(isStale: stale) != nil {
          try checkRestIndicator(image, scheme: scheme)
        }
      }
    }
  }

  func testOnlyAnIdleWorkoutNeedsRefreshWhenStale() {
    for rest in [Rest.none, .paused, .running] {
      let value = state(rest: rest)
      XCTAssertFalse(value.needsRefresh(isStale: false))
      XCTAssertFalse(value.restIsOver(isStale: false))
      XCTAssertEqual(value.needsRefresh(isStale: true), rest != .running)
      XCTAssertEqual(value.restIsOver(isStale: true), rest == .running)
      XCTAssertNil(value.countdown(isStale: true))
    }
  }

  func testLargerTextStillRenders() throws {
    for type in [DynamicTypeSize.xxxLarge, .accessibility1, .accessibility5] {
      let image = try render(state(rest: .running), scheme: .dark, type: type)
      XCTAssertGreaterThan(image.size.height, 60, "\(type)")
      XCTAssertLessThanOrEqual(image.size.height, 160, "\(type)")
    }
  }
}
