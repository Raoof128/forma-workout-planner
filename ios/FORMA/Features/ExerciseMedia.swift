import AVKit
import FORMACore
import ImageIO
import SwiftUI
import UIKit

/// Offline media selected by scripts/build-ios-media.py includes FORMA's
/// illustration sheets and credited CDC and U.S. Army demonstration clips.
/// `Media/media.json` is the index.
struct ExerciseMediaLibrary: Decodable, Sendable {
  struct Illustration: Decodable, Sendable {
    let sheet: String
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let title: String
    let equipment: Bool
    let caption: String
  }

  struct Sheet: Decodable, Sendable {
    let width: Double
    let height: Double
  }

  struct Clip: Decodable, Sendable {
    let width: Double
    let height: Double
    let source: String
    let title: String
    let author: String
    let url: String
  }

  struct Demo: Decodable, Sendable {
    let clip: String
    let caption: String
  }

  struct Source: Decodable, Sendable {
    let name: String
    let license: String
    let licenseUrl: String
    let notice: String
  }

  /// A recorded demonstration. Each cue has a matching zero-based drawing in Media/steps.
  struct Animation: Decodable, Sendable {
    let seconds: Double
    let description: String
    let width: Double
    let height: Double
    let steps: [String]
  }

  struct Photo: Decodable, Sendable {
    let file: String
    var focusY: Double? = nil
  }

  struct Photos: Decodable, Sendable {
    let hero: Photo
    let routines: [Photo]
  }

  let sheets: [String: Sheet]
  let images: [String: Illustration]
  let clips: [String: Clip]
  let demos: [String: Demo]
  let sources: [String: Source]
  let animations: [String: Animation]
  let photos: Photos?

  static let empty = ExerciseMediaLibrary(
    sheets: [:], images: [:], clips: [:], demos: [:], sources: [:], animations: [:], photos: nil)

  /// The routine photo for a routine's `image` index, wrapping like the web.
  func routinePhoto(_ index: Int) -> Photo? {
    guard let routines = photos?.routines, !routines.isEmpty else { return nil }
    return routines[((index % routines.count) + routines.count) % routines.count]
  }

  /// Read once, on first use. A missing or unreadable index means no media,
  /// never a crash: the guide still has its text.
  static let shared: ExerciseMediaLibrary = {
    guard
      let url = Bundle.main.url(forResource: "media", withExtension: "json", subdirectory: "Media"),
      let data = try? Data(contentsOf: url),
      let library = try? JSONDecoder().decode(ExerciseMediaLibrary.self, from: data)
    else { return .empty }
    return library
  }()

  static func url(_ name: String, _ ext: String, in folder: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Media/\(folder)")
  }
}

/// Decodes the bundled HEIC pictures one at a time, completely, off the main
/// thread. A `UIImage(contentsOfFile:)` stays undecoded until it is drawn, and
/// `preparingForDisplay()` may return nil, which left the decode to the main
/// thread at draw time: on the CI simulator three routine photos decoding at
/// once that way never finished and the app stopped answering. Every picture
/// leaves here as a plain bitmap, so drawing it never decodes anything.
actor MediaDecoder {
  static let shared = MediaDecoder()

  /// The picture at `url`, cut to `crop(size)` when given, as a decoded bitmap.
  func decode(_ url: URL, crop: (@Sendable (CGSize) -> CGRect)? = nil) -> UIImage? {
    // A dismissed guide may still be queued behind another sheet decode.
    guard !Task.isCancelled, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let full = CGImageSourceCreateImageAtIndex(
        source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary),
      !Task.isCancelled
    else { return nil }
    var picture = full
    if let crop {
      let rect = crop(CGSize(width: full.width, height: full.height))
      guard let cell = full.cropping(to: rect) else { return nil }
      picture = cell
    }
    // Redrawn into its own buffer: decoded for certain, and a cropped cell no
    // longer keeps its whole sheet in memory.
    guard
      let context = CGContext(
        data: nil, width: picture.width, height: picture.height, bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
          | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
    return context.makeImage().map { UIImage(cgImage: $0) }
  }
}

/// Crops one illustration out of its sheet and keeps the result, so revisiting
/// a guide shows it at once. The cache is main-actor state; the decode and
/// crop run in `MediaDecoder`.
@MainActor
enum ExerciseIllustrationLoader {
  private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 40
    cache.totalCostLimit = 24 * 1_024 * 1_024
    return cache
  }()

  static func cached(_ id: String) -> UIImage? { cache.object(forKey: id as NSString) }

  static func load(_ id: String, _ illustration: ExerciseMediaLibrary.Illustration) async
    -> UIImage?
  {
    if let image = cached(id) { return image }
    let sheet = ExerciseMediaLibrary.shared.sheets[illustration.sheet]
    guard let url = ExerciseMediaLibrary.url(illustration.sheet, "heic", in: "sheets") else {
      return nil
    }
    let image = await MediaDecoder.shared.decode(url) { size in
      // The crop is in the catalogue's pixel space; scale it to the bundled sheet.
      let scaleX = size.width / (sheet?.width ?? size.width)
      let scaleY = size.height / (sheet?.height ?? size.height)
      return CGRect(
        x: illustration.x * scaleX, y: illustration.y * scaleY,
        width: illustration.width * scaleX, height: illustration.height * scaleY
      ).integral
    }
    if let image, let bitmap = image.cgImage {
      cache.setObject(image, forKey: id as NSString, cost: bitmap.bytesPerRow * bitmap.height)
    }
    return image
  }
}

/// The guide uses FORMA's illustration and plays a muted demonstration
/// on request when that video is included in the native catalogue.
struct ExerciseMediaSection: View {
  let exercise: Exercise
  private var library: ExerciseMediaLibrary { .shared }

  var body: some View {
    if let animation = library.animations[exercise.id] {
      Section {
        ExerciseAnimationPlayer(id: exercise.id, name: exercise.name, animation: animation)
          .id("animation-\(exercise.id)")
      } header: {
        mediaHeading("See the movement")
      }
    }
    if let illustration = library.images[exercise.id] {
      Section {
        ExerciseIllustration(
          id: exercise.id, name: exercise.name, illustration: illustration
        )
        .id("illustration-\(exercise.id)")
      }
    }
    if let demo = library.demos[exercise.id], let clip = library.clips[demo.clip] {
      Section {
        ExerciseDemoClip(
          clipID: demo.clip, clip: clip, caption: demo.caption,
          source: library.sources[clip.source]
        )
        .id("demo-\(demo.clip)")
      } header: {
        mediaHeading("Watch it")
      }
    }
  }

  private func mediaHeading(_ title: String) -> some View {
    Text(title).font(FormaDisplayFont.font(size: 26, relativeTo: .title2))
      .foregroundStyle(FormaTheme.primary)
      .textCase(nil)
      .accessibilityAddTraits(.isHeader)
  }
}

struct ExerciseIllustration: View {
  @Environment(\.formaMotion) private var motion
  let id: String
  let name: String
  let illustration: ExerciseMediaLibrary.Illustration
  @State private var image: UIImage?
  @State private var failed = false

  var body: some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      ZStack {
        // The sheets are drawn on white, so the frame is white in both
        // appearances and the drawing never sits on a dark box edge.
        RoundedRectangle(cornerRadius: FormaRadius.card).fill(Color.white)
        if let image {
          Image(uiImage: image).resizable().scaledToFit()
            .transition(motion.transition(.opacity))
        } else if failed {
          Label("Image unavailable", systemImage: "photo")
            .font(.footnote).foregroundStyle(Color.black.opacity(0.55))
        } else {
          ProgressView().tint(Color.black.opacity(0.5))
        }
      }
      .aspectRatio(illustration.width / max(1, illustration.height), contentMode: .fit)
      .clipShape(RoundedRectangle(cornerRadius: FormaRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: FormaRadius.card, style: .continuous)
          .strokeBorder(FormaTheme.line)
      }
      // Smart Invert leaves pictures and video as they are; the frame with them.
      .accessibilityIgnoresInvertColors()
      .accessibilityElement(children: .ignore)
      .accessibilityAddTraits(image == nil ? [] : .isImage)
      .accessibilityLabel(imageLabel)
      if !illustration.caption.isEmpty {
        Text(illustration.caption).font(.footnote).foregroundStyle(FormaTheme.secondary)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, FormaSpacing.sm)
          .padding(.bottom, FormaSpacing.xs)
      }
    }
    .listRowInsets(EdgeInsets())
    .listRowBackground(Color.clear)
    .task(id: id) {
      if let cached = ExerciseIllustrationLoader.cached(id) {
        image = cached
        return
      }
      let loaded = await ExerciseIllustrationLoader.load(id, illustration)
      guard !Task.isCancelled else { return }
      withFormaAnimation(motion, FormaMotion.reveal) {
        image = loaded
        failed = loaded == nil
      }
    }
  }

  private var imageLabel: Text {
    if image != nil { return Text(Self.label(name: name, illustration: illustration)) }
    if failed { return Text("Image unavailable") }
    return Text("Loading illustration")
  }

  /// The spoken description. Most illustrations are titled with the
  /// exercise's own name, which would otherwise be read twice.
  static func label(name: String, illustration: ExerciseMediaLibrary.Illustration) -> String {
    let kind = illustration.equipment ? "Equipment" : "Exercise"
    let base = "\(kind) illustration for \(name)"
    let title = illustration.title.trimmingCharacters(in: .whitespaces)
    if title.isEmpty || title.caseInsensitiveCompare(name) == .orderedSame { return base }
    return "\(base): \(title)"
  }
}

/// A valid URL by itself cannot tell us whether AVFoundation can decode the
/// clip. The queue and its looper can fail independently. Observe both and
/// report once, on the main actor, while this particular player is mounted.
@MainActor
final class ExercisePlaybackMonitor {
  private var observations: [NSKeyValueObservation] = []
  private var failure: (@MainActor () -> Void)?

  init(queue: AVQueuePlayer, looper: AVPlayerLooper, onFailure: @escaping @MainActor () -> Void) {
    failure = onFailure
    // Read status from the observed object. KVO can deliver a nil change
    // value for AVFoundation's Objective-C enums, including a real failure.
    observations = [
      queue.observe(\.status, options: [.initial]) { @Sendable [weak self] observed, _ in
        if observed.status == .failed {
          Task { @MainActor [weak self] in self?.reportFailure() }
        }
      },
      looper.observe(\.status, options: [.initial]) { @Sendable [weak self] observed, _ in
        if observed.status == .failed {
          Task { @MainActor [weak self] in self?.reportFailure() }
        }
      },
    ]
  }

  func invalidate() {
    for observation in observations { observation.invalidate() }
    observations.removeAll()
    failure = nil
  }

  private func reportFailure() {
    let notify = failure
    invalidate()
    notify?()
  }
}

/// A demo clip: the poster until the person presses play, then a muted,
/// looping player with the system controls. Nothing plays by itself.
private struct ExerciseDemoClip: View {
  @Environment(\.formaMotion) private var motion
  let clipID: String
  let clip: ExerciseMediaLibrary.Clip
  let caption: String
  let source: ExerciseMediaLibrary.Source?
  @State private var player: AVQueuePlayer?
  @State private var looper: AVPlayerLooper?
  @State private var posterImage: UIImage?
  @State private var monitor: ExercisePlaybackMonitor?
  @State private var unavailable = false

  var body: some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      ZStack {
        // Keep the player at its final aspect ratio during poster decoding.
        Color.black
        if let player {
          VideoPlayer(player: player)
        } else {
          poster
          if !unavailable, let url = ExerciseMediaLibrary.url(clipID, "mp4", in: "demos") {
            Button {
              play(url)
            } label: {
              Image(systemName: "play.fill").font(.title2.weight(.bold))
                .foregroundStyle(FormaTheme.ink)
                .frame(width: 64, height: 64)
                .background(FormaTheme.lime, in: Circle())
                .overlay { Circle().strokeBorder(FormaTheme.ink, lineWidth: 2) }
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityLabel("Play demo: \(caption.isEmpty ? clip.title : caption)")
            .accessibilityHint("Plays without sound and repeats.")
          } else {
            Text("Video unavailable").font(.footnote.weight(.medium))
              .foregroundStyle(.white).padding(FormaSpacing.xs)
              .background(FormaTheme.heroInk, in: RoundedRectangle(cornerRadius: FormaRadius.field))
          }
        }
      }
      .aspectRatio(clip.width / max(1, clip.height), contentMode: .fit)
      .background(Color.black)
      .clipShape(RoundedRectangle(cornerRadius: FormaRadius.card))
      .accessibilityIgnoresInvertColors()
      if !caption.isEmpty {
        Text(caption).font(.footnote).foregroundStyle(FormaTheme.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      credit
    }
    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
    // Decoded off the main thread like every other bundled picture, not on
    // each `body` pass and again at draw time.
    .task(id: clipID) {
      guard posterImage == nil,
        let url = ExerciseMediaLibrary.url(clipID, "jpg", in: "demos")
      else { return }
      let loaded = await MediaDecoder.shared.decode(url)
      guard !Task.isCancelled else { return }
      withFormaAnimation(motion, FormaMotion.fade) { posterImage = loaded }
    }
    .onDisappear { stopDemo() }
  }

  private func stopDemo() {
    monitor?.invalidate()
    monitor = nil
    player?.pause()
    looper?.disableLooping()
    player = nil
    looper = nil
  }

  @ViewBuilder private var poster: some View {
    if let posterImage {
      Image(uiImage: posterImage).resizable().scaledToFill().accessibilityHidden(true)
        .transition(motion.transition(.opacity))
    }
  }

  @ViewBuilder private var credit: some View {
    VStack(alignment: .leading, spacing: 4) {
      // CC BY asks for the work's title where one is supplied, as the website shows it.
      if !clip.title.isEmpty {
        Text("“\(clip.title)”").font(.footnote)
      }
      Text(clip.author.isEmpty ? (source?.name ?? "") : clip.author)
        .font(.footnote.weight(.semibold))
      if let source {
        if let url = URL(string: source.licenseUrl), url.scheme == "https" {
          // Borderless, so in the guide's List only the link's own text opens
          // it; a default-style link takes the whole row as its hit area.
          Link(source.license, destination: url).font(.footnote).buttonStyle(.borderless)
        } else {
          Text(source.license).font(.footnote)
        }
        if !source.notice.isEmpty {
          Text(source.notice).font(.caption).foregroundStyle(FormaTheme.secondary)
        }
      }
      if let url = URL(string: clip.url), url.scheme == "https" {
        Link("Original video", destination: url).font(.footnote).buttonStyle(.borderless)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private func play(_ url: URL) {
    let queue = AVQueuePlayer()
    // The clips have no audio track, so a muted player never interrupts what
    // the person is listening to; the app-wide audio session is left alone.
    queue.isMuted = true
    let loop = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
    looper = loop
    player = queue
    monitor = ExercisePlaybackMonitor(queue: queue, looper: loop) {
      unavailable = true
      stopDemo()
      AccessibilityNotification.Announcement("Video unavailable").post()
    }
    queue.play()
  }
}

/// The loop and individual poses share one card. Pause keeps the current video frame.
/// Entering Steps releases the player until the person explicitly asks to play again.
private struct ExerciseAnimationPlayer: View {
  private enum Mode: Equatable {
    case initial, poster, playing, paused
    case study(Int)
  }

  private enum Focus: Hashable { case cue, playback }

  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.colorSchemeContrast) private var contrast
  let id: String
  let name: String
  let animation: ExerciseMediaLibrary.Animation
  @State private var mode: Mode = .initial
  @State private var playbackFailed = false
  @AccessibilityFocusState private var focus: Focus?

  private var hasSteps: Bool {
    (2...12).contains(animation.steps.count)
      && animation.steps.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
  }

  private var controlLayout: AnyLayout {
    textSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: FormaSpacing.xs))
      : AnyLayout(HStackLayout(spacing: FormaSpacing.xs))
  }

  var body: some View {
    let video = playbackFailed ? nil : ExerciseMediaLibrary.url(id, "mp4", in: "animations")
    VStack(alignment: .leading, spacing: 0) {
      if case .study(let index) = mode, animation.steps.indices.contains(index) {
        study(index, canPlay: video != nil)
      } else {
        loop(video)
      }
    }
    .background(FormaTheme.heroInk)
    .clipShape(RoundedRectangle(cornerRadius: FormaRadius.card, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: FormaRadius.card, style: .continuous)
        .strokeBorder(FormaTheme.line)
    }
    .listRowInsets(EdgeInsets())
    .listRowBackground(Color.clear)
    .onAppear {
      // Sample autoplay once. Lifting a restriction later must never start a paused
      // demonstration or advance a pose. Manual Play remains available at every level.
      guard mode == .initial else { return }
      mode =
        video != nil && motion.allowsSpatialMotion && UIAccessibility.isVideoAutoplayEnabled
        ? .playing : .poster
    }
    .onChange(of: motion.allowsSpatialMotion) { _, allowed in
      if !allowed, mode == .playing { mode = .paused }
    }
    .onReceive(
      NotificationCenter.default.publisher(
        for: UIAccessibility.videoAutoplayStatusDidChangeNotification
      ).receive(on: RunLoop.main)
    ) { _ in
      if !UIAccessibility.isVideoAutoplayEnabled, mode == .playing { mode = .paused }
    }
  }

  @ViewBuilder private func loop(_ video: URL?) -> some View {
    let playing = mode == .playing
    Color.white
      .aspectRatio(animation.width / max(1, animation.height), contentMode: .fit)
      .overlay {
        if let video, playing || mode == .paused {
          LoopingVideo(url: video, isPlaying: playing) {
            guard mode == .playing || mode == .paused else { return }
            playbackFailed = true
            mode = .poster
            let message =
              hasSteps ? "Animation unavailable. Steps are available." : "Animation unavailable."
            AccessibilityNotification.Announcement(message).post()
          }
        } else {
          BundledImage(path: ("animations", id))
        }
      }
      .accessibilityIgnoresInvertColors()
      .accessibilityElement(children: .ignore)
      .accessibilityAddTraits(.isImage)
      .accessibilityLabel("How to perform \(name): \(animation.description)")
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      if video != nil {
        controlLayout {
          Text("FORMA animation")
            .font(FormaDisplayFont.font(size: 20, relativeTo: .headline))
            .foregroundStyle(.white)
          if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
          Text("\(Self.loopLength(animation.seconds, .abbreviated)) loop")
            .font(FormaFont.numeral(.footnote, weight: .medium))
            .foregroundStyle(FormaTheme.heroDetail)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          "Animated FORMA demonstration, \(Self.loopLength(animation.seconds, .wide)) loop")
      } else {
        Text("Animation unavailable").font(.footnote).foregroundStyle(FormaTheme.heroDetail)
      }
      controlLayout {
        if video != nil {
          control(playing ? "Pause" : "Play", icon: playing ? "pause.fill" : "play.fill") {
            mode = playing ? .paused : .playing
          }
          .accessibilityLabel("\(playing ? "Pause" : "Play") demonstration of \(name)")
          .accessibilityFocused($focus, equals: .playback)
        }
        if hasSteps {
          control("Steps", icon: "square.stack", prominent: true) {
            mode = .study(0)
            focus = .cue
          }
          .accessibilityHint("Study \(animation.steps.count) poses at your own pace.")
          .accessibilityIdentifier("guide-study-steps")
        }
      }
    }
    .padding(FormaSpacing.md)
  }

  @ViewBuilder private func study(_ index: Int, canPlay: Bool) -> some View {
    let total = animation.steps.count
    Color.white.aspectRatio(5.0 / 3.0, contentMode: .fit)
      .overlay {
        BundledImage(path: ("steps", "\(id)-\(index)"))
          .id("guide-pose-\(id)-\(index)")
          .transition(.identity)
      }
      .accessibilityIgnoresInvertColors()
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      controlLayout {
        Text("Step \(index + 1) of \(total)")
          .font(FormaFont.numeral(.headline)).foregroundStyle(.white)
          .accessibilityHidden(true)
        if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
        control(
          canPlay ? "Play" : "Close steps", icon: canPlay ? "play.fill" : "xmark",
          prominent: index == total - 1, compact: true
        ) {
          mode = canPlay ? .playing : .poster
          if canPlay { focus = .playback }
        }
        .accessibilityLabel(canPlay ? "Play demonstration of \(name)" : "Close steps")
        .accessibilityIdentifier("guide-step-play")
      }
      SetMap(counts: [total], completed: [index + 1], onDark: true).frame(height: 10)
      Text(animation.steps[index])
        .font(.body.weight(.medium)).foregroundStyle(.white)
        .lineLimit(2...).fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(spokenCue(index))
        .accessibilityIdentifier("guide-step-cue")
        .accessibilityFocused($focus, equals: .cue)
      controlLayout {
        control("Previous", icon: "chevron.backward", enabled: index > 0) {
          move(to: index - 1)
        }
        .accessibilityIdentifier("guide-step-previous")
        control(
          "Next", icon: "chevron.forward", prominent: index + 1 < total, enabled: index + 1 < total
        ) {
          move(to: index + 1)
        }
        .accessibilityIdentifier("guide-step-next")
      }
    }
    .padding(FormaSpacing.md)
  }

  private func spokenCue(_ index: Int) -> String {
    "Step \(index + 1) of \(animation.steps.count). \(animation.steps[index])"
  }

  private func move(to index: Int) {
    guard animation.steps.indices.contains(index) else { return }
    mode = .study(index)
    // Keep focus on the pressed control so another activation can advance again.
    AccessibilityNotification.Announcement(spokenCue(index)).post()
  }

  private func control(
    _ title: String, icon: String, prominent: Bool = false, compact: Bool = false,
    enabled: Bool = true, action: @escaping () -> Void
  ) -> some View {
    let shape = RoundedRectangle(cornerRadius: FormaRadius.field, style: .continuous)
    return Button(action: action) {
      Label(title, systemImage: icon)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(prominent ? FormaTheme.ink : .white)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, FormaSpacing.sm)
        .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 48)
        .background(prominent ? FormaTheme.lime : .clear, in: shape)
        .overlay {
          if !prominent {
            shape.strokeBorder(FormaTheme.heroDetail, lineWidth: contrast == .increased ? 2 : 1)
          }
        }
        .contentShape(shape)
    }
    .buttonStyle(PressableCardStyle())
    .disabled(!enabled)
    .opacity(enabled ? 1 : contrast == .increased ? 0.7 : 0.5)
  }

  /// "4.3 sec" for the caption, "4.3 seconds" for VoiceOver.
  static func loopLength(_ seconds: Double, _ width: Duration.UnitsFormatStyle.UnitWidth)
    -> String
  {
    Duration.milliseconds(Int((seconds * 1000).rounded())).formatted(
      .units(allowed: [.seconds], width: width, fractionalPart: .show(length: 1)))
  }
}

/// A silent looping video with no controls, drawn by an `AVPlayerLayer`. It
/// plays while on screen and stops when it leaves.
private struct LoopingVideo: UIViewRepresentable {
  let url: URL
  let isPlaying: Bool
  let onFailure: @MainActor () -> Void

  func makeUIView(context: Context) -> PlayerView {
    let view = PlayerView()
    view.prepare(url, onFailure: onFailure)
    return view
  }

  func updateUIView(_ view: PlayerView, context: Context) {
    view.setPlaying(isPlaying)
  }

  static func dismantleUIView(_ view: PlayerView, coordinator: ()) { view.stop() }

  final class PlayerView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    private var looper: AVPlayerLooper?
    private var player: AVQueuePlayer?

    private var monitor: ExercisePlaybackMonitor?
    private var wantsPlayback = false

    override func didMoveToWindow() {
      super.didMoveToWindow()
      setPlaying(wantsPlayback)
    }

    func setPlaying(_ requested: Bool) {
      wantsPlayback = requested
      if requested && window != nil {
        player?.play()
      } else {
        player?.pause()
      }
    }

    func prepare(_ url: URL, onFailure: @escaping @MainActor () -> Void) {
      let queue = AVQueuePlayer()
      queue.isMuted = true
      // A looping drawing, not footage: the screen still sleeps as usual.
      queue.preventsDisplaySleepDuringVideoPlayback = false
      let loop = AVPlayerLooper(player: queue, templateItem: AVPlayerItem(url: url))
      looper = loop
      monitor = ExercisePlaybackMonitor(queue: queue, looper: loop, onFailure: onFailure)
      let layer = self.layer as? AVPlayerLayer
      layer?.player = queue
      layer?.videoGravity = .resizeAspect
      player = queue
    }

    func stop() {
      monitor?.invalidate()
      monitor = nil
      setPlaying(false)
      looper?.disableLooping()
      (layer as? AVPlayerLayer)?.player = nil
      looper = nil
      player = nil
    }
  }
}

/// A bundled HEIC from `Media/<folder>/<name>.heic`, decoded by
/// `MediaDecoder` and cached.
struct BundledImage: View {
  let path: (folder: String, name: String)
  var contentMode: ContentMode = .fit
  @State private var result: (key: String, image: UIImage?)?

  var body: some View {
    let key = "\(path.folder)/\(path.name)"
    // SwiftUI can reuse this view across rapid pose changes. A previous drawing must
    // never be paired with the new cue, even before the replacement task starts.
    let resolved = result?.key == key
    let image = resolved ? result?.image : BundledImageCache.cached(path.folder, path.name)
    ZStack {
      if let image {
        Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
          .accessibilityHidden(true)
      } else if resolved {
        Label("Drawing unavailable", systemImage: "photo")
          .font(.footnote).foregroundStyle(FormaTheme.ink)
          .padding(FormaSpacing.sm)
      }
    }
    .accessibilityIgnoresInvertColors()
    .task(id: key) {
      let loaded = await BundledImageCache.load(path.folder, path.name)
      guard !Task.isCancelled else { return }
      result = (key, loaded)
    }
  }
}

@MainActor
enum BundledImageCache {
  private static let cache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 24
    // A single decoded 960 × 576 pose costs over 2 MiB. Budget bytes as well as items.
    cache.totalCostLimit = 24 * 1_024 * 1_024
    return cache
  }()

  static func cached(_ folder: String, _ name: String) -> UIImage? {
    cache.object(forKey: "\(folder)/\(name)" as NSString)
  }

  static func load(_ folder: String, _ name: String) async -> UIImage? {
    if let image = cached(folder, name) { return image }
    guard let url = ExerciseMediaLibrary.url(name, "heic", in: folder) else { return nil }
    let image = await MediaDecoder.shared.decode(url)
    guard !Task.isCancelled else { return nil }
    if let image, let bitmap = image.cgImage {
      cache.setObject(
        image, forKey: "\(folder)/\(name)" as NSString, cost: bitmap.bytesPerRow * bitmap.height)
    }
    return image
  }
}

/// One of the website's photos filling its frame, positioned like the web's
/// `background-position`: `focusY` 0 shows the top, 1 the bottom.
struct MediaPhoto: View {
  let photo: ExerciseMediaLibrary.Photo
  /// Where the photo's horizontal centre sits, 0 left to 1 right.
  var focusX: Double = 0.5
  @State private var image: UIImage?

  var body: some View {
    GeometryReader { proxy in
      if let image {
        let scale = max(
          proxy.size.width / max(1, image.size.width), proxy.size.height / max(1, image.size.height)
        )
        let width = image.size.width * scale
        let height = image.size.height * scale
        Image(uiImage: image).resizable()
          .frame(width: width, height: height)
          .offset(
            x: -(width - proxy.size.width) * focusX,
            y: -(height - proxy.size.height) * (photo.focusY ?? 0.5))
      }
    }
    .clipped()
    .background(FormaTheme.heroInk)
    // A photo, so Smart Invert leaves it as taken (today-start L10).
    .accessibilityIgnoresInvertColors()
    .accessibilityHidden(true)
    .task(id: photo.file) {
      let loaded = await BundledImageCache.load("photos", photo.file)
      guard !Task.isCancelled else { return }
      image = loaded
    }
  }
}

/// Where every picture, video and the display font in the app come from, and
/// under what terms. Each demo clip also carries its own credit in its guide.
struct MediaCreditsView: View {
  private var library: ExerciseMediaLibrary { .shared }
  @State private var fontLicence: String?

  var body: some View {
    List {
      Section("FORMA originals") {
        Text(
          "FORMA created the exercise illustrations, training photos and studio equipment images with AI assistance. The studio artwork identifies routines and does not demonstrate technique. FORMA’s animated guides use original drawings and animation code. The illustrated athletes are fictional."
        )
        Text("Animations are recorded frame for frame from the website's drawings.")
          .font(.footnote).foregroundStyle(FormaTheme.secondary)
      }
      Section("Demo videos") {
        ForEach(library.sources.keys.sorted(), id: \.self) { key in
          if let source = library.sources[key] {
            let count = library.clips.values.filter { $0.source == key }.count
            VStack(alignment: .leading, spacing: 4) {
              Text(source.name).font(.headline)
              Text(countPhrase(count, "clip")).font(.footnote)
                .foregroundStyle(FormaTheme.secondary)
              if let url = URL(string: source.licenseUrl), url.scheme == "https" {
                Link(source.license, destination: url)
              } else {
                Text(source.license)
              }
              if !source.notice.isEmpty {
                Text(source.notice).font(.footnote).foregroundStyle(FormaTheme.secondary)
              }
            }
            .padding(.vertical, 4)
          }
        }
      }
      Section("Font") {
        VStack(alignment: .leading, spacing: 4) {
          Text("Barlow Condensed Bold").font(FormaDisplayFont.font(size: 22, relativeTo: .title3))
          Text("Copyright 2017 The Barlow Project Authors. SIL Open Font License 1.1.")
            .font(.footnote).foregroundStyle(FormaTheme.secondary)
        }
        DisclosureGroup("Read the licence") {
          Text(fontLicence ?? "").font(.caption.monospaced()).textSelection(.enabled)
        }
      }
    }
    .navigationTitle("Pictures, videos & font")
    .navigationBarTitleDisplayMode(.inline)
    .scrollContentBackground(.hidden)
    .background(FormaTheme.canvas)
    .task {
      guard fontLicence == nil,
        let url = Bundle.main.url(forResource: "barlowcondensed-OFL", withExtension: "txt")
      else { return }
      fontLicence = try? String(contentsOf: url, encoding: .utf8)
    }
  }
}
