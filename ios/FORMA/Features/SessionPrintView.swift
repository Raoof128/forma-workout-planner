import FORMACore
import SwiftUI

extension SessionPrintArt {
  init(_ session: WorkoutSession) {
    let map = WorkoutNavigation(session)
    self.init(counts: map.counts, completed: map.completed)
  }

  var spokenSummary: String {
    "\(done) of \(countPhrase(total, "set")) completed across \(countPhrase(rows, "exercise"))."
  }
}

/// Avoid carrying notes, session names, identifiers, timestamps, measurements
/// or Watch data into the share view. A print contains only set geometry and totals.
struct SessionPrintLink: View {
  let art: SessionPrintArt
  @State private var showingPrint = false
  @State private var thumbnail: CGImage?
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.formaMotion) private var motion

  var body: some View {
    if art.done > 0 {
      Button {
        showingPrint = true
      } label: {
        HStack(spacing: FormaSpacing.md) {
          if !type.isAccessibilitySize {
            ZStack {
              RoundedRectangle(cornerRadius: FormaRadius.field).fill(FormaTheme.heroInk)
              if let thumbnail {
                Image(decorative: thumbnail, scale: 3)
                  .resizable().scaledToFit().padding(4)
                  .transition(motion.transition(.opacity.combined(with: .scale(scale: 0.9))))
              }
            }
            .frame(width: 78, height: 72)
            .accessibilityHidden(true)
          }
          VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
            Text("Session Print")
              .font(FormaDisplayFont.font(size: 26, relativeTo: .headline))
              .foregroundStyle(FormaTheme.primary)
            Text("See your sets as a sculpture.")
              .font(.subheadline).foregroundStyle(FormaTheme.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          Image(systemName: "chevron.right")
            .font(.subheadline.weight(.semibold)).foregroundStyle(FormaTheme.secondary)
            .accessibilityHidden(true)
        }
        .padding(FormaSpacing.sm)
        .background(FormaTheme.surface, in: RoundedRectangle(cornerRadius: FormaRadius.card))
        .overlay { RoundedRectangle(cornerRadius: FormaRadius.card).strokeBorder(FormaTheme.line) }
        .contentShape(Rectangle())
      }
      .buttonStyle(PressableCardStyle())
      .accessibilityLabel("Session Print")
      .accessibilityHint("Preview artwork made from this workout’s set totals.")
      .accessibilityIdentifier("session-print-open")
      .task(id: art) {
        thumbnail = nil
        guard !type.isAccessibilitySize else { return }
        let result = await SessionPrintRenderer.shared.image(
          for: art, finish: .lime, size: .thumbnail)
        guard !Task.isCancelled else { return }
        withFormaAnimation(motion, FormaMotion.reveal) { thumbnail = result }
      }
      .sheet(isPresented: $showingPrint) { SessionPrintView(art: art) }
    }
  }
}

/// The same rendered pixels appear in the preview and the share sheet. A
/// previous palette is never shared while its replacement is being rendered.
struct SessionPrintView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.formaMotion) private var motion
  @Environment(\.scenePhase) private var phase
  @Environment(\.dynamicTypeSize) private var type
  @Environment(AppModel.self) private var model
  let art: SessionPrintArt
  @State private var finish = SessionPrintArt.Finish.lime
  @State private var angle = SessionPrintAngle()
  @State private var output: Output?
  @State private var frame: TurnFrame?
  @State private var retry = 0

  private struct Input: Equatable {
    let art: SessionPrintArt
    let finish: SessionPrintArt.Finish
    let angle: SessionPrintAngle
    let retry: Int
  }

  private struct RenderRequest: Equatable {
    let input: Input
    let active: Bool
    let animate: Bool
  }

  private struct TurnFrame {
    let input: Input
    let plate: CGImage
  }

  private struct Output {
    let input: Input
    let image: UIImage?
  }

  var body: some View {
    let request = Input(art: art, finish: finish, angle: angle, retry: retry)
    let render = RenderRequest(
      input: request, active: phase == .active, animate: motion.allowsSpatialMotion)
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: FormaSpacing.md) {
          if let output, output.input == request, output.image == nil {
            ContentUnavailableView {
              Label("Couldn’t draw this print", systemImage: "photo")
            } description: {
              Text("Your saved workout is unchanged.")
            } actions: {
              Button("Try again") { retry += 1 }
            }
          } else {
            Color.clear.aspectRatio(4 / 5, contentMode: .fit)
              .overlay {
                if let frame, frame.input == request, render.animate {
                  // The poster furniture stays still. Only the projection of
                  // the individual plates changes while the sculpture turns.
                  GeometryReader { bounds in
                    SessionPrintPoster(art: art, finish: finish, plate: frame.plate)
                      .frame(width: 360, height: 450)
                      .environment(\.dynamicTypeSize, .large)
                      .environment(\.colorScheme, .dark)
                      .environment(\.layoutDirection, .leftToRight)
                      .scaleEffect(bounds.size.width / 360, anchor: .topLeading)
                      .accessibilityIgnoresInvertColors()
                  }
                } else if let output, output.input.art == art, let image = output.image {
                  Image(uiImage: image)
                    .resizable().scaledToFit()
                    .accessibilityIgnoresInvertColors()
                    .id(output.input.finish)
                    .transition(motion.transition(.opacity.combined(with: .scale(scale: 0.98))))
                } else {
                  ProgressView("Drawing your print…").tint(FormaTheme.lime)
                    .foregroundStyle(FormaTheme.heroDetail)
                }
              }
              .background(FormaTheme.heroInk)
              .clipShape(RoundedRectangle(cornerRadius: FormaRadius.hero))
              .overlay {
                RoundedRectangle(cornerRadius: FormaRadius.hero).strokeBorder(FormaTheme.line)
              }
              .accessibilityElement(children: .ignore)
              .accessibilityLabel("Session Print")
              .accessibilityValue("\(art.spokenSummary) \(finish.rawValue). \(angle.description).")
              .accessibilityIdentifier("session-print-preview")
          }
          finishPicker
          actions(for: request)
          Text(
            "Only the artwork and set and exercise counts appear in the image. Names, dates, weights, notes and Watch readings stay out."
          )
          .font(.footnote).foregroundStyle(FormaTheme.secondary)
          .fixedSize(horizontal: false, vertical: true)
          VStack(alignment: .leading, spacing: FormaSpacing.xs) {
            Text("How to read your print").font(.headline).accessibilityAddTraits(.isHeader)
            Text(art.spokenSummary)
              .font(.subheadline.weight(.medium))
            Text(
              art.grouped
                ? "Each band groups neighboring exercises in workout order. More completed sets give a band more color."
                : "Each band follows an exercise in workout order. Completed sets add color. The rest of the band stays graphite."
            )
            .font(.subheadline).foregroundStyle(FormaTheme.secondary)
            .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: 430)
        .padding(FormaSpacing.lg)
        .frame(maxWidth: .infinity)
      }
      .background(FormaTheme.canvas)
      .navigationTitle("Session Print")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }.accessibilityIdentifier("session-print-done")
        }
      }
      .task(id: render) { await prepare(render) }
    }
  }

  @ViewBuilder
  private func actions(for request: Input) -> some View {
    if type.isAccessibilitySize {
      HStack {
        turnButton(forward: false)
        Text(angle.description).font(.headline.monospacedDigit())
          .frame(maxWidth: .infinity)
        turnButton(forward: true)
      }
      share(request)
    } else {
      HStack(spacing: FormaSpacing.sm) {
        turnButton(forward: false)
        share(request)
        turnButton(forward: true)
      }
    }
  }

  private func turnButton(forward: Bool) -> some View {
    Button {
      angle = SessionPrintAngle(angle.index + (forward ? 1 : -1))
      model.haptic(.selected)
    } label: {
      Image(systemName: forward ? "rotate.right" : "rotate.left")
        .font(.title3.weight(.semibold))
        .foregroundStyle(FormaTheme.primary)
        .frame(width: 56, height: 56)
        .background(FormaTheme.surface, in: Circle())
        .overlay { Circle().strokeBorder(FormaTheme.boundary) }
        .contentShape(Circle())
    }
    .buttonStyle(PressableCardStyle())
    .accessibilityLabel(forward ? "Turn sculpture clockwise" : "Turn sculpture counterclockwise")
    .accessibilityValue(angle.description)
    .accessibilityIdentifier(forward ? "session-print-right" : "session-print-left")
  }

  @ViewBuilder
  private func share(_ request: Input) -> some View {
    if let output, output.input == request, let image = output.image {
      let item = Image(uiImage: image)
      ShareLink(item: item, preview: SharePreview("FORMA Session Print", image: item)) {
        Label("Share print", systemImage: "square.and.arrow.up")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(PrimaryButtonStyle())
      .accessibilityIdentifier("session-print-share")
    } else if output?.input != request {
      ProgressView().accessibilityLabel("Preparing image")
        .frame(maxWidth: .infinity, minHeight: 56)
    } else {
      Text(angle.description).font(.subheadline.monospacedDigit())
        .frame(maxWidth: .infinity, minHeight: 56)
    }
  }

  private func prepare(_ request: RenderRequest) async {
    frame = nil
    let input = request.input
    guard request.active, output?.input != input else { return }
    if request.animate, let old = output?.input,
      old.art == input.art, old.finish == input.finish, old.angle != input.angle
    {
      await turn(from: old.angle, to: input)
    }
    guard !Task.isCancelled else { return }
    let sculpture = await SessionPrintRenderer.shared.image(
      for: input.art, finish: input.finish, size: .poster, rotation: input.angle.radians)
    guard !Task.isCancelled else { return }
    let image = sculpture.flatMap {
      SessionPrintPoster.render(art: input.art, finish: input.finish, plate: $0)
    }
    let next = Output(input: input, image: image)
    if frame != nil {
      frame = nil
      output = next
    } else {
      withFormaAnimation(motion, FormaMotion.reveal) { output = next }
    }
  }

  /// Time the turn against a monotonic clock. Drop late frames on slower
  /// hardware instead of extending the turn or queuing stale work.
  private func turn(from old: SessionPrintAngle, to input: Input) async {
    let clock = ContinuousClock()
    let start = clock.now
    let duration = Duration.milliseconds(400)
    for step in 1...12 {
      let deadline = start + duration * step / 12
      if clock.now > deadline && step != 12 { continue }
      let rotation = input.angle.angle(from: old, progress: Double(step) / 12)
      guard
        let plate = await SessionPrintRenderer.shared.image(
          for: input.art, finish: input.finish, size: .turning, rotation: rotation)
      else { return }
      do { try await clock.sleep(until: deadline) } catch { return }
      guard !Task.isCancelled else { return }
      frame = TurnFrame(input: input, plate: plate)
    }
  }

  private var finishPicker: some View {
    let layout =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: FormaSpacing.xs))
      : AnyLayout(HStackLayout(spacing: FormaSpacing.xs))
    return layout {
      ForEach(SessionPrintArt.Finish.allCases, id: \.self) { color in
        let selected = finish == color
        Button {
          guard !selected else { return }
          finish = color
          model.haptic(.selected)
        } label: {
          HStack(spacing: FormaSpacing.xxs) {
            ZStack {
              Circle().fill(Color(hex: color.accent))
                .overlay { Circle().strokeBorder(FormaTheme.ink.opacity(0.4)) }
              if selected {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
                  .foregroundStyle(FormaTheme.ink)
              }
            }
            .frame(width: 20, height: 20).accessibilityHidden(true)
            Text(color.rawValue).font(.subheadline.weight(.semibold))
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, minHeight: 48)
          .background(FormaTheme.surface, in: Capsule())
          .overlay {
            Capsule().strokeBorder(
              selected ? FormaTheme.accent : FormaTheme.boundary,
              lineWidth: selected ? 2 : 1)
          }
          .foregroundStyle(FormaTheme.primary)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(color.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("session-print-\(color.rawValue.lowercased())")
      }
    }
  }
}

/// Fixed type belongs to the exported image. The view above repeats the
/// numbers in Dynamic Type and exposes them separately to VoiceOver.
struct SessionPrintPoster: View {
  let art: SessionPrintArt
  let finish: SessionPrintArt.Finish
  let plate: CGImage

  static func render(art: SessionPrintArt, finish: SessionPrintArt.Finish, plate: CGImage)
    -> UIImage?
  {
    let poster = Self(art: art, finish: finish, plate: plate)
      .frame(width: 360, height: 450)
      .environment(\.dynamicTypeSize, .large)
      .environment(\.colorScheme, .dark)
      .environment(\.layoutDirection, .leftToRight)
    let renderer = ImageRenderer(content: poster)
    renderer.scale = 3
    renderer.isOpaque = true
    return renderer.uiImage
  }

  var body: some View {
    let color = Color(hex: finish.accent)
    ZStack {
      Color(hex: 0x0F1512)
      RadialGradient(
        colors: [color.opacity(0.115), .clear], center: .center, startRadius: 0, endRadius: 220)
      Canvas { context, size in
        for i in 1...10 {
          let r = CGFloat(i) * 21
          let box = CGRect(x: size.width / 2 - r, y: 212 - r, width: 2 * r, height: 2 * r)
          context.stroke(Path(ellipseIn: box), with: .color(color.opacity(0.10)), lineWidth: 0.5)
        }
      }
      VStack(spacing: 0) {
        HStack(spacing: 7) {
          FormaMark().fill(FormaTheme.ink).frame(width: 24, height: 24)
            .padding(3).background(color, in: RoundedRectangle(cornerRadius: 9))
          Text("FORMA").font(.system(size: 16, weight: .black)).tracking(2.6)
          Spacer()
          Text("SESSION PRINT").font(.system(size: 10, weight: .bold)).tracking(1.6)
            .foregroundStyle(color)
        }
        .padding(.horizontal, 22).padding(.top, 21)
        Spacer()
        Image(decorative: plate, scale: 3).resizable().scaledToFit()
          .frame(width: 332, height: 290)
          .shadow(color: .black.opacity(0.42), radius: 12, y: 8)
        Spacer()
        VStack(alignment: .leading, spacing: 9) {
          Rectangle().fill(color.opacity(0.38)).frame(height: 0.6)
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            metric("\(art.done) / \(art.total)", title: "SETS COMPLETED", tint: color)
              .frame(maxWidth: .infinity, alignment: .leading)
            metric(
              String(format: "%02d", art.rows), title: art.rows == 1 ? "EXERCISE" : "EXERCISES",
              tint: .white)
          }
        }.padding(.horizontal, 22).padding(.bottom, 19)
      }
    }
    .foregroundStyle(.white)
  }

  private func metric(_ value: String, title: String, tint: Color) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(value).font(FormaDisplayFont.font(size: 38, relativeTo: .largeTitle)).foregroundStyle(
        tint
      )
      .lineLimit(1).minimumScaleFactor(0.64)
      Text(title).font(.system(size: 10, weight: .bold)).tracking(1.35)
    }
  }
}
