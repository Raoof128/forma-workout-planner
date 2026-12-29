import SwiftUI

/// Each group is a movement. Solid ticks represent the count logged (or
/// kept, in the cut preview), not the order in which sets were completed.
/// The enclosing control supplies the exact counts in text and for VoiceOver.
struct SetMap: View {
  let counts: [Int]
  let completed: [Int]
  let onDark: Bool

  var body: some View {
    ZStack {
      strip.id(completed).transition(.opacity)
    }
    .formaAnimation(FormaMotion.state, value: completed)
    .accessibilityHidden(true)
  }

  private var strip: some View {
    let ink = onDark ? FormaTheme.lime : FormaTheme.accent
    let edge = onDark ? FormaTheme.heroDetail : FormaTheme.boundary
    return Canvas { context, size in
      let groups = counts.prefix(100).map { min(100, max(0, $0)) }
      let total = groups.reduce(0, +)
      guard total > 0, size.width > 0, size.height > 0 else { return }
      let n = CGFloat(total)
      let breaks = CGFloat(max(0, groups.filter { $0 > 0 }.count - 1))
      let space = min(7, size.width / (2 * n + 3 * breaks))
      let step = (size.width - space * breaks) / n
      let gap = min(2, step * 0.14)
      let h = size.height
      let y = min(0.5, h / 8)
      let width = max(0, step - gap)
      var x = gap / 2
      for (index, group) in groups.enumerated() where group > 0 {
        let filled = completed.indices.contains(index) ? completed[index] : 0
        for set in 0..<group {
          let rect = CGRect(x: x, y: y, width: width, height: h - 2 * y)
          let shape = Path(roundedRect: rect, cornerRadius: min(3, width / 3, h / 4))
          if set < filled {
            context.fill(shape, with: .color(ink))
          } else if width >= 4 && h >= 5 {
            context.stroke(shape, with: .color(edge), lineWidth: 1)
          } else {
            context.fill(shape, with: .color(edge.opacity(0.52)))
          }
          x += step
        }
        x += space
      }
    }
  }
}

/// A rack drawn from today's prescription. Each band of plates is one
/// movement, and each plate is a set. Very long plans use an overview.
struct SessionRack: View {
  let counts: [Int]

  var body: some View {
    Canvas { context, size in
      let groups = counts.prefix(100).filter { $0 > 0 }.map { min($0, 12) }
      guard size.width > 0, size.height > 0, !groups.isEmpty else { return }
      let w = size.width
      let h = size.height
      let lime = FormaTheme.lime
      let floor = FormaTheme.heroInk
      let total = groups.reduce(0, +)
      // The topographic lines stay in the crop, even when the phone is wide.
      let origin = CGPoint(x: 0.53 * w, y: 0.52 * h)
      for ring in 1...14 {
        let radius = CGFloat(ring) * 0.079 * w
        let orbit = CGRect(
          x: origin.x - radius, y: origin.y - radius * 0.48,
          width: radius * 2, height: radius * 0.96)
        context.stroke(
          Path(ellipseIn: orbit), with: .color(lime.opacity(0.105)), lineWidth: 0.6)
      }
      context.translateBy(x: origin.x, y: origin.y)
      context.rotate(by: .degrees(-12))
      let ry = min(h * 0.36, w * 0.145)
      let rx = ry * 0.52
      let span = min(w * 0.68, 2.5 * h, CGFloat(total) * 21)
      let pitch = span / (CGFloat(total) + 0.85 * CGFloat(groups.count - 1))
      let bounds = CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry)
      let metal = Gradient(colors: [
        Color(hex: 0xF3FFBB), lime, Color(hex: 0xB2CA5B), Color(hex: 0x557125),
      ])
      let steel = Gradient(colors: [
        Color(hex: 0x869482), Color(hex: 0x364337), Color(hex: 0x212B24), floor,
      ])
      let axle = CGRect(x: -span / 2 - rx, y: -5, width: span + 2 * rx, height: 10)
      context.fill(Path(roundedRect: axle, cornerRadius: 5), with: .color(.white.opacity(0.48)))
      // Draw far to near. For dense plans the compact SetMap below carries detail.
      var x = (span - pitch) / 2
      for (group, count) in groups.enumerated().reversed() {
        let bright = group.isMultiple(of: 2)
        let ratio: CGFloat = 0.68 + 0.32 * min(1, CGFloat(count) / 3)
        for plate in (0..<count).reversed() {
          defer { x -= pitch }
          if pitch < 1.5, plate != 0 { continue }
          let face = bounds.insetBy(dx: rx * (1 - ratio), dy: ry * (1 - ratio))
            .offsetBy(dx: x, dy: 0)
          let rim = Path(ellipseIn: face.offsetBy(dx: max(1, pitch * 0.52), dy: 0))
          context.fill(rim, with: .color(bright ? Color(hex: 0x7F953C) : floor))
          context.stroke(rim, with: .color(floor), lineWidth: 1.25)
          let disc = Path(ellipseIn: face)
          context.fill(
            disc,
            with: .linearGradient(
              bright ? metal : steel, startPoint: CGPoint(x: face.minX, y: face.minY),
              endPoint: CGPoint(x: face.maxX, y: face.maxY)))
          context.stroke(disc, with: .color(bright ? lime : .white.opacity(0.5)), lineWidth: 0.75)
          if plate == 0 {
            let line = Path(ellipseIn: face.insetBy(dx: rx * 0.14, dy: ry * 0.14))
            context.stroke(line, with: .color(bright ? floor.opacity(0.38) : .white.opacity(0.3)))
            let hub = Path(ellipseIn: CGRect(x: x - 4, y: -8, width: 8, height: 16))
            context.fill(hub, with: .color(floor))
            context.stroke(hub, with: .color(.white.opacity(0.65)))
          }
        }
        x -= pitch * 0.85
      }
    }
    .clipped()
    .accessibilityHidden(true)
  }
}
