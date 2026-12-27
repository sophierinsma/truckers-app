import CoreLocation
import Testing
import os
@testable import Trucky

// With the simulation off a drive follows the real position of the phone.

private func spot(_ north: Double, _ east: Double = 0) -> Coordinate {
  // Kilometers from a point near Utrecht.
  Coordinate(
    latitude: 52 + north / 111.195, longitude: 5 + east / (111.195 * cos(52 * .pi / 180)))
}

private func fix(
  _ north: Double, _ east: Double = 0, accuracy: Double = 5, speed: Double? = 50,
  course: Double? = 0, time: Double = 0
) -> Fix {
  Fix(
    coordinate: spot(north, east), accuracy: accuracy, speedKmh: speed, course: course, time: time)
}

/// Due north, past places at these kilometers.
private func north(_ kms: [Double]) -> (path: DrivePath, places: [Coordinate]) {
  let points = [0] + kms
  let route = Route(
    path: points.map { spot($0) }, distanceKm: kms.last!, durationMin: 10, forTrucks: true,
    legEnds: Array(1..<points.count))
  return (DrivePath(route), kms.map { spot($0) })
}

/// Gives a tracker a position each second, or after longer.
private struct Follower {
  var tracker: RouteTracker
  var clock = 0.0
  var km: Double { tracker.km }
  var visited: Int { tracker.visited }

  mutating func take(_ fix: Fix, after seconds: Double = 1) -> RouteTracker.Event {
    clock += seconds
    var fix = fix
    fix.time = clock
    return tracker.take(fix)
  }

  /// Drives north or south at 72 km/h, with a position each second.
  mutating func drive(from: Double, to: Double, east: Double = 0) -> [RouteTracker.Event] {
    let course = to > from ? 0.0 : 180
    let steps = Int((abs(to - from) / 0.02).rounded())
    return (0...steps).map { step in
      let north = from + (to - from) * Double(step) / Double(max(steps, 1))
      return take(fix(north, east, speed: 72, course: course))
    }
  }
}

private func tracker(_ kms: [Double] = [10]) -> Follower {
  let (path, places) = north(kms)
  return Follower(tracker: RouteTracker(path, places: places))
}

/// Past these points; a stop at each of the numbers, and the end at the last point.
private func tracker(_ points: [Coordinate], stops: [Int]) -> Follower {
  let ends = stops + [points.count - 1]
  let route = Route(
    path: points, distanceKm: 1, durationMin: 10, forTrucks: true, legEnds: ends)
  return Follower(tracker: RouteTracker(DrivePath(route), places: ends.map { points[$0] }))
}

// MARK: - Following the route

@Test func aPositionBesideTheRoadIsPutOnTheRoad() {
  var tracker = tracker()
  #expect(tracker.take(fix(0.2, 0.01)) == .onRoute)
  #expect(abs(tracker.km - 0.2) < 0.001)
}

@Test func onlyThreeInARowBesideTheRoadLeaveTheRoute() {
  var tracker = tracker()
  #expect(tracker.drive(from: 0, to: 1).allSatisfy { $0 == .onRoute })
  #expect(tracker.take(fix(1.01, 0.2)) == .unsure)
  #expect(tracker.take(fix(1.02, 0.2)) == .unsure)
  #expect(tracker.take(fix(1.03)) == .onRoute)
  #expect(tracker.take(fix(1.03, 0.2)) == .unsure)
  #expect(tracker.take(fix(1.03, 0.2)) == .unsure)
  #expect(tracker.take(fix(1.03, 0.2)) == .offRoute)
  #expect(tracker.take(fix(1.03, 0.2)) == .offRoute)
  #expect(abs(tracker.km - 1.03) < 0.001)
}

@Test func anInaccuratePositionSaysNothing() {
  var tracker = tracker()
  _ = tracker.drive(from: 0, to: 1)
  let last = tracker.tracker.lastFix
  for accuracy in [51, 1000, .infinity, -1] as [Double] {
    for _ in 1...4 { #expect(tracker.take(fix(2, 5, accuracy: accuracy)) == .unsure) }
  }
  #expect(tracker.tracker.lastFix == last && abs(tracker.km - 1) < 0.001)
  // A little inaccurate: further from the road still counts as on it.
  #expect(tracker.take(fix(1.1, 0.08, accuracy: 45)) == .onRoute)
}

// The phone sometimes gives its last position twice, or an older one again.
@Test func anOldPositionSaysNothing() {
  var tracker = tracker()
  _ = tracker.drive(from: 0, to: 1)
  let last = tracker.tracker.lastFix
  for seconds in [0, 0, 0, -5, -5] as [Double] {
    #expect(tracker.take(fix(0.5, 3), after: seconds) == .unsure)
  }
  #expect(tracker.tracker.lastFix == last)
}

@Test func drivingTheOtherWayLeavesTheRouteAndStandingDoesNot() {
  var tracker = tracker()
  _ = tracker.drive(from: 0, to: 1)
  // At a standstill the phone does not know which way it points.
  for _ in 1...4 { #expect(tracker.take(fix(1, speed: 2, course: 180)) == .onRoute) }
  _ = tracker.take(fix(1, course: 180))
  _ = tracker.take(fix(0.98, course: 180))
  #expect(tracker.take(fix(0.96, course: 180)) == .offRoute)
}

// There and back over one road: the truck must not jump to the way back.
@Test func ofTwoPartsOnOneRoadTheTruckKeepsTheOneItIsOn() {
  var tracker = tracker([spot(0), spot(5), spot(0)], stops: [1])
  for km in stride(from: 0.02, through: 4.94, by: 0.02) {
    #expect(tracker.take(fix(km, speed: 5, course: nil), after: 15) == .onRoute)
    #expect(abs(tracker.km - km) < 0.001)
  }
  _ = tracker.take(fix(4.99))
  #expect(tracker.visited == 1)
  for km in stride(from: 4.98, through: 0.06, by: -0.02) {
    #expect(tracker.take(fix(km, speed: 72, course: 180)) == .onRoute)
    #expect(abs(tracker.km - (10 - km)) < 0.001)
  }
  #expect(tracker.take(fix(0.02, course: 180)) == .arrived)
}

// It turns around before the stop: that is no reason to forget the stop.
@Test func turningAroundBeforeAStopLeavesTheRoute() {
  var tracker = tracker([spot(0), spot(5), spot(0)], stops: [1])
  _ = tracker.drive(from: 0, to: 3)
  let events = tracker.drive(from: 2.98, to: 2.5)
  #expect(events.last == .offRoute && tracker.visited == 0)
  #expect(tracker.km < 3.1)
}

// The stop lies a kilometer beside the main road, and the driver misses the side road.
@Test func aMissedSideRoadDoesNotSkipTheStop() {
  var tracker = tracker([spot(0), spot(2), spot(2, 1), spot(2), spot(6)], stops: [2])
  _ = tracker.drive(from: 0, to: 2)
  let events = tracker.drive(from: 2.02, to: 2.6)
  #expect(events.last == .offRoute && tracker.visited == 0, "\(events)")
}

// From the depot to a customer and back: leaving the wrong way is not being back already.
@Test func aRoundTripDoesNotEndAtItsStart() {
  var tracker = tracker([spot(0), spot(0, 5), spot(0)], stops: [1])
  let events = (1...10).map { tracker.take(fix(0, Double($0) * -0.006, speed: 20, course: 270)) }
  #expect(!events.contains(.arrived) && tracker.visited == 0, "\(events)")
}

// A ramp that turns under itself: the road below crosses the one the truck is on.
@Test(arguments: [40, 60, 80] as [Double], [0.06, 0.1]) func onALoopTheTruckDoesNotJumpAhead(
  speed: Double, radius: Double
) {
  // North, three quarters of a circle to the right, and then to the west over the same place.
  let circle = (0...54).map { step in
    let turned = Double(step) * 5 * .pi / 180
    return spot(1 + radius * sin(turned), radius - radius * cos(turned))
  }
  let points = [spot(0)] + circle + [spot(1 - radius, -2)]
  let path = DrivePath(points)
  let side = 0.005
  for phase in 0..<20 {
    var tracker = Follower(tracker: RouteTracker(path, places: [points.last!]))
    var km = 0.01 + Double(phase) * 0.0005
    while km < path.totalKm - 0.1 {
      let way = path.heading(atKm: km), place = path.position(atKm: km)
      // Five meters beside the line.
      let right = (way + 90) * .pi / 180
      let seen = Coordinate(
        latitude: place.latitude + side * cos(right) / 111.195,
        longitude: place.longitude + side * sin(right) / (111.195 * cos(52 * .pi / 180)))
      _ = tracker.take(
        Fix(coordinate: seen, accuracy: 5, speedKmh: speed, course: way, time: 0))
      #expect(abs(tracker.km - km) < 0.04, "\(km) \(tracker.km)")
      km += speed / 3600
    }
  }
}

@Test func afterATunnelTheTruckIsFoundFurtherOn() {
  var tracker = tracker()
  _ = tracker.drive(from: 0, to: 1)
  #expect(tracker.take(fix(6, speed: 80), after: 230) == .onRoute)
  #expect(abs(tracker.km - 6) < 0.001)
}

@Test func aStopIsVisitedAlsoFromAParkingLotBesideTheRoad() {
  var tracker = tracker([2, 4, 10])
  _ = tracker.drive(from: 0, to: 1.8)
  #expect(tracker.visited == 0)
  // Past it on another road is not a visit, standing there is.
  _ = tracker.take(fix(1.95, 0.12, speed: 80))
  #expect(tracker.visited == 0)
  _ = tracker.take(fix(1.95, 0.12, speed: 0, course: nil))
  #expect(tracker.visited == 1)
  // The next one lies on the road itself.
  #expect(tracker.drive(from: 1.95, to: 4).last == .onRoute)
  #expect(tracker.visited == 2)
  #expect(tracker.drive(from: 4, to: 9.94).allSatisfy { $0 == .onRoute })
  #expect(tracker.visited == 2)
}

// In a traffic jam on the motorway beside a customer, who is still kilometers away by road.
@Test func standingNearAStopThatIsFarByRoadIsNoVisit() {
  var tracker = tracker([spot(0), spot(6), spot(6, 0.1), spot(2, 0.1), spot(1, 0.1)], stops: [3])
  _ = tracker.drive(from: 0, to: 2)
  for _ in 1...5 { #expect(tracker.take(fix(2, speed: 0, course: nil)) == .onRoute) }
  #expect(tracker.visited == 0)
}

@Test func theEndCountsOnTheRoadAndParkedBesideIt() {
  var onRoad = tracker()
  #expect(onRoad.drive(from: 0, to: 9.94).allSatisfy { $0 == .onRoute })
  #expect(onRoad.take(fix(9.96)) == .arrived)
  var beside = tracker()
  _ = beside.drive(from: 0, to: 9.8)
  // Passing by does not end it, and neither does a single position.
  #expect(beside.take(fix(9.9, 0.12)) == .unsure)
  #expect(beside.take(fix(9.92, 0.12)) == .unsure)
  #expect(beside.take(fix(9.94, 0.12)) == .offRoute)
  #expect(beside.take(fix(9.95, 0.12, speed: 0, course: nil)) == .arrived)
}

// The last turn is missed, and the gate is just across the canal.
@Test func standingNearTheEndThatIsFarByRoadIsNoArrival() {
  var tracker = tracker([spot(0), spot(1), spot(1, 2), spot(1.5, 2), spot(1.5, 0.1)], stops: [])
  _ = tracker.drive(from: 0, to: 1)
  let events = tracker.drive(from: 1.02, to: 1.5)
  #expect(events.last == .offRoute)
  for _ in 1...5 { #expect(tracker.take(fix(1.5, speed: 0, course: nil)) == .offRoute) }
}

// MARK: - Between two positions

/// At 1 km after 100 seconds, with 20 meters a second.
private func atOne() -> RouteTracker {
  var follower = tracker()
  follower.clock = 49
  _ = follower.drive(from: 0, to: 1)
  return follower.tracker
}

@Test func betweenPositionsTheTruckDrivesOnSmoothly() {
  var tracker = atOne()
  var km = 1.0
  var steps: [Double] = []
  for frame in 1...300 {
    let now = 100 + Double(frame) / 60
    // Each second a position, a little off.
    if frame % 60 == 0 {
      _ = tracker.take(fix(1 + Double(frame) / 3000 + (frame % 120 == 0 ? 0.006 : -0.006), speed: 72, time: now))
    }
    let next = tracker.shownKm(after: km, now: now, for: 1.0 / 60)
    steps.append(next - km)
    km = next
  }
  // 20 meters a second is a third of a meter in each step.
  #expect(steps.allSatisfy { $0 >= 0 && $0 < 0.0008 }, "\(steps.max()!)")
  #expect(abs(km - 1.1) < 0.012, "\(km)")
}

@Test func withoutPositionsTheTruckStopsAndNeverGoesBack() {
  var tracker = atOne()
  var km = 1.0
  for frame in 1...600 {
    let next = tracker.shownKm(after: km, now: 100 + Double(frame) / 60, for: 1.0 / 60)
    #expect(next >= km)
    km = next
  }
  // Three seconds of 20 meters.
  #expect(abs(km - 1.06) < 0.003, "\(km)")
  // The next position is a little behind that.
  _ = tracker.take(fix(1.05, speed: 72, time: 110))
  let next = tracker.shownKm(after: km, now: 110, for: 1.0 / 60)
  #expect(next >= km && next < km + 0.001)
}

@Test func theShownTruckNeverPassesTheEnd() {
  var follower = tracker([1])
  follower.clock = -48
  _ = follower.drive(from: 0, to: 0.94)
  let tracker = follower.tracker
  var km = 0.94
  for frame in 1...180 { km = tracker.shownKm(after: km, now: Double(frame) / 60, for: 1.0 / 60) }
  // Only a real position near the end means that you are there.
  #expect(km < 1 && km > 0.95)
}

// MARK: - The positions of the phone

@Test func whatThePhoneDoesNotKnowIsLeftOut() {
  let now = Date()
  func location(accuracy: Double, speed: Double, course: Double) -> CLLocation {
    CLLocation(
      coordinate: spot(1).location, altitude: 0, horizontalAccuracy: accuracy, verticalAccuracy: 1,
      course: course, speed: speed, timestamp: now.addingTimeInterval(-0.4))
  }
  let known = Fix(location(accuracy: 8, speed: 20, course: 90), now: 50, date: now)
  #expect(known.coordinate == spot(1) && known.accuracy == 8 && known.course == 90)
  #expect(known.speedKmh == 72 && abs(known.time - 49.6) < 0.001)
  let unknown = Fix(location(accuracy: -1, speed: -1, course: -1), now: 50, date: now)
  #expect(unknown.accuracy == .infinity && unknown.speedKmh == nil && unknown.course == nil)
  // The phone begins with its last position, also when that is hours old.
  #expect(known.isFresh(at: 59) && !known.isFresh(at: 61))
}

// MARK: - The whole drive

/// A phone whose positions the test gives.
@MainActor private final class FakePhone: PositionSource {
  private(set) var listeners: [AsyncStream<Fix>.Continuation] = []
  /// Given at once to everyone who starts to listen.
  var first: [Fix] = []

  nonisolated init() {}

  func positions() -> AsyncStream<Fix> {
    let (stream, continuation) = AsyncStream<Fix>.makeStream()
    listeners.append(continuation)
    for fix in first { continuation.yield(fix) }
    return stream
  }
}

private struct StartFinder: LocationFinder {
  func find() async throws -> Coordinate { spot(0) }
}

/// Answers each question for a route with a straight line past its points.
@Sendable private func straight(_ request: URLRequest) throws -> Data {
  struct Question: Decodable {
    struct Location: Decodable { var lat, lon: Double }
    var locations: [Location]
  }
  guard request.url?.host() == "route.test" else { throw Down() }
  let points = try JSONDecoder().decode(Question.self, from: request.httpBody ?? Data()).locations
  return json(
    #"{"routes":[{"distance":1,"duration":600,"geometry":"\#(encoded(points.map { ($0.lat, $0.lon) }))"}]}"#
  )
}

/// The format with 6 decimals, in JSON.
private func encoded(_ points: [(Double, Double)]) -> String {
  var (text, last) = ("", (0, 0))
  func add(_ value: Int) {
    var rest = value < 0 ? ~(value << 1) : value << 1
    while rest >= 0x20 {
      text.unicodeScalars.append(UnicodeScalar(UInt8((0x20 | (rest & 0x1f)) + 63)))
      rest >>= 5
    }
    text.unicodeScalars.append(UnicodeScalar(UInt8(rest + 63)))
  }
  for (lat, lon) in points {
    let now = (Int((lat * 1e6).rounded()), Int((lon * 1e6).rounded()))
    add(now.0 - last.0)
    add(now.1 - last.1)
    last = now
  }
  return text.replacingOccurrences(of: "\\", with: "\\\\")
}

@MainActor private func realDrive(
  _ phone: FakePhone, http: FakeHTTP = FakeHTTP(straight), stops: [Double] = [2], end: Double = 10
) async -> MapModel {
  let settings = DriveSettings(defaults: UserDefaults(suiteName: "real-\(UUID())")!)
  settings.simulates = false
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: OwnServer(url: URL(string: "http://route.test")!)),
    locationFinder: StartFinder(), phone: phone, settings: settings)
  await map.findLocation()
  for stop in stops {
    map.addBreak(Place(id: "s\(stop)", name: "Stop \(stop)", coordinate: spot(stop), kind: .rest))
  }
  map.chooseDestination(Place(id: "end", name: "End", coordinate: spot(end), kind: .stop))
  return map
}

/// Drives north, with a position each second at 72 km/h. The time it is then.
@MainActor private func go(
  _ map: MapModel, _ phone: FakePhone, from: Double = 0, to: Double, at begin: Double
) async -> Double {
  let steps = Int(((to - from) / 0.02).rounded())
  for step in 0...steps {
    let north = from + (to - from) * Double(step) / Double(max(steps, 1))
    await give(map, phone, fix(north, speed: 72, time: begin + Double(step)))
  }
  return begin + Double(steps)
}

/// Gives the drive a position and lets it take that in.
@MainActor private func give(_ map: MapModel, _ phone: FakePhone, _ fix: Fix) async {
  phone.listeners.last?.yield(fix)
  for _ in 0..<20 { await Task.yield() }
}

/// Questions go out and come back on another thread. On a busy Mac that can take a moment, and
/// letting others go first a number of times is then not enough.
@MainActor private func wait(for done: () async -> Bool) async {
  let end = ContinuousClock.now + .seconds(10)
  while await !done() && ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(2)) }
}

@MainActor private func settle(_ map: MapModel, from: Double, seconds: Double = 2) {
  for frame in 0..<Int(seconds * 60) { map.followPhone(at: from + Double(frame) / 60, for: 1.0 / 60) }
}

@MainActor private func away(_ map: MapModel, from place: Coordinate) -> Double {
  map.truckPosition.map { distanceKm($0, place) * 1000 } ?? .infinity
}

@MainActor @Test(.timeLimit(.minutes(1))) func aRealDriveStartsAndGoesWhereThePhoneIs() async throws {
  let phone = FakePhone()
  phone.first = [fix(3, 3, accuracy: 500), fix(0.1)]
  let map = await realDrive(phone)
  #expect(await map.startRoute())
  // From the first good position, not from where the app was opened.
  #expect(map.myLocation == spot(0.1))
  #expect(map.routeIsForTrucks && map.speedKmh == nil)

  phone.first = []
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  await give(map, phone, fix(0.35, speed: 72, time: 10))
  #expect(map.speedKmh == 72)
  // It glides there, and drives on meanwhile: 20 meters a second.
  settle(map, from: 10, seconds: 0.1)
  #expect(away(map, from: spot(0.35)) > 100)
  settle(map, from: 10.1, seconds: 2.4)
  #expect(away(map, from: spot(0.4)) < 3, "\(away(map, from: spot(0.4)))")
  #expect(map.notice == nil)

  // The clock of the simulation moves nothing.
  let km = map.drivenKm
  map.drive(for: 0.1)
  #expect(map.drivenKm == km)

  map.stopRoute()
  #expect(map.myLocation == spot(0.35))
  await give(map, phone, fix(0.5, time: 11))
  #expect(map.truckPosition == spot(0.35))
  run.cancel()
}

@MainActor @Test(.timeLimit(.minutes(1))) func besideTheRouteItAsksANewOnePastWhatIsLeft() async throws {
  let phone = FakePhone()
  let http = FakeHTTP(straight)
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let asked = await http.requests.count
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  // Past the stop, and then to the east.
  let time = await go(map, phone, to: 2.1, at: 1)
  for second in 1...3 {
    await give(map, phone, fix(2.1, 0.3, course: 90, time: time + Double(second)))
  }
  await wait { await http.requests.count > asked }
  let question = try #require(await http.requests.last?.httpBody)
  let text = try #require(String(data: question, encoding: .utf8))
  #expect(text.contains("\"heading\":90"))
  let points = try JSONDecoder().decode(Asked.self, from: question).locations
  #expect(points.count == 2 && abs(points[1].lat - spot(10).latitude) < 1e-9)

  await wait { map.notice == nil }
  #expect(map.notice == nil && map.isDriving && map.drivenKm < 0.001)
  #expect(map.route?.path.count == 2)
  settle(map, from: time + 3)
  #expect(away(map, from: spot(2.1, 0.3)) < 45)
  run.cancel()
}

private struct Asked: Decodable {
  struct Location: Decodable {
    var lat, lon: Double
    var into_dead_end: Bool?
  }
  var locations: [Location]
}

/// As `straight`, but every place is in a dead end: the route stops half a kilometer south of it,
/// unless the driver may go in.
@Sendable private func beforeDeadEnds(_ request: URLRequest) throws -> Data {
  let places = try JSONDecoder().decode(Asked.self, from: request.httpBody ?? Data()).locations
  let short = places.indices.dropFirst().filter { places[$0].into_dead_end != true }
  let ends = places.indices.map { index in
    (places[index].lat - (short.contains(index) ? 0.5 / 111.195 : 0), places[index].lon)
  }
  let legs = places.dropFirst().map { _ in
    #"{"annotation":{"maxspeed":[{"speed":80}]},"steps":[]}"#
  }
  let stops = short.map { #"{"location":\#($0),"metres":500,"why":"dead_end"}"# }
  return json(
    """
    {"routes":[{"distance":1,"duration":600,"geometry":"\(encoded(ends))",
    "legs":[\(legs.joined(separator: ","))]}],"short_stops":[\(stops.joined(separator: ","))]}
    """)
}

// On the route of the start, and on a new one on the way.
@MainActor @Test(.timeLimit(.minutes(1)), arguments: [false, true])
func parkedAtTheSafePlaceBeforeADeadEndTheStopIsReached(rerouted: Bool) async throws {
  let phone = FakePhone()
  let http = FakeHTTP(beforeDeadEnds)
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  #expect(await map.driveIntoDeadEnd("end"))
  #expect(map.shortPlaces.map(\.place.name) == ["Stop 2.0"])
  #expect(await map.startRoute())
  try #require(map.isDriving)
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  var time = await go(map, phone, to: rerouted ? 1.2 : 1.44, at: 1)

  /// Three positions off the road, and the places of the question that follows.
  func leave(_ north: Double, _ east: Double) async throws -> [Asked.Location] {
    let asked = await http.requests.count
    for _ in 1...3 {
      time += 1
      await give(map, phone, fix(north, east, course: 90, time: time))
    }
    await wait { await http.requests.count > asked }
    await wait { map.notice == nil }
    let question = try #require(await http.requests.last?.httpBody)
    return try JSONDecoder().decode(Asked.self, from: question).locations
  }
  if rerouted {
    #expect(try await leave(1.2, 0.3).map(\.into_dead_end) == [nil, nil, true])
  }
  // Parked beside the road, half a kilometer from the address. So close to where it was last that it
  // asks no new route.
  for _ in 1...10 {
    time += 1
    await give(map, phone, fix(1.48, 0.08, speed: 0, course: nil, time: time))
  }
  // The stop has been: only the end is left.
  #expect(try await leave(1.5, 0.6).map(\.into_dead_end) == [nil, true])
  run.cancel()
}

@MainActor @Test(.timeLimit(.minutes(1))) func parkedBesideTheRoadItAsksNothing() async throws {
  let phone = FakePhone()
  let http = FakeHTTP(straight)
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let asked = await http.requests.count
  // The truck stands there from the start.
  phone.first = []
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  for second in 1...10 {
    await give(map, phone, fix(0.1, 0.2, speed: 0, course: nil, time: Double(second)))
  }
  settle(map, from: 10, seconds: 3)
  #expect(await http.requests.count == asked)
  #expect(map.notice == nil)
  // But the truck is drawn where it stands.
  #expect(away(map, from: spot(0.1, 0.2)) < 1)
  #expect(map.limitKmh == nil)
  run.cancel()
}

@MainActor @Test(.timeLimit(.minutes(1))) func aFailedNewRouteIsAskedAgainFurtherOn() async throws {
  let phone = FakePhone()
  let working = Flag()
  let http = FakeHTTP { request in
    guard working.on else { throw Down() }
    return try straight(request)
  }
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  working.on = false
  let asked = await http.requests.count
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  // 50 km/h to the east is 14 meters each second.
  for second in 1...30 {
    await give(map, phone, fix(0.5, 0.2 + Double(second) * 0.014, course: 90, time: Double(second)))
    // An answer may take a few of these seconds, as in a real drive.
    try await Task.sleep(for: .milliseconds(5))
  }
  await wait { await http.requests.count >= asked + 3 }
  let tries = await http.requests.count - asked
  // After ten seconds again, and not at every position.
  #expect(tries == 3, "\(tries)")
  #expect(map.next == nil)
  #expect(map.notice == .newRoute)
  #expect(map.isDriving)
  working.on = true
  // The driver waits for it: standing still it asks too.
  for second in 31...45 {
    await give(map, phone, fix(0.5, 0.62, speed: 0, course: nil, time: Double(second)))
    // An answer may take a few of these seconds, as in a real drive.
    try await Task.sleep(for: .milliseconds(5))
  }
  await wait { map.notice == nil }
  #expect(map.notice == nil)
  run.cancel()
}

private final class Flag: Sendable {
  private let value = OSAllocatedUnfairLock(initialState: true)
  var on: Bool {
    get { value.withLock { $0 } }
    set { value.withLock { $0 = newValue } }
  }
}

@MainActor @Test(.timeLimit(.minutes(1))) func withoutPositionsItSaysSoAndStandsStill() async {
  let phone = FakePhone()
  let map = await realDrive(phone)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  #expect(await go(map, phone, to: 1, at: 50) == 100)
  settle(map, from: 100, seconds: 10)
  #expect(map.notice == .searchingGPS && map.speedKmh == nil)
  let km = map.drivenKm
  settle(map, from: 110, seconds: 5)
  #expect(map.drivenKm == km || map.drivenKm - km < 0.0001)
  // Out of the tunnel, 4 kilometers on.
  await give(map, phone, fix(5, speed: 72, time: 300))
  settle(map, from: 300, seconds: 1.5)
  #expect(map.notice == nil && map.speedKmh == 72)
  #expect(away(map, from: spot(5.03)) < 5, "\(away(map, from: spot(5.03)))")
  run.cancel()
}

@MainActor @Test(.timeLimit(.minutes(1))) func arrivingEndsIt() async {
  let phone = FakePhone()
  let map = await realDrive(phone, stops: [], end: 1)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  let time = await go(map, phone, to: 0.93, at: 1)
  await give(map, phone, fix(0.97, 0.01, time: time + 2))
  // No refresh of the screen follows any more: the map is there at once.
  #expect(map.truckPosition == spot(0.97, 0.01))
  #expect(map.camera == .follow(spot(0.97, 0.01), heading: map.mapHeading))
  #expect(map.hasArrived && map.remainingKm == 0 && map.next == nil && map.speedKmh == 0)
  phone.listeners.last?.yield(fix(0.98, time: time + 3))
  await run.value
  map.stopRoute()
  #expect(map.myLocation == spot(0.97, 0.01) && !map.isDriving)
}

// A car route could lead under a bridge that is too low.
@MainActor @Test(.timeLimit(.minutes(1))) func aRealDriveNeverTakesACarRoute() async {
  let phone = FakePhone()
  phone.first = [fix(0)]
  let http = FakeHTTP { request in
    guard request.url?.host() == "router.project-osrm.org" else { throw Down() }
    return json(#"{"routes":[{"distance":1,"duration":1,"geometry":{"coordinates":[[5,52],[5,53]]}}]}"#)
  }
  let map = await realDrive(phone, http: http)
  #expect(await map.startRoute() == false)
  #expect(!map.isDriving)
  #expect(await http.requests.allSatisfy { $0.url?.host() == "route.test" })
}

@MainActor @Test(.timeLimit(.minutes(1))) func aSimulatedDriveNeverAsksThePhone() async {
  let phone = FakePhone()
  let http = FakeHTTP(straight)
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: OwnServer(url: URL(string: "http://route.test")!)),
    locationFinder: StartFinder(), phone: phone,
    settings: DriveSettings(defaults: UserDefaults(suiteName: "real-\(UUID())")!))
  await map.findLocation()
  map.chooseDestination(Place(id: "end", name: "End", coordinate: spot(10), kind: .stop))
  #expect(await map.startRoute())
  await map.runPhone()
  map.drive(for: 0.1)
  #expect(map.drivenKm > 0 && phone.listeners.isEmpty)
}

@MainActor @Test func theSwitchIsOnUntilYouTurnItOffAndIsKept() {
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let settings = DriveSettings(defaults: defaults)
  #expect(settings.simulates)
  settings.simulates = false
  #expect(!DriveSettings(defaults: defaults).simulates)
  settings.simulates = true
  #expect(DriveSettings(defaults: defaults).simulates)
}

// At a traffic light, or before leaving, the phone may have nothing new to tell.
@MainActor @Test(.timeLimit(.minutes(1))) func standingStillIsNoSearchForGPS() async {
  let phone = FakePhone()
  let map = await realDrive(phone)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  _ = await go(map, phone, to: 0.98, at: 50)
  await give(map, phone, fix(1, speed: 0, course: nil, time: 100))
  settle(map, from: 100, seconds: 20)
  #expect(map.notice == nil && map.speedKmh == 0)
  // But not for ever: it could have lost the truck.
  settle(map, from: 120, seconds: 15)
  #expect(map.notice == .searchingGPS && map.speedKmh == nil)
  run.cancel()
}

// A traffic jam on the wrong road: slower than the phone knows its course.
@MainActor @Test(.timeLimit(.minutes(1))) func crawlingOnTheWrongRoadGetsANewRouteToo() async {
  let phone = FakePhone()
  let http = FakeHTTP(straight)
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  let time = await go(map, phone, to: 0.5, at: 1)
  let asked = await http.requests.count
  // 7 km/h is 2 meters each second.
  for second in 1...90 {
    let east = Double(second) * 0.002
    await give(map, phone, fix(0.5, east, speed: 7, course: 90, time: time + Double(second)))
  }
  await wait { await http.requests.count > asked && map.notice == nil }
  let questions = await http.requests.count - asked
  #expect(questions == 1)
  run.cancel()
}

// The map asks the phone where it is as soon as a real drive starts.
extension SafetyTests {
  @Test func theAppFollowsThePhoneDuringARealDrive() async throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let phone = FakePhone()
    phone.first = [fix(0)]
    let map = await realDrive(phone)
    let window = try app(map, defaults)
    defer { window.isHidden = true }
    let before = phone.listeners.count
    #expect(await map.startRoute())
    // One for the start, and one for the drive.
    try await until { phone.listeners.count == before + 2 }
  }
}
