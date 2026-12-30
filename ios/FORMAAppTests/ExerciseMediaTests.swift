import AVFoundation
import FORMACore
import UIKit
import XCTest

@testable import FORMA

/// The native selection of website media is complete, readable and credited.
@MainActor
final class ExerciseMediaTests: XCTestCase {
  func testPlaybackFailureIsDeliveredOnceUnlessTheGuideWasClosed() async throws {
    let missing = FileManager.default.temporaryDirectory
      .appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
    for closed in [false, true] {
      let queue = AVQueuePlayer()
      queue.isMuted = true
      let loop = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: missing))
      var callbacks = 0
      let monitor = ExercisePlaybackMonitor(queue: queue, looper: loop) {
        callbacks += 1
      }
      defer {
        monitor.invalidate()
        queue.pause()
        loop.disableLooping()
        queue.removeAllItems()
      }
      if closed { monitor.invalidate() }
      queue.play()
      for _ in 0..<250 {
        if (loop.status == .failed || queue.status == .failed) && (closed || callbacks > 0) {
          break
        }
        try await Task.sleep(for: .milliseconds(20))
      }
      // A failure callback may be queued on the main actor during teardown.
      await Task.yield()
      XCTAssertTrue(loop.status == .failed || queue.status == .failed)
      XCTAssertEqual(callbacks, closed ? 0 : 1)
    }
  }

  func testNativeIndexCoversExactlyTheBundledDemos() throws {
    let library = ExerciseMediaLibrary.shared
    XCTAssertEqual(library.images.count, 1_411)
    XCTAssertEqual(library.demos.count, 13)
    XCTAssertEqual(Set(library.sources.keys), ["cdc", "us-army"])
    XCTAssertEqual(Set(library.demos.values.map(\.clip)), Set(library.clips.keys))
    XCTAssertEqual(library.clips.values.filter { $0.source == "cdc" }.count, 9)
    XCTAssertEqual(library.clips.values.filter { $0.source == "us-army" }.count, 4)
    let root = try XCTUnwrap(Bundle.main.resourceURL)
    let directory = root.appendingPathComponent("Media/demos", isDirectory: true)
    let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    let expected = library.clips.keys.flatMap { ["\($0).mp4", "\($0).jpg"] }
    XCTAssertEqual(Set(files), Set(expected))
    for name in library.sheets.keys {
      XCTAssertNotNil(ExerciseMediaLibrary.url(name, "heic", in: "sheets"), name)
    }
    for (id, demo) in library.demos {
      XCTAssertNotNil(library.clips[demo.clip], id)
      XCTAssertNotNil(ExerciseMediaLibrary.url(demo.clip, "mp4", in: "demos"), id)
      XCTAssertNotNil(ExerciseMediaLibrary.url(demo.clip, "jpg", in: "demos"), id)
      let clip = try XCTUnwrap(library.clips[demo.clip])
      XCTAssertNotNil(library.sources[clip.source], "\(id) needs a credited source")
    }
  }

  func testGuidesWithoutNativeDemoClipsKeepTheirTextAndArtwork() async throws {
    let library = ExerciseMediaLibrary.shared
    let catalog = try AppModel.resource("catalog", as: [Exercise].self)
    let ids = [
      "bench", "db-barbell-deadlift", "db-barbell-incline-bench-press-medium-grip",
      "db-bent-over-barbell-row", "db-calf-press-on-the-leg-press-machine", "db-pullups",
      "db-standing-military-press", "legpress", "squat",
    ]
    for id in ids {
      let exercise = try XCTUnwrap(catalog.first { $0.id == id }, id)
      XCTAssertTrue(exercise.selectable, id)
      XCTAssertFalse(exercise.guide.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, id)
      XCTAssertNil(library.demos[id], id)
      XCTAssertNotNil(library.animations[id], id)
      let illustration = try XCTUnwrap(library.images[id], id)
      let image = await ExerciseIllustrationLoader.load(id, illustration)
      XCTAssertNotNil(image?.cgImage, id)
    }
  }

  func testAnIllustrationIsCutFromItsSheetAtTheCataloguedSize() async throws {
    let illustration = try XCTUnwrap(ExerciseMediaLibrary.shared.images["bench"])
    let image = await ExerciseIllustrationLoader.load("bench", illustration)
    let cell = try XCTUnwrap(image?.cgImage)
    XCTAssertEqual(Double(cell.width), illustration.width, accuracy: 2)
    XCTAssertEqual(Double(cell.height), illustration.height, accuracy: 2)
  }

  func testEveryAnimationHasItsVideoAndStillAndThePhotosAreBundled() throws {
    let library = ExerciseMediaLibrary.shared
    XCTAssertEqual(library.animations.count, 39)
    for id in library.animations.keys {
      XCTAssertNotNil(ExerciseMediaLibrary.url(id, "mp4", in: "animations"), id)
      XCTAssertNotNil(ExerciseMediaLibrary.url(id, "heic", in: "animations"), id)
    }
    let photos = try XCTUnwrap(library.photos)
    XCTAssertEqual(photos.routines.count, 3)
    for photo in [photos.hero] + photos.routines {
      XCTAssertNotNil(ExerciseMediaLibrary.url(photo.file, "heic", in: "photos"), photo.file)
    }
    // Routine image indexes wrap like the web's three photo classes.
    XCTAssertEqual(library.routinePhoto(4)?.file, "routine-1")
    XCTAssertEqual(library.routinePhoto(-1)?.file, "routine-2")
  }

  func testStudyStepsMatchTheBundleAndEveryCueHasADecodablePose() async throws {
    let library = ExerciseMediaLibrary.shared
    let root = try XCTUnwrap(Bundle.main.resourceURL)
    let directory = root.appendingPathComponent("Media/steps", isDirectory: true)
    let files = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    var expected: Set<String> = []
    for (id, animation) in library.animations {
      XCTAssertTrue((2...12).contains(animation.steps.count), id)
      for (index, cue) in animation.steps.enumerated() {
        let key = "\(id)-\(index)"
        expected.insert(key + ".heic")
        XCTAssertFalse(cue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, key)
        let image = await BundledImageCache.load("steps", key)
        XCTAssertEqual(image?.cgImage?.width, 960, key)
        XCTAssertEqual(image?.cgImage?.height, 576, key)
      }
    }
    XCTAssertEqual(expected.count, 178)
    XCTAssertEqual(Set(files), expected)
  }

  /// Plan asks for all three routine photos at once; each must come back as a
  /// decoded bitmap of its full size, never left to decode when drawn.
  func testPhotosRequestedTogetherAllDecode() async throws {
    let photos = try XCTUnwrap(ExerciseMediaLibrary.shared.photos)
    let names = ([photos.hero] + photos.routines).map(\.file)
    let images = await withTaskGroup(of: (String, UIImage?).self) { group in
      for name in names {
        group.addTask { await (name, BundledImageCache.load("photos", name)) }
      }
      var images: [String: UIImage] = [:]
      for await (name, image) in group { images[name] = image }
      return images
    }
    for name in names {
      let image = try XCTUnwrap(images[name]?.cgImage, name)
      XCTAssertGreaterThanOrEqual(image.width, 512, name)
      XCTAssertNotNil(image.dataProvider?.data, "\(name) should already be a bitmap")
    }
  }

  func testTheDisplayFontIsRegistered() {
    XCTAssertNotNil(UIFont(name: FormaDisplayFont.name, size: 17))
  }
}
