import SwiftUI
import Testing
@testable import Trucky

// A part that asks for more than the screen has, if only a third of a point, widens the
// whole app: all of it shares one stack, with the map under the other tabs.

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { Coordinate(latitude: 52.0894, longitude: 5.11) }
}

private let screen = CGSize(width: 393, height: 759)

@MainActor private func width(of view: some View, _ textSize: DynamicTypeSize) -> CGFloat {
  UIHostingController(rootView: view.dynamicTypeSize(textSize)).sizeThatFits(in: screen).width
}

private func texts(_ language: String) throws -> Bundle {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  return try #require(Bundle(path: path))
}

@MainActor struct WidthTests {
  @Test(arguments: ["en", "nl", "de", "fr"], [DynamicTypeSize.large, .xxLarge])
  func theGarageIsExactlyAsWideAsTheScreen(language: String, textSize: DynamicTypeSize) throws {
    let store = GarageStore(defaults: try #require(UserDefaults(suiteName: "garage-never-written")))
    try Texts.$bundle.withValue(texts(language)) {
      for category in GarageScreen.Category.allCases {
        let garage = GarageScreen(store: store, category: category)
        #expect(width(of: garage, textSize) == screen.width, "\(category)")
      }
    }
  }

  // The map stays under the other tabs, with its folded card.
  @Test(arguments: ["en", "nl", "de", "fr"], [DynamicTypeSize.large, .xxLarge])
  func theMapUnderTheTabsIsExactlyAsWideAsTheScreen(language: String, textSize: DynamicTypeSize)
    async throws
  {
    let http = FakeHTTP { _ in json("{}") }
    let map = MapModel(
      search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
      router: Router(http: http, server: nil), locationFinder: Finder())
    // Without a location there is no card.
    await map.findLocation()
    let store = GarageStore(defaults: try #require(UserDefaults(suiteName: "garage-never-written")))
    try Texts.$bundle.withValue(texts(language)) {
      let screen = MapScreen(
        model: map, truckStops: TruckStops(http: http, server: nil), garage: store)
      #expect(width(of: screen, textSize) == 393)
    }
  }
}
