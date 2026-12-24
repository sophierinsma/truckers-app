import SwiftUI

/// The view from your cabin: a retro sunset over the highway, through the windshield.
struct CabinView: View {
  /// Inside the border: the whole view is 320 high.
  private static let height: CGFloat = 318
  /// 62% of the height, on a whole point, where the original draws it.
  private static let horizon: CGFloat = 197

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Theme.sizes.cardRadius, style: .circular)
    scenery
      .frame(height: Self.height)
      .padding(1)
      // Only the scenery is clipped: a mask around the hint would break its blur.
      .clipShape(shape)
      .accessibilityHidden(true)
      .overlay(alignment: .bottomTrailing) { hint.padding(17) }
      .overlay(shape.strokeBorder(Theme.colors.glassBorder, lineWidth: 1))
  }

  private var scenery: some View {
    ZStack(alignment: .top) {
      LinearFill(
        colors: [
          Color(hex: 0x1a0b3d), Color(hex: 0x5b2a86), Color(hex: 0xff4878), Color(hex: 0xffa046),
        ],
        locations: [0, 0.45, 0.78, 1]
      )
      .frame(height: Self.horizon)
      // The sun, half below the horizon.
      Circle()
        .fill(Color(hex: 0xffcf6b))
        .frame(width: 110, height: 110)
        .glow(Color(hex: 0xff9a4a))
        .offset(y: Self.height / 2)
      // The dark land, with a road that gets wider towards you.
      Color(hex: 0x120a24)
        .overlay(alignment: .top) {
          Road()
            .fill(Color(hex: 0x2a1d45))
            .frame(width: 180, height: 120)
        }
        .padding(.top, Self.horizon)
      // The dashboard, with your bed glowing warm.
      LinearFill(colors: [Color(hex: 0x091224, opacity: 0), Theme.colors.background])
        .frame(height: 130)
        .overlay(alignment: .bottomLeading) {
          Icon(.bedOutline, size: 56, color: Theme.colors.amber)
            .glow(Theme.colors.amber)
            .padding(18)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
  }

  private var hint: some View {
    Glass {
      Text(t(.tapToCustomise))
        .textStyle(size: 13, color: Theme.colors.text)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
  }
}

private struct Road: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: CGPoint(x: rect.midX, y: rect.minY))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
      path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
      path.closeSubpath()
    }
  }
}
