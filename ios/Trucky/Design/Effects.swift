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

/// A linear gradient drawn as the original draws it (expo-linear-gradient uses Core
/// Graphics): SwiftUI mixes see-through colors differently.
struct LinearFill: View {
  let colors: [Color]
  var locations: [CGFloat]?
  var start = UnitPoint.top
  var end = UnitPoint.bottom

  var body: some View {
    Canvas { context, size in
      let environment = context.environment
      let cgColors = colors.map { $0.resolve(in: environment).cgColor }
      let stops =
        locations ?? colors.indices.map { CGFloat($0) / CGFloat(max(colors.count - 1, 1)) }
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: cgColors as CFArray,
          locations: stops)
      else { return }
      context.withCGContext { drawing in
        drawing.drawLinearGradient(
          gradient,
          start: CGPoint(x: start.x * size.width, y: start.y * size.height),
          end: CGPoint(x: end.x * size.width, y: end.y * size.height),
          options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
      }
    }
  }
}
