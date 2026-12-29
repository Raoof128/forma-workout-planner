import SwiftUI

/// The existing cross-platform schema carries one of three cover positions.
/// The iPhone and web use their own artwork for the same positions.
enum StudioCover: Int, CaseIterable, Sendable {
  case dumbbell = 0
  case barbell = 1
  case kettlebell = 2

  init(index: Int) { self = Self(rawValue: index) ?? .dumbbell }

  var asset: String {
    switch self {
    case .dumbbell: "StudioUpper"
    case .barbell: "StudioLower"
    case .kettlebell: "StudioFull"
    }
  }

  var label: String {
    switch self {
    case .dumbbell: "Dumbbell"
    case .barbell: "Barbell"
    case .kettlebell: "Kettlebell"
    }
  }
}

struct StudioCoverPicker: View {
  @Environment(AppModel.self) private var model
  @Environment(\.formaMotion) private var motion
  @Environment(\.dynamicTypeSize) private var type
  @Binding var index: Int

  var body: some View {
    VStack(alignment: .leading, spacing: FormaSpacing.sm) {
      Text("Routine cover").font(.subheadline.weight(.medium))
        .accessibilityAddTraits(.isHeader)
      let layout =
        type.isAccessibilitySize
        ? AnyLayout(VStackLayout(spacing: FormaSpacing.xs))
        : AnyLayout(HStackLayout(spacing: FormaSpacing.xs))
      layout {
        ForEach(StudioCover.allCases, id: \.self) { cover in
          choice(cover)
        }
      }
    }
    .padding(.vertical, FormaSpacing.xs)
  }

  private func choice(_ cover: StudioCover) -> some View {
    let chosen = cover.rawValue == index
    let shape = RoundedRectangle(cornerRadius: FormaRadius.field)
    return Button {
      guard !chosen else { return }
      index = cover.rawValue
      model.haptic(.selected)
    } label: {
      HStack(spacing: type.isAccessibilitySize ? FormaSpacing.sm : 0) {
        Color.clear.frame(height: 66)
          .frame(maxWidth: type.isAccessibilitySize ? 88 : .infinity)
          .overlay {
            Image(cover.asset).resizable().scaledToFill().accessibilityIgnoresInvertColors()
              .scaleEffect(chosen && motion.allowsSpatialMotion ? 1.08 : 1)
          }
          .clipShape(shape)
          .overlay {
            shape.strokeBorder(
              chosen ? FormaTheme.accent : FormaTheme.line, lineWidth: chosen ? 3 : 1)
          }
          .overlay(alignment: .bottomTrailing) {
            if chosen {
              Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(FormaTheme.ink)
                .frame(width: 23, height: 23)
                .background(FormaTheme.lime, in: Circle())
                .padding(6)
                .transition(motion.transition(.scale.combined(with: .opacity)))
            }
          }
        if type.isAccessibilitySize {
          Text(cover.label).font(.body.weight(.medium))
            .foregroundStyle(FormaTheme.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .formaAnimation(FormaMotion.state, value: chosen)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(cover.label) cover")
    .accessibilityAddTraits(chosen ? .isSelected : [])
    .accessibilityHint("Changes the routine artwork only.")
    .accessibilityIdentifier("routine-cover-\(cover.rawValue)")
  }
}

/// A horizontal gesture on the photograph changes the workout. Vertical
/// scrolling stays with Today and the adjacent menu provides the same choice
/// with text, keyboard, Voice Control and VoiceOver.
struct StudioSequence: View {
  @Environment(\.formaMotion) private var motion
  @Environment(\.layoutDirection) private var direction
  @GestureState private var drag: CGFloat = 0
  let asset: String
  let position: Int
  let count: Int
  let select: (Int) -> Void

  static func step(
    from position: Int, count: Int, horizontal: CGFloat,
    vertical: CGFloat, rtl: Bool
  ) -> Int? {
    guard count > 1, (0..<count).contains(position), horizontal.isFinite, vertical.isFinite,
      abs(horizontal) >= 44, abs(horizontal) > abs(vertical) * 1.5
    else { return nil }
    let forward = rtl ? horizontal > 0 : horizontal < 0
    if forward { return position + 1 == count ? 0 : position + 1 }
    return position == 0 ? count - 1 : position - 1
  }

  var body: some View {
    Color.clear
      .frame(height: 188)
      .overlay {
        Image(asset).resizable().scaledToFill().accessibilityIgnoresInvertColors()
          .scaleEffect(1 + abs(drag) * 0.052)
          .offset(x: drag * 7)
          .id(asset)
          .transition(motion.transition(.opacity.combined(with: .scale(scale: 1.04))))
      }
      .clipped()
      .overlay(alignment: .bottom) {
        LinearGradient(colors: [.clear, FormaTheme.heroInk], startPoint: .top, endPoint: .bottom)
          .frame(height: 50)
      }
      .overlay(alignment: .topLeading) {
        if count > 1 {
          Group {
            if count <= 6 {
              HStack(spacing: 4) {
                ForEach(0..<count, id: \.self) { i in
                  Capsule()
                    .fill(i == position ? FormaTheme.lime : .white.opacity(0.68))
                    .frame(width: i == position ? 18 : 5, height: 5)
                }
              }
            } else {
              Text("\(position + 1) / \(count)")
                .font(.caption.bold().monospacedDigit()).foregroundStyle(.white)
            }
          }
          .padding(.horizontal, 11).frame(minHeight: 28)
          .background(FormaTheme.heroInk.opacity(0.87), in: Capsule())
          .padding(.leading, FormaSpacing.md).padding(.top, FormaSpacing.lg)
        }
      }
      .contentShape(Rectangle())
      .simultaneousGesture(
        DragGesture(minimumDistance: 16)
          .updating($drag) { gesture, progress, _ in
            let delta = gesture.translation
            guard count > 1, motion.allowsSpatialMotion,
              abs(delta.width) > abs(delta.height) * 1.5
            else { return }
            progress = max(-1, min(1, delta.width / 110))
          }
          .onEnded { gesture in
            if let next = Self.step(
              from: position, count: count,
              horizontal: gesture.translation.width,
              vertical: gesture.translation.height,
              rtl: direction == .rightToLeft)
            {
              select(next)
            }
          }
      )
      .animation(motion.allowsSpatialMotion && drag == 0 ? FormaMotion.state : nil, value: drag)
      .animation(motion.allowsSpatialMotion ? FormaMotion.state : nil, value: position)
      .formaAnimation(FormaMotion.navigation, value: asset)
      .accessibilityHidden(true)
  }
}
