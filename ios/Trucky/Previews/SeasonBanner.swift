import SwiftUI

/// The banner of the season: dark navy with a soft sunset on the right.
struct SeasonBanner: View {
  var body: some View {
    // Its border too, as in the original.
    let shape = RoundedRectangle(cornerRadius: 20, style: .circular)
    VStack(alignment: .leading, spacing: 0) {
      Text(t(.season, ["number": PreviewData.Season.number]))
        .textStyle(size: 32, weight: .heavy, italic: true, color: Theme.colors.text)
      Text(t(.seasonTheme))
        .textStyle(size: 17, weight: .semibold, color: Theme.colors.text)
        .opacity(0.9)
    }
    .padding(20)
    // At least 150 high, with the border.
    .frame(maxWidth: .infinity, minHeight: 148, alignment: .bottomLeading)
    .overlay(alignment: .topTrailing) {
      Icon(.truckFastOutline, size: 96, color: .white.opacity(0.12))
        .padding(.trailing, 16)
        .padding(.top, 34)
    }
    .overlay(alignment: .topTrailing) { daysLeft.padding(14) }
    .padding(1)
    // Only the gradients are clipped: a mask around the glass would break its blur.
    .background {
      ZStack {
        LinearFill(
          colors: [Color(hex: 0x24164a), Color(hex: 0x121a33)], start: .topLeading,
          end: .bottomTrailing)
        LinearFill(
          colors: [
            Color(hex: 0xff4878, opacity: 0), Color(hex: 0xff4878, opacity: 0.35),
            Color(hex: 0xffa046, opacity: 0.5),
          ],
          start: UnitPoint(x: 0.3, y: 0.2), end: .bottomTrailing)
      }
      .padding(1)
      .clipShape(shape)
    }
    // Over the gradients, which reach under it in the corners.
    .overlay(shape.strokeBorder(Theme.colors.glassBorder, lineWidth: 1))
  }

  private var daysLeft: some View {
    Glass {
      HStack(spacing: 4) {
        Icon(.clockOutline, size: 14, color: Theme.colors.text)
        Text(t(.daysLeft, ["days": PreviewData.Season.daysLeft]))
          .textStyle(size: 12, color: Theme.colors.text)
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
    }
  }
}
