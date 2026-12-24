import SwiftUI

/// A profile picture: your character against a sky, with a thin ring around it.
struct AvatarFrame: View {
  let size: CGFloat
  let radius: CGFloat
  let sky: Sky
  let avatar: String

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
    ZStack {
      // A little bigger than the frame, so the sky always reaches the very edge.
      AvatarBackground(sky: sky)
        .frame(width: size + 4, height: size + 4)
      // The pictures have room around the head built in, so they fill the frame.
      Image(decorative: avatar)
        .resizable()
        .frame(width: size, height: size)
    }
    .frame(width: size, height: size)
    .clipShape(shape)
    // The ring lies on top, so no line of another color shows along the curved edge.
    .overlay { shape.strokeBorder(Theme.colors.glassBorder, lineWidth: 2) }
  }
}
