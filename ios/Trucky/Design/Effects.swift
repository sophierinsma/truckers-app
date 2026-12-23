import SwiftUI

private struct Skew: GeometryEffect {
  let degrees: Double

  func effectValue(size: CGSize) -> ProjectionTransform {
    let slant = tan(degrees * .pi / 180)
    // Like `skewX` of the original: around the middle.
    return ProjectionTransform(
      CGAffineTransform(a: 1, b: 0, c: slant, d: 1, tx: -slant * size.height / 2, ty: 0))
  }
}

extension View {
  /// A soft neon glow. The values are `shadowOpacity` and `shadowRadius` of the original:
  /// SwiftUI's radius gives the same glow as that of a `CALayer` (measured, not assumed).
  func glow(_ color: Color, opacity: Double = 0.9, radius: CGFloat = 10) -> some View {
    shadow(color: color.opacity(opacity), radius: radius)
  }

  func skewed(degrees: Double) -> some View {
    modifier(Skew(degrees: degrees))
  }
}

/// A linear gradient drawn as the original draws it (expo-linear-gradient): into a picture
/// with Core Graphics. SwiftUI's own gradients, and Core Graphics straight into a `Canvas`,
/// mix see-through colors differently.
struct LinearFill: View {
  let colors: [Color]
  var locations: [CGFloat]?
  var start = UnitPoint.top
  var end = UnitPoint.bottom

  var body: some View {
    Canvas { context, size in
      guard size.width > 0, size.height > 0 else { return }
      let cgColors = colors.map { $0.resolve(in: context.environment).cgColor }
      let stops =
        locations ?? colors.indices.map { CGFloat($0) / CGFloat(max(colors.count - 1, 1)) }
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cgColors as CFArray,
          locations: stops)
      else { return }
      let format = UIGraphicsImageRendererFormat()
      format.scale = context.environment.displayScale
      // All colors are sRGB: a wider range would take twice the memory.
      format.preferredRange = .standard
      let picture = UIGraphicsImageRenderer(size: size, format: format).image { drawing in
        drawing.cgContext.drawLinearGradient(
          gradient,
          start: CGPoint(x: start.x * size.width, y: start.y * size.height),
          end: CGPoint(x: end.x * size.width, y: end.y * size.height),
          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
      }
      context.draw(Image(uiImage: picture), in: CGRect(origin: .zero, size: size))
    }
  }
}
