import SwiftUI

/// Keep help inline so widget links can still reveal the sharing switch in You.
struct TrainingGuide: View {
  var body: some View {
    DisclosureGroup {
      step(
        1, "Session Cut",
        "In Today, swipe the photo or tap the arrows to choose a routine. Open Session Cut. Set the minutes you have, select unavailable equipment and pin movements to keep all their sets."
      )
      step(
        2, "Start and log",
        "Review the changes and tap Start workout. Your saved routine stays the same. Enter your results, mark each set complete and tap Finish workout on your iPhone."
      )
      step(
        3, "Session Replay",
        "In Progress, open Session Replay to see completed and unfinished sets by movement. Repeat a movement to compare it with last time."
      )
      step(
        4, "Session Print",
        "Open your saved workout and tap Session Print. Choose a finish and preview an image of your set totals before sharing."
      )
      VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
        Label("With Apple Watch", systemImage: "applewatch")
          .font(.headline).accessibilityAddTraits(.isHeader)
        Text(
          "On your iPhone, choose “Open FORMA on Apple Watch” and review what gets saved. If you agree, tap “Allow and open Watch” and press Start on the Watch. While connected, you can complete sets and skip rest from your wrist."
        )
        .font(.subheadline).foregroundStyle(FormaTheme.secondary)
      }
      .fixedSize(horizontal: false, vertical: true)
      .padding(.vertical, FormaSpacing.xxs)
    } label: {
      Text("Training guide")
    }
    .accessibilityIdentifier("training-guide")
  }

  private func step(_ number: Int, _ title: LocalizedStringKey, _ detail: LocalizedStringKey)
    -> some View
  {
    VStack(alignment: .leading, spacing: FormaSpacing.xxs) {
      HStack(alignment: .firstTextBaseline, spacing: FormaSpacing.xs) {
        Text("\(number)").font(FormaFont.numeral(.subheadline))
          .foregroundStyle(FormaTheme.accent)
        Text(title).font(.headline)
      }
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      Text(detail).font(.subheadline).foregroundStyle(FormaTheme.secondary)
    }
    .fixedSize(horizontal: false, vertical: true)
    .padding(.vertical, FormaSpacing.xxs)
  }
}
