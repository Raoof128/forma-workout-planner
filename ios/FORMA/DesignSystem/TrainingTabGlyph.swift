import SwiftUI

/// The artwork lives on a 24-point grid. Only a newly chosen glyph gets
/// a timeline. Resting tabs, Reduce Motion and Off draw the finished pose.
struct TrainingTabGlyph: View {
  let tab: TrainingTab
  let selected: Bool
  let trigger: Int
  let animated: Bool

  var body: some View {
    Group {
      if animated {
        Color.clear.keyframeAnimator(initialValue: 1.0, trigger: trigger) { _, phase in
          TrainingTabDrawing(tab: tab, selected: selected, phase: selected ? phase : 1)
        } keyframes: { _ in
          LinearKeyframe(0.0, duration: 0)
          LinearKeyframe(1.0, duration: 0.46)
        }
      } else {
        TrainingTabDrawing(tab: tab, selected: selected, phase: 1)
      }
    }
    .accessibilityHidden(true)
  }
}

struct TrainingTabDrawing: View {
  let tab: TrainingTab
  let selected: Bool
  let phase: Double

  var body: some View {
    Canvas { context, size in
      let scale = min(size.width, size.height) / 24
      guard scale.isFinite, scale > 0 else { return }
      context.translateBy(x: size.width / 2, y: size.height / 2)
      context.scaleBy(x: scale, y: scale)
      switch tab {
      case .today: sun(in: &context)
      case .plan: stack(in: &context)
      case .progress: chart(in: &context)
      case .you: profile(in: &context)
      }
    }
  }

  /// An ease-out with a short delay per layer. Clamp at both ends so a
  /// rapid second tap can never reverse a stroke or produce a negative bar.
  private func progress(delay: Double = 0) -> CGFloat {
    let t = min(1, max(0, (phase - delay) / (1 - delay)))
    return 1 - (1 - t) * (1 - t) * (1 - t)
  }

  private var stroke: StrokeStyle {
    StrokeStyle(lineWidth: selected ? 2.25 : 1.85, lineCap: .round, lineJoin: .round)
  }

  /// A weight plate at the centre of the sun. The spokes rotate one
  /// position and extend from the plate without moving the centre.
  private func sun(in context: inout GraphicsContext) {
    let t = progress()
    let radius = 4.8 + (selected ? 0.7 : 0)
    var plate = Path(
      ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
    if selected {
      plate.addEllipse(in: CGRect(x: -1.55, y: -1.55, width: 3.1, height: 3.1))
      context.fill(plate, with: .foreground, style: FillStyle(eoFill: true))
    } else {
      context.stroke(plate, with: .foreground, style: stroke)
    }
    var rays = Path()
    for index in 0..<8 {
      let angle = (CGFloat(index) + t) * .pi / 4
      let x = cos(angle)
      let y = sin(angle)
      rays.move(to: CGPoint(x: 8.3 * x, y: 8.3 * y))
      let length = 8.7 + t * 2
      rays.addLine(to: CGPoint(x: length * x, y: length * y))
    }
    context.stroke(rays, with: .foreground, style: stroke)
  }

  /// The top plate lifts first and the two lower edges fan out beneath it.
  private func stack(in context: inout GraphicsContext) {
    for index in 0..<3 {
      let t = progress(delay: Double(index) * 0.12)
      let y = CGFloat(index - 1) * (3.1 + 1.9 * t)
      var plate = Path()
      plate.move(to: CGPoint(x: -10, y: y))
      plate.addLine(to: CGPoint(x: 0, y: y + 5))
      plate.addLine(to: CGPoint(x: 10, y: y))
      if index == 0 {
        plate.addLine(to: CGPoint(x: 0, y: y - 5))
        plate.closeSubpath()
        if selected { context.fill(plate, with: .foreground) }
      }
      context.stroke(plate, with: .foreground, style: stroke)
    }
  }

  private func chart(in context: inout GraphicsContext) {
    let width: CGFloat = selected ? 4.1 : 3.35
    for (index, height) in [7.0, 14, 10.5, 19].enumerated() {
      let t = progress(delay: Double(index) * 0.095)
      let h = 4 + t * (height - 4)
      let x = (CGFloat(index) - 1.5) * 5.65
      let column = CGRect(x: x - width / 2, y: 9.5 - h, width: width, height: h)
      context.fill(Path(roundedRect: column, cornerRadius: width / 2), with: .foreground)
    }
  }

  private func profile(in context: inout GraphicsContext) {
    let t = progress()
    var orbit = Path()
    orbit.addArc(
      center: .zero, radius: 10, startAngle: .degrees(-90),
      endAngle: .degrees(90 + 180 * t), clockwise: false)
    context.stroke(orbit, with: .foreground, style: stroke)
    let head = Path(ellipseIn: CGRect(x: -3.25, y: -6.4 + 2 * (1 - t), width: 6.5, height: 6.5))
    var shoulders = Path()
    shoulders.move(to: CGPoint(x: -7, y: 7))
    shoulders.addCurve(
      to: CGPoint(x: 7, y: 7), control1: CGPoint(x: -5.8, y: 1.1),
      control2: CGPoint(x: 5.8, y: 1.1))
    if selected {
      context.fill(head, with: .foreground)
      shoulders.addQuadCurve(to: CGPoint(x: -7, y: 7), control: CGPoint(x: 0, y: 12.5))
      context.fill(shoulders, with: .foreground)
    } else {
      context.stroke(head, with: .foreground, style: stroke)
    }
    context.stroke(shoulders, with: .foreground, style: stroke)
  }
}
