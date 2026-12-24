import SwiftUI

/// The sky behind your character. It takes the room it gets.
struct AvatarBackground: View {
  let sky: Sky
  @Environment(\.displayScale) private var displayScale

  var body: some View {
    GeometryReader { picture in
      ZStack(alignment: .topLeading) {
        LinearFill(colors: sky.colors.map { Color(hex: $0) })
        ForEach(Array(sky.marks.enumerated()), id: \.offset) { _, mark in
          let frame = mark.frame(in: picture.size, scale: displayScale)
          RoundedRectangle(cornerRadius: mark.corner, style: .circular)
            .fill(Color(hex: mark.color, opacity: mark.opacity))
            .frame(width: frame.width, height: frame.height)
            .rotationEffect(.degrees(mark.turned))
            .glow(Color(hex: mark.glow ?? 0), opacity: mark.glow == nil ? 0 : 1, radius: 12)
            .offset(x: frame.minX, y: frame.minY)
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
