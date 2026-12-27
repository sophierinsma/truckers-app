import SwiftUI
import Testing
import UIKit
@testable import Trucky

// A truck cannot turn round on the road. Our server lets the route end before a dead end, and says so.

private let home = Coordinate(latitude: 52.0894, longitude: 5.11)
private let server = OwnServer(url: URL(string: "http://route.test")!)

private func place(_ id: String, north km: Double) -> Place {
  Place(
    id: id, name: "\(id) street",
    coordinate: Coordinate(latitude: home.latitude + km / 111.195, longitude: home.longitude),
    kind: .stop)
}

private struct Asked: Decodable, Equatable {
  struct Location: Decodable, Equatable {
    var lat: Double
    var into_dead_end: Bool?
  }
  var locations: [Location]
}

private func asked(_ request: URLRequest) throws -> Asked {
  try JSONDecoder().decode(Asked.self, from: request.httpBody ?? Data())
}

/// Every place but the first is in a dead end: the route ends 0.5 km south of it, unless the driver
/// may go in.
@Sendable private func deadEnds(_ request: URLRequest) throws -> Data {
  guard request.url?.host() == "route.test" else { throw Down() }
  let places = try asked(request).locations
  let ends = places.enumerated().map { index, place in
    index == 0 || place.into_dead_end == true ? place.lat : place.lat - 0.5 / 111.195
  }
  let short = places.indices.dropFirst().filter { places[$0].into_dead_end != true }
    .map { #"{"location":\#($0),"metres":500,"why":"dead_end"}"# }
  return answer(ends, short: "[\(short.joined(separator: ","))]")
}

/// Due north past these latitudes, with a leg to each.
private func answer(_ latitudes: [Double], short: String) -> Data {
  let legs = latitudes.dropFirst().map { _ in
    #"{"annotation":{"maxspeed":[{"speed":80}]},"steps":[]}"#
  }
  return json(
    """
    {"routes":[{"distance":1,"duration":600,"geometry":"\(line(latitudes))",
    "legs":[\(legs.joined(separator: ","))]}],"short_stops":\(short)}
    """)
}

/// In the format with 6 decimals, all at the longitude of home.
private func line(_ latitudes: [Double]) -> String {
  var text = ""
  func add(_ value: Int) {
    var rest = value < 0 ? ~(value << 1) : value << 1
    while rest >= 0x20 {
      text.unicodeScalars.append(UnicodeScalar(UInt8((0x20 | (rest & 0x1f)) + 63)))
      rest >>= 5
    }
    text.unicodeScalars.append(UnicodeScalar(UInt8(rest + 63)))
  }
  var last = 0
  for (index, latitude) in latitudes.enumerated() {
    let now = Int((latitude * 1e6).rounded())
    add(now - last)
    add(index == 0 ? Int((home.longitude * 1e6).rounded()) : 0)
    last = now
  }
  return text.replacingOccurrences(of: "\\", with: "\\\\")
}

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { home }
}

@MainActor private func planned(_ http: FakeHTTP, _ places: Place...) async -> MapModel {
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: server), locationFinder: Finder())
  await map.findLocation()
  for place in places.dropLast() { map.addBreak(place) }
  places.last.map(map.chooseDestination)
  return map
}

// MARK: - The question and the answer

@Test func theServerHearsWhereTheDriverMayGoIn() async throws {
  let http = FakeHTTP(deadEnds)
  let points = [home, place("a", north: 2).coordinate, place("b", north: 4).coordinate]
  _ = try await Router(http: http, server: server).route(through: points, intoDeadEnds: [1])
  let request = try #require(await http.requests.first)
  #expect(try asked(request).locations.map(\.into_dead_end) == [nil, nil, true])
}

@Test func theRouteKnowsWhichPlacesItDoesNotReach() async throws {
  let points = [home, place("a", north: 2).coordinate, place("b", north: 4).coordinate]
  func read(_ short: String) async throws -> [ShortStop] {
    let http = FakeHTTP { _ in answer(points.map(\.latitude), short: short) }
    return try await Router(http: http, server: server).route(through: points).shortStops
  }
  #expect(
    try await read(
      """
      [{"location":1,"metres":120,"why":"closed"},{"location":2,"metres":0,"why":"dead_end"}]
      """) == [
        ShortStop(place: 0, km: 0.12, reason: .closed), ShortStop(place: 1, km: 0, reason: .deadEnd),
      ])
  // Whatever is not as expected is left out: the route is what counts.
  for broken in [
    "[]", "null", "7", #"[{"location":1}]"#, #"[{"location":0,"metres":1,"why":"closed"}]"#,
    #"[{"location":3,"metres":1,"why":"closed"}]"#, #"[{"location":1,"metres":1,"why":"else"}]"#,
  ] {
    #expect(try await read(broken).isEmpty, "\(broken)")
  }
}

// MARK: - Before the drive

@MainActor @Test func aRouteThatEndsBeforeADeadEndWaitsForTheDriver() async throws {
  let http = FakeHTTP(deadEnds)
  let map = await planned(http, place("a", north: 2))
  #expect(map.shortPlaces.isEmpty)
  #expect(await map.startRoute())
  #expect(!map.isDriving)
  #expect(map.shortPlaces.map(\.place.name) == ["a street"])
  #expect(map.shortPlaces.map(\.km) == [0.5])

  // Starting again agrees with it. The route is there already.
  #expect(await map.startRoute())
  #expect(map.isDriving && map.shortPlaces.isEmpty)
  #expect(abs((map.route?.totalKm ?? 0) - 1.5) < 0.01)
  #expect(await http.requests.count == 1)

  // Another drive asks again.
  map.stopRoute()
  #expect(await map.startRoute())
  #expect(!map.isDriving && map.shortPlaces.count == 1)
}

@MainActor @Test func theDriverMayGoIntoADeadEnd() async throws {
  let http = FakeHTTP(deadEnds)
  let map = await planned(http, place("a", north: 2), place("b", north: 4))
  #expect(await map.startRoute())
  #expect(map.shortPlaces.map(\.place.name) == ["a street", "b street"])

  #expect(await map.driveIntoDeadEnd(try #require(map.shortPlaces.last).id))
  // The other one is still a question.
  #expect(!map.isDriving)
  #expect(map.shortPlaces.map(\.place.name) == ["a street"])
  #expect(await map.driveIntoDeadEnd(try #require(map.shortPlaces.first).id))
  #expect(map.isDriving && map.shortPlaces.isEmpty)
  #expect(abs((map.route?.totalKm ?? 0) - 4) < 0.01)

  // It keeps that for these places.
  map.stopRoute()
  #expect(await map.startRoute())
  #expect(map.isDriving)
}

@MainActor @Test func anotherPlanIsAnotherQuestion() async throws {
  let map = await planned(FakeHTTP(deadEnds), place("a", north: 2), place("b", north: 4))
  for change in [
    { map.removeStop(id: map.stops[0].id) }, { map.addBreak(place("c", north: 3)) },
    { map.chooseDestination(place("d", north: 5)) },
  ] {
    #expect(await map.startRoute())
    #expect(!map.shortPlaces.isEmpty && !map.isDriving)
    change()
    #expect(map.shortPlaces.isEmpty)
  }
}

@MainActor @Test func withoutARouteIntoTheDeadEndTheDriverCanTryAgain() async throws {
  let map = await planned(
    FakeHTTP { request in
      guard try asked(request).locations.last?.into_dead_end != true else { throw Down() }
      return try deadEnds(request)
    }, place("a", north: 2))
  #expect(await map.startRoute())
  #expect(await map.driveIntoDeadEnd(try #require(map.shortPlaces.first).id) == false)
  #expect(!map.isDriving && map.shortPlaces.isEmpty)
}

// MARK: - On the road

@Test func aPlaceBeforeADeadEndIsWhereTheRouteEnds() async throws {
  let places = [place("a", north: 2), place("b", north: 4)]
  let route = try await Router(http: FakeHTTP(deadEnds), server: server)
    .route(through: [home] + places.map(\.coordinate), intoDeadEnds: [1])
  let goals = route.goals(places.map(\.coordinate))
  #expect(distanceKm(goals[0], places[0].coordinate) > 0.49)
  #expect(goals[1] == places[1].coordinate)
}

@Test(arguments: [
  // Madrid, London and Belfast; Oslo, Utrecht, Bratislava.
  (40.4, -3.7, true, 90), (40.4, -3.7, false, 70), (51.5, -0.1, false, 64), (54.6, -5.9, false, 64),
  (59.9, 10.7, false, 80), (52.1, 5.1, true, 80), (48.1, 17.1, false, 80),
] as [(Double, Double, Bool, Double)])
func withoutACountryThePlaceTellsWhatATruckMayDrive(
  latitude: Double, longitude: Double, motorway: Bool, limit: Double
) {
  let place = Coordinate(latitude: latitude, longitude: longitude)
  #expect(TruckLimits.limit(sign: 120, country: nil, motorway: motorway, at: place) == limit)
}

@Test func aCountryThatIsKnownCounts() {
  let madrid = Coordinate(latitude: 40.4, longitude: -3.7)
  #expect(TruckLimits.limit(sign: 120, country: "PT", motorway: true, at: madrid) == 70)
}

// MARK: - On screen

extension SafetyTests {
  // Also on the smallest phone the question must be in view.
  @Test(arguments: [CGSize(width: 393, height: 852), CGSize(width: 375, height: 667)])
  func theDriverSeesTheDeadEndAndChooses(size: CGSize) async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let map = await planned(
      FakeHTTP(deadEnds), place("a", north: 2), place("b", north: 3), place("c", north: 4))
    let window = try app(map, defaults)
    window.frame.size = size
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.editRoute)) }
    #expect(try #require(element(t(.editRoute), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.startRoute)) }
    #expect(try #require(element(t(.startRoute), in: window)).accessibilityActivate())

    let text = t(.deadEnd, ["distance": "500\u{a0}m"])
    try await until { spoken(window).filter { $0.contains(text) }.count == 3 }
    try await Task.sleep(for: .milliseconds(700))
    let start = try #require(element(t(.startRoute), in: window))
    let frame = window.convert(start.accessibilityFrame, from: window.screen.coordinateSpace)
    #expect(window.bounds.contains(frame), "\(frame)")
    #expect(!map.isDriving)

    for left in [2, 1, 0] {
      let into = try #require(element(t(.driveIntoDeadEnd), in: window))
      #expect(into.accessibilityActivate())
      try await until { map.shortPlaces.count == left && (left > 0 || map.isDriving) }
      try await until { spoken(window).filter { $0.contains(text) }.count == left }
    }
  }
}
