import CoreGraphics
import Foundation
import simd

/// The share image uses a stable view of the sculpture. Traverse the shorter
/// arc when a turn crosses zero so the last and first angles are neighbours.
struct SessionPrintAngle: Sendable, Equatable {
  static let count = 8
  let index: Int

  init(_ index: Int = 0) {
    self.index = (index % Self.count + Self.count) % Self.count
  }

  var radians: Double { Double(index) * 2 * .pi / Double(Self.count) }
  var description: String { "View \(index + 1) of \(Self.count)" }

  func angle(from previous: Self, progress: Double) -> Double {
    guard progress.isFinite, progress > 0 else { return previous.radians }
    guard progress < 1 else { return radians }
    let delta = radians - previous.radians
    let turn = atan2(sin(delta), cos(delta))
    let eased = progress * progress * (3 - 2 * progress)
    return previous.radians + turn * eased
  }
}

/// The only inputs to a print are row counts, in the order they appear on the
/// saved workout. Nothing here can see an account, a date or a Health reading.
struct SessionPrintArt: Equatable, Sendable {
  struct Band: Equatable, Sendable {
    let done: Int
    let total: Int
  }

  enum Finish: String, CaseIterable, Sendable {
    case lime = "Lime"
    case ice = "Ice"
    case ember = "Ember"

    var accent: UInt {
      switch self {
      case .lime: 0xDFF779
      case .ice: 0xA7E6FF
      case .ember: 0xFF9969
      }
    }

    fileprivate var tones: [UInt] {
      switch self {
      case .lime: [0x222B13, 0x6D8921, 0xD5F356, 0xF7FFC4, 0xA9CA2F, 0x435612]
      case .ice: [0x16243A, 0x3C79AA, 0x89D6FE, 0xF0FEFF, 0x6BAFD8, 0x174162]
      case .ember: [0x381713, 0xA34417, 0xFF9252, 0xFFE2A8, 0xF56C43, 0x67261E]
      }
    }
  }

  let bands: [Band]
  let rows: Int
  var done: Int { bands.reduce(0) { $0 + $1.done } }
  var total: Int { bands.reduce(0) { $0 + $1.total } }
  var grouped: Bool { bands.count < rows }

  init(counts: [Int], completed: [Int]) {
    // Bound drawing work even for a 100-movement imported session. Distribute
    // adjacent rows into equal-sized bins and retain every logged set.
    let length = min(counts.count, 100)
    rows = length
    let size = min(length, 16)
    bands = (0..<size).map { i in
      var kept = 0
      var sets = 0
      for row in (i * length / size)..<((i + 1) * length / size) {
        let count = min(100, max(counts[row], 0))
        sets += count
        if completed.indices.contains(row) { kept += min(max(0, completed[row]), count) }
      }
      return Band(done: kept, total: sets)
    }
  }
}

extension SessionPrintArt {
  private typealias Vector = SIMD3<Double>

  private struct Disc {
    let depth: Double
    let center: CGPoint
    let xAxis: CGPoint
    let yAxis: CGPoint
    let lit: Bool
    let end: Bool
    let ridge: Bool

    var transform: CGAffineTransform {
      CGAffineTransform(a: xAxis.x, b: xAxis.y, c: yAxis.x, d: yAxis.y, tx: center.x, ty: center.y)
    }

    var bounds: CGRect {
      let x = hypot(xAxis.x, yAxis.x)
      let y = hypot(xAxis.y, yAxis.y)
      return CGRect(x: center.x - x, y: center.y - y, width: x * 2, height: y * 2)
    }
  }

  /// A swept family of weight plates. The centreline curves in three
  /// dimensions. Each slice is cut perpendicular to its local tangent.
  private func geometry(rotation: Double) -> [Disc] {
    guard !bands.isEmpty else { return [] }
    // Orbit around the vertical axis before applying the fixed camera. Moving
    // the basis as well as the centre keeps each face normal to the curve.
    let c = cos(rotation)
    let s = sin(rotation)
    func project(_ vector: Vector) -> Vector {
      let x = c * vector.x - s * vector.y
      let y = s * vector.x + c * vector.y
      return Self.camera(Vector(x, y, vector.z))
    }
    let stamp = bands.enumerated().reduce(0) { $0 + ($1.offset + 1) * ($1.element.done + 2) }
    let phase = Double(stamp % 17) * 0.16
    let n = bands.count
    let breakAngle = min(0.145, 0.91 / Double(n))
    let length = 5.77 - breakAngle * Double(n)
    let weight = Double(done + n * 2)
    var start = 0.62
    var result = [Disc]()
    for (index, band) in bands.enumerated() {
      let span = length * Double(band.done + 2) / weight
      let progress = Double(band.done) / Double(max(1, band.total))
      let samples = max(6, Int(ceil(span * 36)))
      let count = min(band.total, samples)
      let bright = Int(ceil(Double(count) * progress))
      for i in 0...samples {
        let t = Double(i) / Double(samples)
        let u = start + t * span
        let a = u * 2 + phase
        let radius = 92.0 + 5 * cos(3 * u + phase)
        let dr = -15 * sin(3 * u + phase)
        let center = Vector(radius * cos(u), radius * sin(u), 29 * sin(a))
        let tangent = simd_normalize(
          Vector(dr * cos(u) - radius * sin(u), dr * sin(u) + radius * cos(u), 58 * cos(a)))
        let normal = simd_normalize(simd_cross(tangent, Vector(0, 0, 1)))
        let binormal = simd_cross(tangent, normal)
        let local = i * count / (samples + 1)
        let lit = local < bright
        let groove = i > 0 && local != (i - 1) * count / (samples + 1)
        let size = (24.0 + 12 * progress + 5 * sin(3 * u + 0.3)) * (groove ? 0.93 : 1)
        let position = project(center)
        let x = project(normal * size)
        let y = project(binormal * size)
        // Give every plate a rounded edge. A flat face would disappear as
        // the camera passed its edge. Project all three radii and factor the
        // 2 × 2 screen covariance into a transform of the unit circle. The
        // web print uses the same half-thickness and projection.
        let rim = project(tangent * 2.55)
        let across = Vector(x.x, y.x, rim.x)
        let down = Vector(x.y, y.y, rim.y)
        let xx = simd_length(across)
        let xy = simd_dot(across, down) / xx
        let yy = sqrt(max(0, simd_length_squared(down) - xy * xy))
        result.append(
          Disc(
            depth: position.z, center: CGPoint(x: position.x, y: position.y),
            xAxis: CGPoint(x: xx, y: xy), yAxis: CGPoint(x: 0, y: yy),
            lit: lit, end: i == 0 || i == samples,
            ridge: groove || (i + index) % 4 == 0))
      }
      start += span + breakAngle
    }
    return result.sorted { $0.depth < $1.depth }
  }

  private static func camera(_ v: Vector) -> Vector {
    let y = 0.79 * v.y - 0.61 * v.z
    return Vector(0.93 * v.x + 0.37 * y, -0.37 * v.x + 0.93 * y, 0.61 * v.y + 0.79 * v.z)
  }

  func draw(in context: CGContext, rect: CGRect, finish: Finish, rotation: Double = 0) {
    guard rect.width > 0, rect.height > 0, rotation.isFinite, !bands.isEmpty else { return }
    let plates = geometry(rotation: rotation)
    let box = plates.reduce(CGRect.null) { $0.union($1.bounds) }
    guard box.width > 0, box.height > 0 else { return }
    let scale = 0.99 * min(rect.width / box.width, rect.height / box.height)
    let graphite: [UInt] = [0x060B09, 0x191F1D, 0x505C56, 0xC3CEC6, 0x47554E, 0x101813]
    guard let pearl = Self.gradient(finish.tones), let metal = Self.gradient(graphite) else {
      return
    }
    context.saveGState()
    defer { context.restoreGState() }
    context.translateBy(x: rect.midX, y: rect.midY)
    context.scaleBy(x: scale, y: scale)
    context.translateBy(x: -box.midX, y: -box.midY)
    let light = Self.color(0xF5FFE6)
    let shade = Self.color(0x08100D)
    let unit = CGRect(x: -1, y: -1, width: 2, height: 2)
    for plate in plates {
      // An exactly edge-on slice has no area. Do not pass a singular
      // transform to the rasterizer.
      let matrix = plate.transform
      guard abs(matrix.a * matrix.d - matrix.b * matrix.c) > 0.01 else { continue }
      var transform = matrix
      let rim = CGPath(ellipseIn: unit, transform: &transform)
      let diameter = max(plate.bounds.width, plate.bounds.height)
      let reach = CGPoint(x: diameter * 0.26, y: diameter * 0.45)
      let center = plate.center
      context.saveGState()
      context.addPath(rim)
      context.clip()
      context.drawLinearGradient(
        plate.lit ? pearl : metal,
        start: CGPoint(x: center.x - reach.x, y: center.y + reach.y),
        end: CGPoint(x: center.x + reach.x, y: center.y - reach.y),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
      context.restoreGState()
      context.addPath(rim)
      context.setStrokeColor(plate.ridge ? shade : light)
      context.setAlpha(plate.ridge ? 0.56 : 0.34)
      context.setLineWidth(plate.ridge ? 0.89 : 0.41)
      context.strokePath()
      context.setAlpha(1)
      if plate.end {
        context.saveGState()
        context.concatenate(matrix)
        for (r, ink, width) in [
          (0.94, light, 0.012), (0.85, shade, 0.025), (0.81, light, 0.012),
          (0.38, shade, 0.04), (0.33, light, 0.018),
        ] {
          context.setStrokeColor(ink)
          context.setLineWidth(width)
          context.strokeEllipse(in: unit.insetBy(dx: 1 - r, dy: 1 - r))
        }
        context.setFillColor(shade)
        context.fillEllipse(in: unit.insetBy(dx: 0.72, dy: 0.72))
        context.restoreGState()
      }
    }
  }

  private static func gradient(_ tones: [UInt]) -> CGGradient? {
    CGGradient(
      colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
      colors: tones.map(color) as CFArray, locations: [0, 0.24, 0.48, 0.63, 0.71, 1])
  }

  private static func color(_ value: UInt) -> CGColor {
    CGColor(
      srgbRed: CGFloat(value >> 16) / 255, green: CGFloat((value >> 8) & 255) / 255,
      blue: CGFloat(value & 255) / 255, alpha: 1)
  }
}

/// Serialize gradients off the main actor. A turn requests only one frame
/// at a time. It never retains a sequence of full-resolution poster images.
actor SessionPrintRenderer {
  static let shared = SessionPrintRenderer()

  enum Size: Sendable { case thumbnail, turning, poster }

  func image(
    for art: SessionPrintArt, finish: SessionPrintArt.Finish, size: Size, rotation: Double = 0
  ) -> CGImage? {
    guard !Task.isCancelled, art.done > 0, rotation.isFinite else { return nil }
    let (width, height): (Int, Int) =
      switch size {
      case .thumbnail: (264, 236)
      case .turning: (498, 435)
      case .poster: (996, 870)
      }
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    art.draw(
      in: context, rect: CGRect(x: 0, y: 0, width: width, height: height), finish: finish,
      rotation: rotation)
    return Task.isCancelled ? nil : context.makeImage()
  }
}
