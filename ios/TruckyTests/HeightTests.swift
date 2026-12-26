import SwiftUI
import Testing
import UIKit
@testable import Trucky

// What lies over the map must not make the screen taller than its room: that pushes the tab
// bar off the screen, and with it the only way to the other tabs.

private let phone = CGSize(width: 393, height: 852)

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { Coordinate(latitude: 52.0894, longitude: 5.11) }
}

private struct Refused: LocationFinder {
  func find() async throws -> Coordinate { throw Down() }
}

/// What lies over the map.
enum Over: CaseIterable { case locationLoading, locationRefused, foldedCard, driveBar, arrived }

@MainActor private func model(_ over: Over) async -> MapModel {
  let http = FakeHTTP { _ in
    json(
      #"{"routes":[{"distance":1,"duration":60,"geometry":{"coordinates":[[5.11,52.0894],[5.11,52.0895]]}}]}"#
    )
  }
  let finder: any LocationFinder = over == .locationRefused ? Refused() : Finder()
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: nil), locationFinder: finder)
  if over != .locationLoading { await map.findLocation() }
  if over == .driveBar || over == .arrived { _ = await map.startRoute() }
  if over == .arrived { map.drive(for: 0.2) }
  return map
}

@MainActor @Suite(.serialized, .timeLimit(.minutes(1))) struct HeightTests {
  @Test(arguments: Over.allCases, [DynamicTypeSize.large, .accessibility5])
  func theMapScreenIsNoTallerThanItsRoom(over: Over, textSize: DynamicTypeSize) async throws {
    let map = await model(over)
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let screen = MapScreen(
      model: map, truckStops: TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil),
      garage: GarageStore(defaults: defaults))
    let room = CGSize(width: 393, height: 700)
    // While loading, the screen may not ask for the location: that would end the state.
    let size = UIHostingController(rootView: screen.dynamicTypeSize(textSize))
      .sizeThatFits(in: room)
    #expect(size.height == room.height)
  }

  @Test(arguments: [Over.foldedCard, .locationRefused])
  func atTheLargestTextTheTabBarStaysOnTheScreen(over: Over) async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let window = try app(await model(over), defaults)
    window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
    defer { window.isHidden = true }
    // The loading screen is gone.
    try await until { spoken(window).contains(t(.tabGarage)) }
    try await Task.sleep(for: .milliseconds(500))
    for tab in Trucky.Tab.allCases where tab != .map {
      let button = try #require(element(t(tab.text), in: window))
      #expect(window.bounds.contains(button.accessibilityFrame), "\(tab) \(button.accessibilityFrame)")
    }
  }
}

/// The first thing with this name that a screen reader finds.
@MainActor func element(_ label: String, in object: NSObject) -> NSObject? {
  if object.accessibilityElementsHidden { return nil }
  if object.isAccessibilityElement { return object.accessibilityLabel == label ? object : nil }
  let count = object.accessibilityElementCount()
  let parts: [NSObject] =
    count != NSNotFound && count > 0
    ? (0..<count).compactMap { object.accessibilityElement(at: $0) as? NSObject }
    : (object as? UIView)?.subviews ?? []
  return parts.lazy.compactMap { element(label, in: $0) }.first
}
