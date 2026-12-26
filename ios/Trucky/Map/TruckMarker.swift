import SwiftUI

/// Your own truck on the map, in the middle of a glowing cyan ring: the picture drawn from the
/// 3D model, or until there is one the layered picture in your cab color.
struct TruckMarker: View {
  static let size: CGFloat = 72
  /// The width of the round ring, with the whole truck inside it. The original has a flat
  /// ring under the truck.
  static let ring: CGFloat = 84
  /// Room around the ring for its glow.
  static let glowRoom: CGFloat = 16

  let picture: UIImage?
  let cabColor: Color

  var body: some View {
    ZStack {
      ZStack {
        Circle().fill(Theme.colors.cyan.opacity(0.15))
        Circle().strokeBorder(Theme.colors.cyan, lineWidth: 3)
      }
      .frame(width: Self.ring, height: Self.ring)
      // One glow for the ring and its filling together.
      .compositingGroup()
      .glow(Theme.colors.cyan, opacity: 0.9, radius: 8)
      truck.frame(width: Self.size, height: Self.size)
    }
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
