import SwiftUI

// What the garage tiles show: a small wheel and a small swatch of the livery.

/// A small wheel seen from the side: the tire, the line on it and the rim.
struct WheelPreview: View {
  let rim: UInt32
  let line: UInt32
  var glows = false

  var body: some View {
    ZStack {
      Circle().fill(Color(hex: 0x141414))
      Circle()
        .strokeBorder(Color(hex: line), lineWidth: 2)
        .frame(width: 30, height: 30)
        // 3 up: the original names no offset here, and then iOS uses this one.
        .shadow(color: Color(hex: line).opacity(glows ? 1 : 0), radius: 4, y: -3)
      Circle()
        .fill(Color(hex: rim))
        .frame(width: 22, height: 22)
      Circle()
        .fill(.black.opacity(0.35))
        .frame(width: 7, height: 7)
    }
    .frame(width: 38, height: 38)
  }
}

/// A small swatch of the cab paint with the pattern on it.
struct LiveryPreview: View {
  /// The round patches of the blotches: left, top, size.
  private static let blotches: [(CGFloat, CGFloat, CGFloat)] = [
    (4, 3, 14), (24, 8, 18), (8, 21, 11), (36, 26, 10),
  ]
  private static let size = CGSize(width: 48, height: 36)

  let livery: TruckLook.Livery
  let paint: UInt32
  let color: UInt32

  @Environment(\.displayScale) private var displayScale

  var body: some View {
    // The edge is one pixel. The pattern lies inside it, as in the original.
    let edge = 1 / displayScale
    let shape = RoundedRectangle(cornerRadius: 4, style: .circular)
    let fill = Color(hex: color)
    ZStack(alignment: .topLeading) {
      switch livery {
      case .none:
        EmptyView()
      case .stripes:
        stripe(top: 14, height: 7, edge: edge)
        stripe(top: 24, height: 2, edge: edge)
      case .flames:
        Icon(.fire, size: 30, color: fill)
          .rotationEffect(.degrees(90))
          .offset(x: -2, y: 3)
      case .blotches:
        ForEach(Self.blotches.indices, id: \.self) { index in
          let (left, top, size) = Self.blotches[index]
          Circle()
            .fill(fill)
            .frame(width: size, height: size)
            .offset(x: left, y: top)
        }
      }
    }
    .frame(
      width: Self.size.width - 2 * edge, height: Self.size.height - 2 * edge, alignment: .topLeading
    )
    .padding(edge)
    .background(Color(hex: paint))
    .clipShape(shape)
    .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: edge))
  }

  /// A stripe that rises a bit towards the back, like on the truck.
  private func stripe(top: CGFloat, height: CGFloat, edge: CGFloat) -> some View {
    Color(hex: color)
      // 6 past both sides.
      .frame(width: Self.size.width - 2 * edge + 12, height: height)
      .rotationEffect(.degrees(-12))
      .offset(x: -6, y: top)
  }
}
