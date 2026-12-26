import SwiftUI

/// The frame of the app: the screens on top, the tab bar at the bottom, and the loading
/// screen over everything until the map is ready.
struct RootView: View {
  /// If finding your location takes very long, the loading screen does not stay forever.
  private static let longestLoading = 6.0

  @State private var tab = Tab.map
  typealias Parts = (
    map: MapModel, truckStops: TruckStops, garage: GarageStore, mapTruck: MapTruck,
    profile: ProfileStore, driving: DriveSettings
  )
  /// Made once, and it lives as long as the app, so the route is kept. This struct is made
  /// again and again.
  private static let shared = makeParts()
  private let parts: Parts
  var map: MapModel { parts.map }
  @State private var tookTooLong = false
  @State private var loading = true

  /// The tests give stand-ins for the services.
  init(parts: Parts? = nil) {
    self.parts = parts ?? Self.shared
  }

  var body: some View {
    ZStack {
      GeometryReader { screen in
        VStack(spacing: 0) {
          ZStack {
            // The map always stays alive, so the route is kept when you switch tabs.
            MapScreen(
              model: map, truckStops: parts.truckStops, garage: parts.garage,
              truckPictures: parts.mapTruck.pictures
            )
              .environment(\.bottomSafeArea, screen.safeAreaInsets.bottom)
              // A screen reader must not find what lies under another tab or under the
              // loading screen. Not once around all of this: a `false` outside undoes a
              // `true` inside.
              .accessibilityHidden(loading || tab != .map)
            tabScreen
          }
          // While driving only the map is shown: no tab bar (safety first).
          if !map.isDriving {
            TabBar(
              active: tab, width: screen.size.width, bottomInset: screen.safeAreaInsets.bottom
            ) { tab = $0 }
            .accessibilityHidden(loading)
          }
        }
        .ignoresSafeArea(edges: .bottom)
        .environment(
          \.windowHeight,
          screen.size.height + screen.safeAreaInsets.top + screen.safeAreaInsets.bottom)
      }
      if loading {
        LoadingScreen(ready: map.status != .loading || tookTooLong) {
          loading = false
          // Only now: the first drawing stops the main thread long enough to see the
          // loading screen's bar stand still.
          parts.mapTruck.update(parts.garage.saved.look)
        }
      }
    }
    .background(Theme.colors.background.ignoresSafeArea())
    // The truck on the map is drawn again after every save.
    .onChange(of: parts.garage.saves) {
      parts.mapTruck.update(parts.garage.saved.look)
    }
    .onChange(of: map.isDriving) { tab = tab.after(driving: map.isDriving) }
    // The keyboard moves nothing, as in the original: what must move does so itself.
    .ignoresSafeArea(.keyboard)
    .task {
      try? await Task.sleep(for: .seconds(Self.longestLoading))
      tookTooLong = true
    }
  }

  private static func makeParts() -> Parts {
    let services = Services.forApp()
    let driving = DriveSettings(defaults: .standard)
    let map = MapModel(
      search: PlaceSearch(
        http: services.http, geocoder: services.geocoder, suggester: services.suggester),
      router: Router(http: services.http, server: services.server),
      locationFinder: Services.locationFinder(), settings: driving)
    return (
      map, TruckStops(http: services.http, server: services.server),
      GarageStore(defaults: .standard), MapTruck.onThePhone(), ProfileStore(defaults: .standard),
      driving)
  }

  /// The other tabs lie on top of the map.
  @ViewBuilder private var tabScreen: some View {
    switch tab {
    case .map: EmptyView()
    case .garage: GarageScreen(store: parts.garage)
    case .cabin: CabinScreen()
    case .season: SeasonScreen()
    case .profile: ProfileScreen(store: parts.profile, driving: parts.driving)
    }
  }
}
