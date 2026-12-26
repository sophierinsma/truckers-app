import SwiftUI
import Testing
import UIKit
@testable import Trucky

// What the whole app may show and do: while driving, and while it loads.

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { Coordinate(latitude: 52.0894, longitude: 5.11) }
}

/// Never answers, so the loading screen stays.
private struct NoAnswer: LocationFinder {
  func find() async throws -> Coordinate {
    try await Task.sleep(for: .seconds(3600))
    throw Down()
  }
}

/// A model whose route goes 12 km due north.
@MainActor private func model(_ finder: some LocationFinder = Finder()) -> MapModel {
  let http = FakeHTTP { _ in
    json(
      #"{"routes":[{"distance":1,"duration":60,"geometry":{"coordinates":[[5.11,52.0894],[5.11,52.2]]}}]}"#
    )
  }
  return MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: nil), locationFinder: finder)
}

/// The whole app in a window, with nothing that reaches a real service.
@MainActor func app(_ map: MapModel, _ defaults: UserDefaults) throws -> UIWindow {
  let picture = UIImage()
  let window = try testWindow(CGSize(width: 393, height: 852))
  window.rootViewController = UIHostingController(
    rootView: RootView(
      parts: (
        map: map, truckStops: TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil),
        garage: GarageStore(defaults: defaults),
        mapTruck: MapTruck { _ in TruckPictures(parked: picture, driving: picture) },
        profile: ProfileStore(defaults: defaults), driving: DriveSettings(defaults: defaults))))
  window.makeKeyAndVisible()
  return window
}

/// What a screen reader finds under this object.
@MainActor func spoken(_ object: NSObject) -> [String] {
  if object.accessibilityElementsHidden { return [] }
  if let view = object as? UIView, view.isHidden { return [] }
  if object.isAccessibilityElement { return [object.accessibilityLabel ?? ""] }
  let count = object.accessibilityElementCount()
  if count != NSNotFound, count > 0 {
    return (0..<count).compactMap { object.accessibilityElement(at: $0) as? NSObject }
      .flatMap(spoken)
  }
  return (object as? UIView)?.subviews.flatMap(spoken) ?? []
}

/// SwiftUI only says what is on screen while something asks, such as a screen reader or a
/// UI test. There is no public way to say that one does.
@MainActor func askForAccessibility(_ on: Bool) throws {
  let library = try #require(dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW))
  let symbol = try #require(dlsym(library, "_AXSSetAutomationEnabled"))
  unsafeBitCast(symbol, to: (@convention(c) (Int32) -> Void).self)(on ? 1 : 0)
}

/// The end is far off, so that a busy Mac does not fail a test.
@MainActor func until(
  _ done: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
) async throws {
  let end = ContinuousClock.now + .seconds(20)
  while !done() && ContinuousClock.now < end { try await Task.sleep(for: .milliseconds(20)) }
  try #require(done(), sourceLocation: sourceLocation)
}

@MainActor @Suite(.serialized, .timeLimit(.minutes(1))) struct SafetyTests {
  @Test func whileDrivingThereIsNoTabBarAndNoPanel() async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let map = model()
    let window = try app(map, defaults)
    defer { window.isHidden = true }
    // The loading screen is gone and the folded card is there.
    try await until { spoken(window).contains(t(.addStops)) }
    try await until { spoken(window).contains(t(.tabGarage)) }

    #expect(await map.startRoute())
    try await until { spoken(window).contains(t(.stopRoute)) }
    // What leaves may take an update to go.
    try await Task.sleep(for: .milliseconds(500))
    let driving = spoken(window)
    // "Map" is what the map itself is called too.
    for tab in Trucky.Tab.allCases where tab != .map { #expect(!driving.contains(t(tab.text))) }
    #expect(!driving.contains(t(.addStops)))

    map.stopRoute()
    try await until { spoken(window).contains(t(.addStops)) }
    #expect(spoken(window).contains(t(.tabGarage)))
  }

  @Test func theKeyboardClosesWhenADriveStarts() async throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let map = model()
    let window = try app(map, defaults)
    defer { window.isHidden = true }
    await map.findLocation()
    // A field of its own: one of the app may go with its screen, which closes the keyboard
    // without the app doing anything.
    let field = UITextField(frame: CGRect(x: 0, y: 100, width: 100, height: 40))
    window.addSubview(field)
    #expect(field.becomeFirstResponder())
    defer { field.resignFirstResponder() }
    try await Task.sleep(for: .milliseconds(200))
    #expect(field.isFirstResponder)

    #expect(await map.startRoute())
    try await until { !field.isFirstResponder }
  }

  @Test func theScreenStaysOnWhileDriving() async throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let map = model()
    UIApplication.shared.isIdleTimerDisabled = false
    defer { UIApplication.shared.isIdleTimerDisabled = false }
    let window = try app(map, defaults)
    defer { window.isHidden = true }
    await map.findLocation()
    try await Task.sleep(for: .milliseconds(200))
    #expect(!UIApplication.shared.isIdleTimerDisabled)

    #expect(await map.startRoute())
    try await until { UIApplication.shared.isIdleTimerDisabled }
    map.stopRoute()
    try await until { !UIApplication.shared.isIdleTimerDisabled }
  }

  @Test func theLoadingScreenHidesWhatLiesUnderIt() async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let window = try app(model(NoAnswer()), defaults)
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.loading)) }
    // Under it lie the map with its card for the location, and the tab bar.
    for tab in Trucky.Tab.allCases { #expect(!spoken(window).contains(t(tab.text)), "\(tab)") }
    #expect(!spoken(window).contains(t(.locationLoading)))
    // After six seconds it gives up waiting, and then all of it is there.
    try await until { spoken(window).contains(t(.tabGarage)) }
    #expect(spoken(window).contains(t(.locationLoading)))
  }

  // Written as one hiding rule around the whole app, the loading screen's "not hidden any
  // more" also brought back what the tabs and the settings hide.
  @Test(arguments: [Trucky.Tab.garage, .season, .profile])
  func anotherTabHidesTheMapFromScreenReaders(tab: Trucky.Tab) async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let window = try app(model(), defaults)
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.addStops)) }

    #expect(try #require(element(t(tab.text), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.preview)) }
    try await until { !spoken(window).contains(t(.addStops)) }
    #expect(spoken(window).contains(t(.tabCabin)))
  }

  @Test func openSettingsHideTheProfileFromScreenReaders() async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let window = try app(model(), defaults)
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.addStops)) }

    #expect(try #require(element(t(.tabProfile), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.settings)) }
    #expect(try #require(element(t(.settings), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.save)) }
    try await until { !spoken(window).contains(t(.driverProfile)) }
    #expect(!spoken(window).contains(t(.addStops)))
  }
}
