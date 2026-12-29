#if DEBUG || FORMA_WIDGET_EXTENSION
  import SwiftUI
  import WidgetKit

  /// Both extensions receive only aggregate set counts. Never infer exercise boundaries
  /// or completion order from the position of the next set.
  struct WidgetSetMarks: View {
    @Environment(\.redactionReasons) private var redaction
    let completed: Int
    let total: Int
    let accent: Color
    let pending: Color

    var body: some View {
      if total > 0, (0...total).contains(completed), !redaction.contains(.privacy) {
        GeometryReader { proxy in
          // Reserve 4 pt per mark and 2 pt per gap. A single bar keeps very large
          // imported workouts bounded without implying that a tick represents a set.
          if total <= 24, proxy.size.width >= CGFloat(total * 6 - 2) {
            HStack(spacing: 2) {
              ForEach(0..<total, id: \.self) { index in
                let mark = RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                if index < completed {
                  mark.fill(accent).widgetAccentable()
                } else {
                  mark.strokeBorder(pending, lineWidth: 1)
                }
              }
            }
            .frame(maxWidth: CGFloat(total * 20))
          } else {
            let bar = RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            ZStack(alignment: .leading) {
              bar.strokeBorder(pending, lineWidth: 1)
              bar.fill(accent)
                .frame(width: proxy.size.width * CGFloat(completed) / CGFloat(total))
                .widgetAccentable()
            }
          }
        }
        .frame(height: 8)
        // The adjoining text speaks the exact count, including when only a bar fits.
        .accessibilityHidden(true)
      }
    }
  }
#endif
