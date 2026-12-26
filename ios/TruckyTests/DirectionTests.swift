import Foundation
import Testing
@testable import Trucky

// The turns and the limits in the answer of our own server: a recorded route from Breda past a stop
// in Meer, just over the Belgian border, to Brecht.

private let server = OwnServer(url: URL(string: "http://route.test:8003")!)
private let points = [
  Coordinate(latitude: 51.5866, longitude: 4.776), Coordinate(latitude: 51.448, longitude: 4.737),
  Coordinate(latitude: 51.356, longitude: 4.64),
]

private func recorded(_ change: (String) -> String = { $0 }) async throws -> Route {
  let answer = Data(change(String(decoding: try fixture("server-directions"), as: UTF8.self)).utf8)
  let http = FakeHTTP { _ in answer }
  return try await Router(http: http, server: server).route(through: points)
}

@Test func theTurnsOfARouteWithAStop() async throws {
  let route = try await recorded()
  #expect(route.path.count == 547)
  #expect(route.legEnds == [362, 546])

  let turns = route.maneuvers
  #expect(turns[0].kind == .turn(-90) && turns[0].at == 10)
  #expect(turns[0].text == "Minderbroedersstraat")
  #expect(turns[0].spoken == "Sla linksaf naar Minderbroedersstraat.")
  #expect(turns[2].kind == .turn(90) && turns[2].text == "Markendaalseweg")
  // The way out of a roundabout belongs to it.
  #expect(turns[3].kind == .roundabout(exit: 1) && turns[3].at == 134 && turns[3].end == 146)
  #expect(turns[4].kind == .turn(-45) && turns[4].text == "Tilburg" && turns[4].at == 211)
  #expect(turns.filter { $0.kind == .roundabout(exit: 3) }.map(\.at) == [486])
  // The stop, and then on with the second part, counted on from the first.
  #expect(turns.filter { $0.kind == .arrive }.map(\.at) == [362, 546])
  #expect(turns.filter { $0.kind == .arrive }.allSatisfy { $0.text.isEmpty })
  #expect(turns.first { $0.at > 362 }?.at == 388)
  #expect(zip(turns, turns.dropFirst()).allSatisfy { $0.end <= $1.at })
}

@Test func theLimitsAreThoseForTrucks() async throws {
  let limits = try await recorded().limits
  #expect(limits.count == 546)
  #expect(limits[0] == 30)
  // A piece without a known limit.
  #expect(limits[12] == nil)
  #expect(limits[34] == 50 && limits[163] == 70)
  // Cars may drive 130, and in Belgium 120.
  #expect(limits[213] == 80)
  #expect(limits[283] == 90 && limits[419] == 90)
  // Not on a motorway.
  #expect(limits[337] == 60 && limits[359] == 50)
}

@Test(arguments: [
  (130, "NL", true, 80), (50, "NL", false, 50), (.infinity, "DE", true, 80), (100, "DE", false, 60),
  (120, "BE", true, 90), (130, nil, true, 80), (90, "XX", false, 80), (30, nil, false, 30),
] as [(Double, String?, Bool, Double)])
func aTruckMayDriveTheLowestOfSignAndLaw(
  sign: Double, country: String?, motorway: Bool, limit: Double
) {
  #expect(TruckLimits.limit(sign: sign, country: country, motorway: motorway) == limit)
}

@Test func withoutALimitForCarsATruckStillHasOne() async throws {
  let limits = try await recorded {
    $0.replacingOccurrences(of: #"{"speed":130,"unit":"km/h"}"#, with: #"{"none":true}"#)
  }.limits
  #expect(limits[213] == 80)
}

// The line of the route is what counts.
@Test(arguments: [
  (#""geometry_index":10,"#, #""geometry_index":"x","#), (#""type":"rotary""#, #""kind":"rotary""#),
  (#"{"speed":130,"unit":"km/h"},"#, ""), (#""maxspeed""#, #""minspeed""#), (#""legs":["#, #""legs":[7,"#),
  (#""legs""#, #""arms""#),
]) func brokenDirectionsKeepTheRoute(what: String, instead: String) async throws {
  let route = try await recorded { $0.replacingOccurrences(of: what, with: instead) }
  #expect(route.path.count == 547 && route.forTrucks)
  #expect(route.maneuvers.isEmpty && route.limits.isEmpty && route.legEnds.isEmpty)
}

@Test func anUnknownTurnGoesStraightOn() async throws {
  let route = try await recorded {
    $0.replacingOccurrences(of: #""modifier":"left""#, with: #""modifier":"somewhere""#)
      .replacingOccurrences(of: #""type":"turn""#, with: #""type":"something new""#)
  }
  #expect(route.maneuvers[0].kind == .turn(0) && route.maneuvers[0].at == 10)
}

// A real drive: under a low bridge is worse than no route.
@Test func onlyForTrucksThereIsNoCarRoute() async throws {
  let http = FakeHTTP { _ in throw Down() }
  await #expect(throws: Down.self) {
    try await Router(http: http, server: server).route(through: points, trucksOnly: true)
  }
  #expect(await http.urls == ["http://route.test:8003/route"])
  #expect(await http.requests.first?.timeoutInterval == 20)
  let none = FakeHTTP { _ in throw Down() }
  await #expect(throws: NoTruckRoute.self) {
    try await Router(http: none, server: nil).route(through: points, trucksOnly: true)
  }
  #expect(await none.urls.isEmpty)
}

@Test(arguments: [(91.6, 92), (359.7, 0), (-90, 270)] as [(Double, Int)])
func aNewRouteGoesOnTheWayTheTruckDrives(heading: Double, sent: Int) async throws {
  let answer = try fixture("server-directions")
  let http = FakeHTTP { _ in answer }
  _ = try await Router(http: http, server: server).route(through: points, heading: heading)
  let body = try #require(await http.requests.first?.httpBody)
  let question = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
  let places = try #require(question["locations"] as? [[String: Double]])
  #expect(places.map { $0["heading"] } == [Double(sent), nil, nil])
  #expect(places.map { $0["heading_tolerance"] } == [60, nil, nil])
}

// MARK: - The road of a drive

/// 1 km to the north, then 1 km to the east, then 1 km to the north again.
private let corners = [
  Coordinate(latitude: 52, longitude: 5), Coordinate(latitude: 52.009, longitude: 5),
  Coordinate(latitude: 52.009, longitude: 5.01462), Coordinate(latitude: 52.018, longitude: 5.01462),
]

private func turn(_ degrees: Double, at: Int) -> Maneuver {
  Maneuver(kind: .turn(degrees), text: "street \(at)", spoken: "", at: at, end: at)
}

private let cornered = DrivePath(
  Route(
    path: corners, distanceKm: 3, durationMin: 3, forTrucks: true,
    maneuvers: [
      turn(90, at: 1), turn(-90, at: 2),
      Maneuver(kind: .arrive, text: "", spoken: "", at: 3, end: 3),
    ], limits: [50, nil, 30], legEnds: [3]))

@Test func theHeadingTurnsAlongInACorner() {
  let corner = cornered.kmAt[1]
  #expect(abs(corner - 1) < 0.01 && abs(cornered.kmAt[2] - 2) < 0.02)
  #expect(cornered.heading(atKm: -1) == 0 && cornered.heading(atKm: 0.5) == 0)
  #expect(abs(cornered.heading(atKm: corner) - 45) < 1)
  #expect(abs(cornered.heading(atKm: 1.5) - 90) < 0.1)
  #expect(cornered.heading(atKm: 99) == 0)
  // Bit by bit: never more than a few degrees for each meter.
  let headings = (0...3000).map { cornered.heading(atKm: Double($0) / 1000) }
  #expect(zip(headings, headings.dropFirst()).allSatisfy { abs(shortestTurn(from: $0, to: $1)) < 7 })
}

@Test func theHeadingOfOddPaths() {
  let (a, b) = (corners[0], corners[1])
  #expect(DrivePath([a]).heading(atKm: 0) == 0)
  #expect(DrivePath([a, a]).heading(atKm: 0) == 0)
  #expect(DrivePath([]).heading(atKm: 1) == 0)
  // There and back on one road: at the far end it goes back.
  let back = DrivePath([a, b, a])
  #expect(abs(back.heading(atKm: back.kmAt[1]) - 180) < 0.1)
}

@Test(arguments: [
  (10, 50, 40), (350, 10, 20), (10, 350, -20), (0, 180, 180), (180, 0, 180), (90, 90, 0), (0, 270, -90),
] as [(Double, Double, Double)]) func theShortWayAround(from: Double, to: Double, turn: Double) {
  #expect(shortestTurn(from: from, to: to) == turn)
}

@Test func whatIsNextAndHowFar() throws {
  let first = try #require(cornered.next(atKm: 0.4))
  #expect(first.maneuver.at == 1 && abs(first.km - (cornered.kmAt[1] - 0.4)) < 1e-9)
  #expect(cornered.next(atKm: cornered.kmAt[1] + 0.001)?.maneuver.at == 2)
  // Arriving stays, also past the end.
  #expect(cornered.next(atKm: 99)?.maneuver.kind == .arrive && cornered.next(atKm: 99)?.km == 0)
  #expect(cornered.limit(atKm: 0) == 50 && cornered.limit(atKm: 1.5) == nil)
  #expect(cornered.limit(atKm: 99) == 30 && cornered.stopKms == [cornered.totalKm])
  let plain = DrivePath(corners)
  #expect(plain.next(atKm: 0) == nil && plain.limit(atKm: 0) == nil && plain.stopKms.isEmpty)
}

@Test func aRoundaboutStaysUntilYouHaveLeftIt() async throws {
  let path = DrivePath(try await recorded())
  let round = try #require(path.route.maneuvers.first { $0.kind == .roundabout(exit: 3) })
  let inside = (path.kmAt[round.at] + path.kmAt[round.end]) / 2
  #expect(path.next(atKm: inside)?.maneuver == round && path.next(atKm: inside)?.km == 0)
  #expect(path.next(atKm: path.kmAt[round.end] + 0.001)?.maneuver.at == 524)
  // The third exit goes to the left, the first of the next one to the right.
  #expect((-135 ... -45).contains(path.turn(of: round)), "\(path.turn(of: round))")
  let first = try #require(path.route.maneuvers.first { $0.at == 524 })
  #expect((20...135).contains(path.turn(of: first)), "\(path.turn(of: first))")
}

@Test func theNearestPlaceOnTheRoad() throws {
  // 50 m to the east of the first piece.
  let beside = Coordinate(latitude: 52.0045, longitude: 5.00073)
  let near = try #require(cornered.nearest(to: beside))
  #expect(abs(near.km - 0.5) < 0.01 && abs(near.meters - 50) < 1)
  // Only in the part that is asked for.
  let later = try #require(cornered.nearest(to: beside, from: 1.2))
  #expect(later.km >= 1.0 && later.meters > 400)
  // There and back over the same road: the way it drives decides.
  let back = DrivePath([corners[0], corners[1], corners[0]])
  let spot = Coordinate(latitude: 52.003, longitude: 5)
  #expect(abs(try #require(back.nearest(to: spot, heading: 5)).km - 0.334) < 0.01)
  #expect(abs(try #require(back.nearest(to: spot, heading: 170)).km - 1.668) < 0.01)
  #expect(DrivePath([]).nearest(to: spot) == nil)
}

// MARK: - The simulated drive

@Test func theSimulationSlowsDownAroundBends() {
  // 20 km straight on, and one corner.
  let path = DrivePath([
    Coordinate(latitude: 52, longitude: 5), Coordinate(latitude: 52.09, longitude: 5),
    Coordinate(latitude: 52.09, longitude: 5.146),
  ])
  let bend = path.kmAt[1]
  let drive = Simulation(path)
  #expect(drive.speedUp(atKm: 0) == 30 && drive.speedUp(atKm: bend - 2) == 30)
  #expect(drive.speedUp(atKm: bend - 0.1) == 5 && drive.speedUp(atKm: bend) == 5)
  #expect(drive.speedUp(atKm: bend + 0.04) == 5 && drive.speedUp(atKm: bend + 1) == 30)
  let between = drive.speedUp(atKm: bend - 0.8)
  #expect(between > 5 && between < 30)
}

@Test func theSimulationKeepsToTheLimits() {
  var drive = Simulation(cornered)
  #expect(drive.speed == 50)
  var km = 0.0
  var seen: [(km: Double, speed: Double)] = []
  while km < cornered.totalKm {
    let next = drive.drive(from: km, for: 1.0 / 60)
    #expect(next > km)
    seen.append((km, drive.speed))
    km = next
  }
  #expect(seen.allSatisfy { $0.speed <= min(cornered.limit(atKm: $0.km) ?? 80, 80) + 1e-9 })
  // Where no limit is known it speeds up, and it slows down before the last part.
  #expect(seen.map(\.speed).max()! > 75)
  #expect(seen.last { $0.km < cornered.kmAt[2] }!.speed < 45)
}
