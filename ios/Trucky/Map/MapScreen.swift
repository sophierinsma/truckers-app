import SwiftUI

/// The map with what lies over it.
struct MapScreen: View {
  let model: MapModel
  let truckStops: TruckStops
  /// The first paint of the original (`previewPaints[0]`), until the garage saves a choice.
  var cabColor = Color(hex: 0x2f6bff)

  var body: some View {
    ZStack(alignment: .bottom) {
      // Only the container's safe area: ignoring the keyboard's too would stretch the map
      // under the tab bar while you type, and MapKit zooms out when it shrinks back.
      MapCanvas(model: model, truck: nil, cabColor: cabColor)
        .ignoresSafeArea(.container)
      banner
      TypingBlur()
        .ignoresSafeArea(.container)
      // Made anew after a drive, so it comes back folded.
      if model.status == .ready && !model.isDriving {
        RoutePanel(model: model, truckStops: truckStops) { model.panelHeight = $0 }
          .aboveKeyboard()
      }
      // Task 10: the drive bar, here, when `model.isDriving`.
    }
    .background(Theme.colors.background.ignoresSafeArea())
    .task { await model.findLocation() }
  }

  /// A card at the bottom of the screen while the location is unknown.
  @ViewBuilder private var banner: some View {
    switch model.status {
    case .loading:
      card {
        ProgressView().tint(Theme.colors.cyan)
        bannerText(.locationLoading)
      }
    case .refused:
      card {
        Text(t(.locationPermissionTitle))
          .textStyle(size: 18, weight: .bold, color: Theme.colors.text)
          .multilineTextAlignment(.leading)
          .padding(.bottom, 4)
        bannerText(.locationPermissionText)
      }
    case .ready:
      EmptyView()
    }
  }

  private func bannerText(_ key: TextKey) -> some View {
    Text(t(key))
      .textStyle(size: 16, color: Theme.colors.text)
      .multilineTextAlignment(.center)
      .padding(.top, 4)
  }

  private func card(@ViewBuilder content: () -> some View) -> some View {
    let shape = RoundedRectangle(cornerRadius: 16, style: .circular)
    return VStack(spacing: 0, content: content)
      // The padding lies inside the border, as in the original.
      .padding(17)
      .frame(maxWidth: .infinity)
      .background(Theme.colors.panel, in: shape)
      .overlay(shape.strokeBorder(Theme.colors.border, lineWidth: 1))
      .padding(.horizontal, 16)
      .padding(.bottom, 48)
  }
}
