import SwiftUI

/// The map with what lies over it.
struct MapScreen: View {
  let model: MapModel
  let truckStops: TruckStops
  let garage: GarageStore
  /// The truck on the map as drawn from the 3D model, or nil while there are none.
  var truckPictures: TruckPictures?
  @Environment(\.scenePhase) private var scenePhase

  /// The cab color of the layered picture that stands in until then.
  private var cabColor: Color { Color(hex: garage.saved.look.cab) }

  var body: some View {
    ZStack(alignment: .bottom) {
      // Only the container's safe area: ignoring the keyboard's too would stretch the map
      // under the tab bar while you type, and MapKit zooms out when it shrinks back.
      MapCanvas(model: model, truck: truckPictures, cabColor: cabColor)
        .ignoresSafeArea(.container)
      banner
      TypingBlur()
        .ignoresSafeArea(.container)
      // Made anew after a drive, so it comes back folded.
      if model.status == .ready && !model.isDriving {
        RoutePanel(model: model, truckStops: truckStops) { model.panelHeight = $0 }
          .aboveKeyboard()
      }
      if model.isDriving {
        DriveSigns(model: model)
        DriveNumbers(model: model)
      }
    }
    // Never taller than its room, whatever lies over the map: what is higher hangs out at
    // the top, as in the original, and does not push the tab bar off the screen.
    .frame(minHeight: 0, maxHeight: .infinity, alignment: .bottom)
    .background(Theme.colors.background.ignoresSafeArea())
    .task { await model.findLocation() }
    // Back from Settings, where you may have allowed it. Not a `.task(id:)`: the question for
    // permission takes the app out of `.active` too, and would be broken off.
    .onChange(of: scenePhase) {
      if scenePhase == .active { Task { await model.findLocation() } }
    }
    .task(id: model.isDriving) { if model.isDriving { await model.runDrive() } }
    .task(id: model.isDriving) { if model.isDriving { await model.runPhone() } }
    // Nobody touches the screen while driving, and a locked phone stops the drive.
    .onChange(of: model.isDriving) { UIApplication.shared.isIdleTimerDisabled = model.isDriving }
    // A keyboard that is open at the start of a drive must go.
    .onChange(of: model.isDriving) { if model.isDriving { closeKeyboard() } }
  }

  /// On its own, so that only this is made again when the truck moves, at every refresh of
  /// the screen.
  private struct DriveNumbers: View {
    let model: MapModel

    var body: some View {
      DriveBar(
        remainingKm: model.remainingKm, remainingMin: model.remainingMin,
        arrived: model.hasArrived, onStop: model.stopRoute
      )
      .onGeometryChange(for: CGFloat.self, of: \.size.height) { model.driveBarHeight = $0 }
    }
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
