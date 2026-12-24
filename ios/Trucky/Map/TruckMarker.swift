import SwiftUI

/// Your own truck on the map, standing on a glowing cyan ring: the picture drawn from the
/// 3D model, or until there is one the layered picture in your cab color.
struct TruckMarker: View {
  static let size: CGFloat = 72
  /// The flat ellipse under the truck: 80% by 32% of the size, 4 from the bottom, on
  /// whole pixels as the original lays it out (at 3 per point).
  static let ring = CGRect(x: 22.0 / 3, y: 45, width: 172.0 / 3, height: 23)
  /// Room around the picture for the glow of the ring.
  static let glowRoom: CGFloat = 16

  let picture: UIImage?
  let cabColor: Color

  var body: some View {
    ZStack(alignment: .topLeading) {
      ZStack {
        Capsule(style: .circular).fill(Theme.colors.cyan.opacity(0.15))
        Capsule(style: .circular).strokeBorder(Theme.colors.cyan, lineWidth: 3)
      }
      .frame(width: Self.ring.width, height: Self.ring.height)
      // One glow for the ring and its filling together.
      .compositingGroup()
      .glow(Theme.colors.cyan, opacity: 0.9, radius: 8)
      .offset(x: Self.ring.minX, y: Self.ring.minY)
      truck.frame(width: Self.size, height: Self.size)
    }
    .frame(width: Self.size, height: Self.size, alignment: .topLeading)
    .padding(Self.glowRoom)
  }

  @ViewBuilder private var truck: some View {
    if let picture {
      Image(uiImage: picture).resizable().scaledToFill()
    } else {
      // The whole truck with white paint, the cab in your color, and the light and
      // shadows laid over that color. Made from the model: after an update of the model,
      // make them again as TruckyTests/TruckLayerTests.swift says.
      ZStack {
        Image(.truckBase).resizable()
        Image(.truckCab).renderingMode(.template).resizable().foregroundStyle(cabColor)
        Image(.truckShade).resizable()
      }
    }
  }
}

/// A pin or the truck drawn once, sharp on this screen.
@MainActor func markerPicture(
  _ view: some View, textSize: DynamicTypeSize, displayScale: CGFloat
) -> UIImage? {
  let renderer = ImageRenderer(
    content:
      view
      .environment(\.dynamicTypeSize, textSize)
      .environment(\.displayScale, displayScale))
  renderer.scale = displayScale
  return renderer.uiImage
}
