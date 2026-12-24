import SwiftUI

extension TruckLook {
  /// The look before anything was ever saved (the defaults of garage.ts).
  static let unsaved = TruckLook(
    cab: 0x2f6bff, metallic: true, livery: .none, liveryColor: 0xff2a6d, accessories: [],
    lights: 0xffc985, rims: .steel, tires: .standard)
}

/// The garage picture with the truck, over the whole width of a screen, fading into the
/// background at the top and bottom.
struct Showroom: View {
  private static let height: CGFloat = 350

  let look: TruckLook

  var body: some View {
    let clear = Color(hex: 0x091224, opacity: 0)
    LiveTruck(look: look)
      .overlay(alignment: .top) {
        LinearFill(colors: [Theme.colors.background, clear])
          .frame(height: Self.height * 0.22)
          .allowsHitTesting(false)
      }
      .overlay(alignment: .bottom) {
        LinearFill(colors: [clear, Theme.colors.background])
          .frame(height: Self.height * 0.12)
          .allowsHitTesting(false)
      }
      .frame(height: Self.height)
      // Past the padding of the screen's content.
      .padding(.horizontal, -16)
      .padding(.top, -16)
  }
}
