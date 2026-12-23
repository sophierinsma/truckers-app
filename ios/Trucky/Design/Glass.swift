import SwiftUI

/// A piece of frosted glass: what is behind it shows through, blurred, with a thin light
/// edge and a soft shine at the top. The border takes room, as in the original: the
/// content lies inside it.
struct Glass<Content: View>: View {
  var radius: CGFloat = 999
  /// Another rounding for the top of the glass itself; the edge keeps `radius`.
  var topRadius: CGFloat?
  var borderColor = Theme.colors.glassBorder
  var borderWidth: CGFloat = 1
  var blur: Double = 25
  /// The soft shine, from top to bottom.
  var shine: [Color] = [.white.opacity(0.12), .white.opacity(0.02)]
  @ViewBuilder let content: Content

  var body: some View {
    content
      .padding(borderWidth)
      .background {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        let glass = UnevenRoundedRectangle(
          topLeadingRadius: topRadius ?? radius, bottomLeadingRadius: radius,
          bottomTrailingRadius: radius, topTrailingRadius: topRadius ?? radius, style: .circular)
        ZStack {
          Group {
            BlurView(intensity: blur, cornerRadius: radius, topRadius: topRadius)
            Color(hex: 0x0b1325, opacity: 0.35).clipShape(glass)
            LinearFill(colors: shine).clipShape(glass)
          }
          .padding(borderWidth)
          // The edge lies under the content, as in the original.
          shape.strokeBorder(borderColor, lineWidth: borderWidth)
        }
      }
  }
}

/// The retro sunset glow for the top right corner of a card or panel. A square, so the
/// diagonal fades out exactly at its edges and never looks cut off.
struct SunsetCorner: View {
  var size: CGFloat = 180
  /// The rounding of the corner it lies in.
  var radius = Theme.sizes.cardRadius

  var body: some View {
    LinearFill(
      colors: Theme.sunset.colors, locations: Theme.sunset.locations, start: .bottomLeading,
      end: .topTrailing
    )
    .frame(width: size, height: size)
    .clipShape(.rect(topTrailingRadius: radius, style: .circular))
    .allowsHitTesting(false)
  }
}

/// A card of frosted glass. With `sunset` it gets the sunset glow in its top right corner.
/// The content is as wide as the card and starts at the top left.
struct Card<Content: View>: View {
  var sunset = false
  var padding: CGFloat = 16
  @ViewBuilder let content: Content

  var body: some View {
    Glass(radius: Theme.sizes.cardRadius) {
      VStack(alignment: .leading, spacing: 0) { content }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(padding)
        .background(alignment: .topTrailing) {
          if sunset { SunsetCorner() }
        }
    }
  }
}
