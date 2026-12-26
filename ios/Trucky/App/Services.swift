import Foundation

/// What the services of the app are built on: the real world, or the answers for the captures.
struct Services {
  var http: any HTTP
  var geocoder: any Geocoder
  var suggester: any PlaceSuggester
  /// Our own route server, if there is one.
  var server: OwnServer?

  static func locationFinder() -> any LocationFinder {
    #if DEBUG
      return locationFinder(for: .current)
    #else
      return DeviceLocationFinder()
    #endif
  }

  @MainActor static func forApp() -> Services {
    #if DEBUG
      if let fake = capture(.current) { return fake }
    #endif
    return Services(
      http: WebHTTP(), geocoder: AppleGeocoder(), suggester: AppleSuggester(),
      server: Bundle.main.routingServer)
  }
}
