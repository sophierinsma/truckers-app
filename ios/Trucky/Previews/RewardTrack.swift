import SwiftUI

/// The levels on a line, with the free rewards above the premium ones.
struct RewardTrack: View {
  private static let labelWidth: CGFloat = 64

  @Environment(\.displayScale) private var displayScale

  var body: some View {
    Card {
      VStack(spacing: 10) {
        levels
        track(.freeTrack, color: Theme.colors.textMuted, premium: false)
        track(.premiumTrack, color: Theme.colors.amber, premium: true)
      }
    }
  }

  private var levels: some View {
    HStack(spacing: 8) {
      Color.clear.frame(width: Self.labelWidth, height: 0)
      HStack(spacing: 8) {
        ForEach(PreviewData.rewards, id: \.level) { reward in
          dot(reward).frame(maxWidth: .infinity)
        }
      }
      // The thin line the circles sit on.
      .background(Theme.colors.border.frame(height: 2))
    }
  }

  private func dot(_ reward: PreviewData.Reward) -> some View {
    let current = reward.level == PreviewData.Driver.level
    let edge =
      current
      ? Theme.colors.amber : reward.unlocked ? Theme.colors.purple : Theme.colors.border
    return MiddleText(displayScale: displayScale) {
      Text(verbatim: "\(reward.level)")
        .textStyle(
          size: 13, weight: .bold,
          color: current ? Theme.colors.textOnAccent : Theme.colors.text
        )
    }
    .frame(width: 32, height: 32)
    .background(current ? Theme.colors.amber : Theme.colors.panel, in: .circle)
    .overlay(Circle().strokeBorder(edge, lineWidth: 2))
  }

  private func track(_ name: TextKey, color: Color, premium: Bool) -> some View {
    HStack(spacing: 8) {
      Text(t(name))
        .textStyle(size: 12, weight: .bold, color: color)
        .frame(width: Self.labelWidth, alignment: .leading)
      ForEach(PreviewData.rewards, id: \.level) { reward in
        // Nothing of the premium track can be had yet.
        let unlocked = !premium && reward.unlocked
        RewardTile(
          icon: premium ? reward.premium : reward.free, unlocked: unlocked, premium: premium,
          current: reward.level == PreviewData.Driver.level
        )
        .frame(minWidth: 0, maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("\(t(name)), \(t(.level, ["level": reward.level]))")
        // A screen reader calls a reward you do not have dimmed.
        .disabled(!unlocked)
      }
    }
  }
}

/// One reward: its icon, with a check if you have it or a lock if you don't.
private struct RewardTile: View {
  let icon: Icon.Name
  let unlocked: Bool
  let premium: Bool
  let current: Bool

  @Environment(\.displayScale) private var displayScale

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 14, style: .circular)
    // In whole pixels, as the original draws it.
    let border = (1.5 * displayScale).rounded() / displayScale
    let accent = premium ? Theme.colors.amber : Theme.colors.cyan
    Color.clear
      .aspectRatio(1, contentMode: .fit)
      .overlay {
        Icon(icon, size: 28, color: unlocked ? Theme.colors.text : Theme.colors.textMuted)
      }
      .overlay(alignment: .topTrailing) {
        Icon(
          unlocked ? .checkBold : .lock, size: 11,
          color: unlocked ? Theme.colors.textOnAccent : Theme.colors.textMuted
        )
        .frame(width: 18, height: 18)
        .background(unlocked ? Theme.colors.cyan : Theme.colors.panel, in: .circle)
        .padding(6 + border)
      }
      .background(Theme.colors.input, in: shape)
      .overlay(shape.strokeBorder(current ? accent : Theme.colors.border, lineWidth: border))
  }
}
