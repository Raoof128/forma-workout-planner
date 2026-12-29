import SwiftUI

/// A single path for the knurling on the plate. Every third cut is deeper,
/// and the three widest indices echo the three facets of the FORMA mark.
private struct PlateEngraving: Shape {
  func path(in rect: CGRect) -> Path {
    let radius = min(rect.width, rect.height) / 2
    guard radius > 0 else { return Path() }
    let centre = CGAffineTransform(translationX: rect.midX, y: rect.midY)
    var path = Path()
    for index in 0..<36 {
      let major = index.isMultiple(of: 3)
      let width = radius * (index.isMultiple(of: 12) ? 0.095 : major ? 0.056 : 0.032)
      let depth = radius * (major ? 0.12 : 0.067)
      let notch = CGRect(x: -width / 2, y: -radius * 0.89, width: width, height: depth)
      path.addRect(notch, transform: centre.rotated(by: CGFloat(index) * .pi / 18))
    }
    return path
  }
}

/// Both states share the same plate. Only its rim turns, leaving the glyph
/// upright and the neighbouring text in place throughout the animation.
private struct EngravedPlate: View {
  @Environment(\.colorSchemeContrast) private var contrast
  let aligned: Bool

  var body: some View {
    ZStack {
      Circle().fill(FormaTheme.ink)
      Circle().strokeBorder(FormaTheme.accent, lineWidth: contrast == .increased ? 2 : 1)
      PlateEngraving()
        .fill(FormaTheme.lime.opacity(contrast == .increased ? 1 : 0.76))
        .rotationEffect(.degrees(aligned ? 0 : -24))
        .formaAnimation(FormaMotion.navigation, value: aligned)
    }
  }
}

/// Assemble once while the store opens. The ink plate and a faint impression
/// of the final mark are visible even on a very short launch.
struct FormaLoadingMark: View {
  @Environment(\.formaMotion) private var level
  @State private var assembled = false

  var body: some View {
    let aligned = assembled || !level.allowsSpatialMotion
    ZStack {
      EngravedPlate(aligned: aligned)
      Circle().stroke(FormaTheme.lime.opacity(0.48), lineWidth: 1).scaleEffect(0.72)
      ZStack {
        FormaMark().fill(FormaTheme.lime.opacity(0.2))
        ForEach(0..<FormaMark.facetCount, id: \.self) { facet in
          // Travel along the stem's 1:4 slope. The crossbars arrive from
          // the opposite direction, then register exactly on the impression.
          let travel: CGFloat = aligned ? 0 : (facet == 0 ? 12 : -8)
          FormaMark(facet: facet).fill(FormaTheme.lime)
            .offset(x: -travel / 4, y: travel)
            .opacity(aligned ? 1 : 0)
            .formaAnimation(
              FormaMotion.reveal.delay(Double(facet) * FormaMotion.stagger), value: aligned)
        }
      }
      .scaleEffect(0.63)
      .clipShape(Circle().scale(0.7))
    }
    .aspectRatio(1, contentMode: .fit)
    .opacity(assembled || level != .minimal ? 1 : 0)
    .formaAnimation(FormaMotion.fade, value: assembled)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear { assembled = true }
  }
}

/// The saved receipt reverses the colours of the centre. The rim closes once
/// around it. Only the receipt's appearance triggers the success haptic.
struct CompletionSeal: View {
  @Environment(\.formaMotion) private var level
  @Environment(AppModel.self) private var model
  @ScaledMetric(relativeTo: .largeTitle) private var size = 72.0
  @State private var sealed = false

  var body: some View {
    // Keep all geometry at its final value for Minimal and Off. Trimming a
    // ring is movement too, so only the whole seal's opacity changes on Minimal.
    let aligned = sealed || !level.allowsSpatialMotion
    ZStack {
      EngravedPlate(aligned: aligned)
      Circle()
        .trim(from: 0, to: aligned ? 1 : 0)
        .stroke(FormaTheme.lime, style: StrokeStyle(lineWidth: size * 0.02, lineCap: .round))
        .rotationEffect(.degrees(-90))
        .scaleEffect(0.94)
        .formaAnimation(FormaMotion.navigation, value: aligned)
      Circle().fill(FormaTheme.lime)
        .scaleEffect(aligned ? 0.72 : 0.5)
      FormaMark().fill(FormaTheme.ink)
        .scaleEffect(aligned ? 0.61 : 0.4)
    }
    .frame(width: size, height: size)
    .scaleEffect(aligned ? 1 : 0.84)
    .opacity(sealed || level == .off ? 1 : 0)
    .formaAnimation(FormaMotion.emphasis, value: sealed)
    .sensoryFeedback(.success, trigger: sealed) { _, new in new && model.hapticsEnabled }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear { sealed = true }
  }
}
