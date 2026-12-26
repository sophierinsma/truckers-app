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

private func tracker(_ kms: [Double] = [10]) -> RouteTracker {
  let (path, places) = north(kms)
  return RouteTracker(path, places: places)
}

// MARK: - Following the route

@Test func aPositionBesideTheRoadIsPutOnTheRoad() {
  var tracker = tracker()
  #expect(tracker.take(fix(0.5, 0.01)) == .onRoute)
  #expect(abs(tracker.km - 0.5) < 0.001)
  #expect(tracker.lastFix == fix(0.5, 0.01))
}

@Test func onlyThreeInARowBesideTheRoadLeaveTheRoute() {
  var tracker = tracker()
  #expect(tracker.take(fix(1)) == .onRoute)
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
  _ = tracker.take(fix(1))
  for accuracy in [51, 1000, .infinity, -1] as [Double] {
    for _ in 1...4 { #expect(tracker.take(fix(2, 5, accuracy: accuracy)) == .unsure) }
  }
  #expect(tracker.lastFix == fix(1) && abs(tracker.km - 1) < 0.001)
  // A little inaccurate: further from the road still counts as on it.
  #expect(tracker.take(fix(1.1, 0.08, accuracy: 45)) == .onRoute)
}

@Test func drivingTheOtherWayLeavesTheRouteAndStandingDoesNot() {
  var tracker = tracker()
  _ = tracker.take(fix(1))
  // At a standstill the phone does not know which way it points.
  for _ in 1...4 { #expect(tracker.take(fix(1, speed: 2, course: 180)) == .onRoute) }
  _ = tracker.take(fix(1, course: 180))
  _ = tracker.take(fix(0.98, course: 180))
  #expect(tracker.take(fix(0.96, course: 180)) == .offRoute)
}

// There and back over one road: the truck must not jump to the way back.
@Test func ofTwoPartsOnOneRoadTheTruckKeepsTheOneItIsOn() {
  let route = Route(
    path: [spot(0), spot(5), spot(0)], distanceKm: 10, durationMin: 10, forTrucks: true,
    legEnds: [1, 2])
  var tracker = RouteTracker(DrivePath(route), places: [spot(5), spot(0)])
  for km in stride(from: 0.1, through: 4.9, by: 0.1) {
    #expect(tracker.take(fix(km, speed: 5, course: nil)) == .onRoute)
    #expect(abs(tracker.km - km) < 0.001)
  }
  #expect(tracker.visited == 1)
  for km in stride(from: 4.9, through: 0.3, by: -0.1) {
    #expect(tracker.take(fix(km, course: 180)) == .onRoute)
    #expect(abs(tracker.km - (10 - km)) < 0.001)
  }
  #expect(tracker.take(fix(0.02, course: 180)) == .arrived)
}

@Test func afterATunnelTheTruckIsFoundFurtherOn() {
  var tracker = tracker()
  _ = tracker.take(fix(1))
  #expect(tracker.take(fix(6)) == .onRoute)
  #expect(abs(tracker.km - 6) < 0.001)
}

@Test func aStopIsVisitedAlsoFromAParkingLotBesideTheRoad() {
  var tracker = tracker([2, 4, 10])
  _ = tracker.take(fix(1.8))
  #expect(tracker.visited == 0)
  _ = tracker.take(fix(1.95, 0.12))
  #expect(tracker.visited == 1)
  // Driven past the next one, without having been near it for the phone.
  _ = tracker.take(fix(4.5))
  #expect(tracker.visited == 2)
  #expect(tracker.take(fix(9.9)) == .onRoute)
  #expect(tracker.visited == 2)
}

@Test func theEndCountsOnTheRoadAndBesideIt() {
  var onRoad = tracker()
  #expect(onRoad.take(fix(9.94)) == .onRoute)
  #expect(onRoad.take(fix(9.96)) == .arrived)
  var beside = tracker()
  _ = beside.take(fix(9.8))
  #expect(beside.take(fix(9.95, 0.12)) == .arrived)
  // Near the end, but a stop is still to come.
  let route = Route(
    path: [spot(0.3), spot(5), spot(0)], distanceKm: 10, durationMin: 10, forTrucks: true,
    legEnds: [1, 2])
  var early = RouteTracker(DrivePath(route), places: [spot(5), spot(0)])
  #expect(early.take(fix(0.05, 0.1)) == .unsure)
}

// MARK: - Between two positions

@Test func betweenPositionsTheTruckDrivesOnSmoothly() {
  var tracker = tracker()
  _ = tracker.take(fix(1, speed: 72, time: 100))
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
  var tracker = tracker()
  _ = tracker.take(fix(1, speed: 72, time: 100))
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
  var tracker = tracker([1])
  _ = tracker.take(fix(0.93, speed: 80, time: 0))
  var km = 0.93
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

/// Gives the drive a position and lets it take that in.
@MainActor private func give(_ map: MapModel, _ phone: FakePhone, _ fix: Fix) async {
  phone.listeners.last?.yield(fix)
  for _ in 0..<20 { await Task.yield() }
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
  await give(map, phone, fix(0.4, speed: 72, time: 10))
  #expect(map.speedKmh == 72)
  // It glides there, and drives on meanwhile: 20 meters a second.
  settle(map, from: 10, seconds: 0.1)
  #expect(away(map, from: spot(0.4)) > 100)
  settle(map, from: 10.1, seconds: 2.4)
  #expect(away(map, from: spot(0.45)) < 3, "\(away(map, from: spot(0.45)))")
  #expect(map.notice == nil)

  // The clock of the simulation moves nothing.
  let km = map.drivenKm
  map.drive(for: 0.1)
  #expect(map.drivenKm == km)

  map.stopRoute()
  #expect(map.myLocation == spot(0.4))
  await give(map, phone, fix(0.5, time: 11))
  #expect(map.truckPosition == spot(0.4))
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
  await give(map, phone, fix(2.1, time: 0))
  for second in 1...3 { await give(map, phone, fix(2.1, 0.3, course: 90, time: Double(second))) }
  for _ in 0..<200 where await http.requests.count == asked { await Task.yield() }
  let question = try #require(await http.requests.last?.httpBody)
  let text = try #require(String(data: question, encoding: .utf8))
  #expect(text.contains("\"heading\":90"))
  let points = try JSONDecoder().decode(Asked.self, from: question).locations
  #expect(points.count == 2 && abs(points[1].lat - spot(10).latitude) < 1e-9)

  for _ in 0..<200 where map.notice != nil { await Task.yield() }
  #expect(map.notice == nil && map.isDriving && map.drivenKm < 0.001)
  #expect(map.route?.path.count == 2)
  settle(map, from: 3)
  #expect(away(map, from: spot(2.1, 0.3)) < 45)
  run.cancel()
}

private struct Asked: Decodable {
  struct Location: Decodable { var lat, lon: Double }
  var locations: [Location]
}

@MainActor @Test(.timeLimit(.minutes(1))) func parkedBesideTheRoadItAsksNothing() async throws {
  let phone = FakePhone()
  let http = FakeHTTP(straight)
  let map = await realDrive(phone, http: http)
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let asked = await http.requests.count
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
    for _ in 0..<50 { await Task.yield() }
  }
  let tries = await http.requests.count - asked
  #expect(tries >= 3 && tries <= 5, "\(tries)")
  #expect(map.notice == .newRoute)
  #expect(map.isDriving)
  working.on = true
  for second in 31...45 {
    await give(map, phone, fix(0.5, 0.2 + Double(second) * 0.014, course: 90, time: Double(second)))
    for _ in 0..<50 { await Task.yield() }
  }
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
  await give(map, phone, fix(1, speed: 72, time: 100))
  settle(map, from: 100, seconds: 10)
  #expect(map.notice == .searchingGPS && map.speedKmh == nil)
  let km = map.drivenKm
  settle(map, from: 110, seconds: 5)
  #expect(map.drivenKm == km || map.drivenKm - km < 0.0001)
  // Out of the tunnel, 4 kilometers on.
  await give(map, phone, fix(5, speed: 72, time: 116))
  settle(map, from: 116, seconds: 1.5)
  #expect(map.notice == nil && map.speedKmh == 72)
  #expect(away(map, from: spot(5.03)) < 5, "\(away(map, from: spot(5.03)))")
  run.cancel()
}

@MainActor @Test(.timeLimit(.minutes(1))) func arrivingEndsIt() async {
  let phone = FakePhone()
  let map = await realDrive(phone, stops: [])
  phone.first = [fix(0)]
  #expect(await map.startRoute())
  let run = Task { await map.runPhone() }
  for _ in 0..<20 { await Task.yield() }
  await give(map, phone, fix(9.97, time: 1))
  #expect(map.hasArrived && map.remainingKm == 0 && map.next == nil && map.speedKmh == 0)
  phone.listeners.last?.yield(fix(9.98, time: 2))
  await run.value
  map.stopRoute()
  #expect(map.myLocation == spot(9.97) && !map.isDriving)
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
