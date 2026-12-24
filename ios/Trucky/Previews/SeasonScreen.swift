import SwiftUI

/// The monthly battle pass. A preview: nothing can be unlocked or bought yet.
struct SeasonScreen: View {
  /// The battle pass or the challenges. Both show the same, as in the original.
  @State private var tab = 0
  @Environment(\.displayScale) private var displayScale

  var body: some View {
    Screen(title: t(.tabSeason)) {
      SeasonBanner()
      Segmented(options: [t(.battlePass), t(.challenges)], selected: tab) { tab = $0 }
      levelRow
      RewardTrack()
      GradientButton(label: t(.upgradePremium), icon: .crown, gradient: Theme.gradients.amber) {}
    }
  }

  /// Your level and XP.
  private var levelRow: some View {
    let xp = PreviewData.Driver.xp
    let next = PreviewData.Driver.xpForNextLevel
    let badge = RoundedRectangle(cornerRadius: 16, style: .circular)
    return HStack(spacing: 16) {
      MiddleText(displayScale: displayScale) {
        VStack(spacing: 0) {
          Text(t(.levelShort))
            .textStyle(size: 11, weight: .bold, color: Theme.colors.textMuted)
          Text(verbatim: "\(PreviewData.Driver.level)")
            .textStyle(size: 22, weight: .heavy, color: Theme.colors.text)
        }
      }
      .frame(width: 60, height: 60)
      .background(Theme.colors.panel, in: badge)
      .overlay(badge.strokeBorder(Theme.colors.amber, lineWidth: 2))
      .accessibilityElement(children: .combine)

      VStack(alignment: .trailing, spacing: 8) {
        Text(verbatim: "\(grouped(xp)) / \(grouped(next)) XP")
          .textStyle(size: 14, weight: .semibold, color: Theme.colors.text)
          .multilineTextAlignment(.trailing)
        ProgressBar(progress: Double(xp) / Double(next))
      }
      .frame(maxWidth: .infinity)
    }
  }
}
