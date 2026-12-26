import CoreLocation
import Foundation
import Synchronization
import Testing
@testable import Trucky

// What src/screens/MapScreen.tsx does, without the screen. No test uses the network or
// the real location.

private let home = Coordinate(latitude: 52.0894, longitude: 5.11)

/// Eight steps of the simulated truck straight north of home, in 10 minutes.
private let end = Coordinate(
  latitude: home.latitude + 8 * Simulation.km(in: 0.2) / (6371 * .pi / 180),
  longitude: home.longitude)

private let carRoute = json(
  """
  {"routes":[{"distance":1067,"duration":600,"geometry":{"coordinates":
  [[\(home.longitude),\(home.latitude)],[\(end.longitude),\(end.latitude)]]}}]}
  """)

/// A found address, at a latitude of its own to tell the places apart.
private func found(_ name: String, latitude: Double = 52.2) -> Data {
  json(
    """
    {"features":[{"geometry":{"coordinates":[5.2,\(latitude)]},"properties":{"name":"\(name)"}}]}
    """)
}

private let nothing = json(#"{"features":[]}"#)

private func place(_ id: String, latitude: Double = 52.3, kind: Place.Kind = .stop) -> Place {
  Place(
    id: id, name: id, coordinate: Coordinate(latitude: latitude, longitude: 5.3), kind: kind)
}

private struct Finder: LocationFinder {
  var answer: Result<Coordinate, any Error> = .success(home)

  func find() async throws -> Coordinate { try answer.get() }
}

private struct CountingFinder: LocationFinder {
  actor Count {
    private(set) var value = 0
    func add() { value += 1 }
  }

  var allowed = true
  let count = Count()

  func find() async throws -> Coordinate {
    await count.add()
    guard allowed else { throw LocationRefused() }
    return home
  }
}

private struct HeldFinder: LocationFinder {
  var held = Held<Void, Coordinate>()

  func find() async throws -> Coordinate { try await held.hold(()) }
}

@MainActor private func model(
  _ http: any HTTP = FakeHTTP { _ in carRoute }, finder: any LocationFinder = Finder(),
  server: OwnServer? = nil, geocoder: FakeGeocoder = FakeGeocoder()
) -> MapModel {
  MapModel(
    search: PlaceSearch(http: http, geocoder: geocoder),
    router: Router(http: http, server: server), locationFinder: finder)
}

/// A model that knows where the driver is.
@MainActor private func located(_ http: any HTTP = FakeHTTP { _ in carRoute }) async -> MapModel {
  let map = model(http)
  await map.findLocation()
  return map
}

/// Starts a call and returns once it waits for its answer, so the next one is "at the
/// same time" however fast the Mac is.
@MainActor private func begin<T: Sendable>(
  _ call: @escaping @MainActor () async -> T
) async -> Task<T, Never> {
  var started = false
  let task = Task {
    started = true
    return await call()
  }
  while !started { await Task.yield() }
  return task
}

// MARK: - Location

@MainActor @Test func startsWithoutKnowingAnything() {
  let map = model()
  #expect(map.status == .loading)
  #expect(map.camera == nil)
  #expect(map.truckPosition == nil)
  #expect(map.searchCenter == nil)
  #expect(map.routePoints.isEmpty)
  #expect(!map.isDriving && !map.hasArrived && !map.routeIsForTrucks)
}

// Also when the location is known before the map is on screen.
@MainActor @Test func theLocationZoomsTheMap() async {
  let map = await located()
  #expect(map.status == .ready)
  #expect(map.myLocation == home)
  #expect(map.truckPosition == home)
  #expect(map.searchCenter == home)
  #expect(map.routePoints == [home])
  #expect(map.camera == .zoom(home, span: 0.02))
}

@MainActor @Test(arguments: [LocationRefused() as any Error, URLError(.unknown)])
func aRefusedLocationLetsTheAppGoOn(error: any Error) async {
  let map = model(finder: Finder(answer: .failure(error)))
  await map.findLocation()
  #expect(map.status == .refused)
  #expect(map.myLocation == nil)
  #expect(map.camera == nil)
}

@MainActor @Test func stopsAddedBeforeTheLocationEndWithAllInView() async {
  let map = model()
  let stop = place("a")
  map.addBreak(stop)
  #expect(map.camera == .fit([stop.coordinate]))
  await map.findLocation()
  #expect(map.camera == .fit([home, stop.coordinate]))
}

@MainActor @Test(.timeLimit(.minutes(1))) func twoLocationCallsAskOnce() async throws {
  let finder = HeldFinder()
  let map = model(finder: finder)
  let first = await begin { await map.findLocation() }
  try await finder.held.reach(1)
  let second = await begin { await map.findLocation() }
  await finder.held.release(0, .success(home))
  await first.value
  await second.value
  #expect(await finder.held.items.count == 1)
  #expect(map.myLocation == home)
}

@MainActor @Test(.timeLimit(.minutes(1)), arguments: [true, false])
func aCancelledLocationCallChangesNothing(succeeds: Bool) async throws {
  // Answers although it was cancelled.
  let finder = HeldFinder(held: Held(cancellable: false))
  let map = model(finder: finder)
  let call = await begin { await map.findLocation() }
  try await finder.held.reach(1)
  call.cancel()
  await finder.held.release(0, succeeds ? .success(home) : .failure(LocationRefused()))
  await call.value
  #expect(map.status == .loading)
  #expect(map.myLocation == nil)
  #expect(map.camera == nil)
}

// The app asks again each time you come back to it.
@MainActor @Test func onceKnownTheLocationIsNotAskedAgain() async {
  let finder = CountingFinder()
  let map = model(finder: finder)
  await map.findLocation()
  map.addBreak(place("a"))
  let fitted = map.camera
  await map.findLocation()
  #expect(await finder.count.value == 1)
  #expect(map.camera == fitted)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aLocationThatIsAllowedLaterIsStillFound() async throws {
  let finder = HeldFinder()
  let map = model(finder: finder)
  let first = await begin { await map.findLocation() }
  try await finder.held.reach(1)
  await finder.held.release(0, .failure(LocationRefused()))
  await first.value
  #expect(map.status == .refused)

  let second = await begin { await map.findLocation() }
  try await finder.held.reach(2)
  // The card stays until the location is there.
  #expect(map.status == .refused)
  await finder.held.release(1, .success(home))
  await second.value
  #expect(map.status == .ready && map.myLocation == home)
  #expect(map.camera == .zoom(home, span: 0.02))
}

#if DEBUG
  // The fake answers at once, so only the waiting can keep the answer back.
  @Test(.timeLimit(.minutes(1))) func aSlowFinderDoesNotAnswerUntilCancelled() async throws {
    let slow = SlowLocationFinder(wrapped: Finder())
    let answered = Mutex(false)
    let find = Task {
      defer { answered.withLock { $0 = true } }
      return try await slow.find()
    }
    try await Task.sleep(for: .milliseconds(100))
    #expect(!answered.withLock { $0 })
    find.cancel()
    await #expect(throws: CancellationError.self) { try await find.value }
  }

  @Test func onlyACaptureWithASlowLocationGetsTheSlowFinder() {
    let slow = Services.locationFinder(for: CaptureMode(arguments: ["-slow", "location"]))
    #expect(slow is SlowLocationFinder)
    #expect(Services.locationFinder(for: CaptureMode(arguments: [])) is DeviceLocationFinder)
  }
#endif

// MARK: - Planning

private typealias Add = @MainActor @Sendable (MapModel, String) async -> Bool

private enum Search: CaseIterable {
  case stop, rest, destination

  var add: Add {
    switch self {
    case .stop: { await $0.addStop(.typed($1)) == .found }
    case .rest: { await $0.addBreak(address: .typed($1)) == .found }
    case .destination: { await $0.chooseDestination(address: .typed($1)) == .found }
    }
  }

  /// The names that this search has put in the model.
  @MainActor func names(_ map: MapModel) -> [String] {
    switch self {
    case .stop: map.stops.filter { $0.kind == .stop }.map(\.name)
    case .rest: map.stops.filter { $0.kind == .rest }.map(\.name)
    case .destination: [map.destination?.name].compactMap { $0 }
    }
  }
}

@MainActor @Test(arguments: Search.allCases)
private func searchesNearTheLastStopOrNearYou(search: Search) async {
  let http = FakeHTTP { _ in found("Kroon") }
  let map = await located(http)
  #expect(await search.add(map, "kroon"))
  #expect(search.names(map) == ["Kroon"])
  map.addBreak(place("a", latitude: 52.4))
  map.addBreak(place("b", latitude: 52.5))
  #expect(map.searchCenter == map.stops.last?.coordinate)
  // The end point does not count.
  map.chooseDestination(place("end", latitude: 52.6))
  #expect(await search.add(map, "kroon"))

  let urls = await http.urls
  #expect(urls.first?.hasSuffix("&lat=52.0894&lon=5.11") == true)
  #expect(urls.last?.hasSuffix("&lat=52.5&lon=5.3") == true)
}

@MainActor @Test(arguments: Search.allCases)
private func anAddressThatIsNotFoundChangesNothing(search: Search) async {
  let map = await located(FakeHTTP { _ in nothing })
  #expect(await search.add(map, "qzxvq") == false)
  #expect(map.stops.isEmpty)
  #expect(map.destination == nil)
  #expect(map.camera == .zoom(home, span: 0.02))
}

@MainActor @Test func aSearchTellsNoConnectionFromNoAddress() async {
  let offline = model(
    FakeHTTP { _ in throw URLError(.notConnectedToInternet) },
    geocoder: FakeGeocoder(error: CLError(.network)))
  #expect(await offline.addStop(.typed("kroon")) == .noConnection)
  #expect(await offline.addBreak(address: .typed("kroon")) == .noConnection)
  #expect(await offline.chooseDestination(address: .typed("kroon")) == .noConnection)
  #expect(offline.stops.isEmpty && offline.destination == nil)
  #expect(await model(FakeHTTP { _ in nothing }).addStop(.typed("kroon")) == .notFound)
}

@MainActor @Test(.timeLimit(.minutes(1)), arguments: Search.allCases)
private func twoSearchesAtTheSameTimeAskOnce(search: Search) async throws {
  let http = HeldHTTP()
  let map = model(http)
  let first = await begin { await search.add(map, "kroon") }
  try await http.held.reach(1)
  let second = await begin { await search.add(map, "kroon") }
  await http.held.release(0, .success(found("Kroon")))

  #expect(await first.value)
  #expect(await second.value)
  #expect(search.names(map) == ["Kroon"])
  #expect(await http.held.items.count == 1)
}

// Once a search is over, the same one asks again.
@MainActor @Test func theSameSearchLaterAsksAgain() async {
  let http = FakeHTTP { _ in found("Kroon") }
  let map = model(http)
  #expect(await map.addStop(.typed("kroon")) == .found)
  #expect(await map.addStop(.typed("kroon")) == .found)
  #expect(map.stops.count == 2)
  #expect(await http.requests.count == 2)
}

@MainActor @Test(.timeLimit(.minutes(1))) func otherSearchesDoNotShareAnAnswer() async throws {
  let http = HeldHTTP()
  let map = model(http)
  let kroon = await begin { await map.addStop(.typed("kroon")) == .found }
  try await http.held.reach(1)
  let markt = await begin { await map.addStop(.typed("markt")) == .found }
  try await http.held.reach(2)
  let rest = await begin { await map.addBreak(address: .typed("kroon")) == .found }
  try await http.held.reach(3)
  await http.held.release(0, .success(found("Kroon")))
  await http.held.release(1, .success(found("Markt")))
  await http.held.release(2, .success(found("Pauze")))

  #expect(await kroon.value)
  #expect(await markt.value)
  #expect(await rest.value)
  #expect(Set(map.stops.map(\.name)) == ["Kroon", "Markt", "Pauze"])
}

// The original uses the list from before the search, so the removed stop comes back.
@MainActor @Test(.timeLimit(.minutes(1)), arguments: [Search.stop, .rest])
private func aStopRemovedDuringASearchStaysRemoved(search: Search) async throws {
  let http = HeldHTTP()
  let map = model(http)
  map.addBreak(place("old"))
  let id = try #require(map.stops.first?.id)
  let call = await begin { await search.add(map, "kroon") }
  try await http.held.reach(1)
  map.removeStop(id: id)
  await http.held.release(0, .success(found("Kroon")))
  #expect(await call.value)
  #expect(map.stops.map(\.name) == ["Kroon"])
}

@MainActor @Test(.timeLimit(.minutes(1)), arguments: Search.allCases)
private func aCancelledSearchChangesNothing(search: Search) async throws {
  // Answers although it was cancelled.
  let http = HeldHTTP(held: Held(cancellable: false))
  let map = model(http)
  let call = await begin { await search.add(map, "kroon") }
  try await http.held.reach(1)
  call.cancel()
  await http.held.release(0, .success(found("Kroon")))

  #expect(await call.value == false)
  #expect(map.stops.isEmpty)
  #expect(map.destination == nil)
  #expect(map.camera == nil)
}

@MainActor @Test(.timeLimit(.minutes(1))) func cancellingTheOnlyCallStopsItsRequest() async throws {
  let http = HeldHTTP()
  let map = model(http)
  let call = await begin { await map.addStop(.typed("kroon")) == .found }
  try await http.held.reach(1)
  call.cancel()
  try await http.held.reachCancelled(0)
  #expect(await call.value == false)

  // The next call asks anew.
  let again = await begin { await map.addStop(.typed("kroon")) == .found }
  try await http.held.reach(2)
  await http.held.release(1, .success(found("Kroon")))
  #expect(await again.value)
  #expect(map.stops.count == 1)
}

@MainActor @Test(.timeLimit(.minutes(1)), arguments: [0, 1])
func cancellingOneOfTwoCallsLeavesTheOther(cancelled: Int) async throws {
  let http = HeldHTTP()
  let map = model(http)
  let first = await begin { await map.addStop(.typed("kroon")) == .found }
  try await http.held.reach(1)
  let second = await begin { await map.addStop(.typed("kroon")) == .found }
  let calls = [first, second]
  calls[cancelled].cancel()
  // Time for the cancelling to arrive; nothing may come of it.
  try await Task.sleep(for: .milliseconds(20))
  await http.held.release(0, .success(found("Kroon")))

  #expect(await calls[cancelled].value == false)
  #expect(await calls[1 - cancelled].value)
  #expect(map.stops.count == 1)
  #expect(await http.held.cancelled.isEmpty)
}

// Such a call changes nothing anyway, so it does not ask a service either.
@MainActor @Test(.timeLimit(.minutes(1))) func anAlreadyCancelledCallAsksNothing() async throws {
  let finder = CountingFinder()
  let map = model(finder: finder)
  // Both run on the main actor, so the task has not started when it is cancelled.
  let call = Task { await map.findLocation() }
  call.cancel()
  await call.value
  try await Task.sleep(for: .milliseconds(50))
  #expect(await finder.count.value == 0)
  #expect(map.status == .loading)
}

@MainActor @Test func aBreakIsAStopWithItsOwnId() {
  let map = model()
  let cafe = place("cafe")
  map.addBreak(cafe)
  map.addBreak(cafe)
  #expect(map.stops.map(\.kind) == [.rest, .rest])
  #expect(map.stops.map(\.coordinate) == [cafe.coordinate, cafe.coordinate])
  #expect(Set(map.stops.map(\.id)).count == 2)
  #expect(map.stops.allSatisfy { $0.id.hasPrefix("cafe/") })
}

@MainActor @Test func stopsMoveUpAndGo() throws {
  let map = model()
  for name in ["a", "b", "c"] { map.addBreak(place(name)) }
  let ids = map.stops.map(\.id)
  try #require(ids.count == 3)

  map.moveStopUp(id: ids[0])
  map.moveStopUp(id: "unknown")
  #expect(map.stops.map(\.name) == ["a", "b", "c"])
  map.moveStopUp(id: ids[2])
  #expect(map.stops.map(\.name) == ["a", "c", "b"])
  map.removeStop(id: ids[0])
  map.removeStop(id: "unknown")
  #expect(map.stops.map(\.name) == ["c", "b"])
}

@MainActor @Test func theMapKeepsAllPointsAboveThePanel() async throws {
  let map = await located()
  // Nothing to show yet.
  map.panelHeight = 200
  #expect(map.camera == .zoom(home, span: 0.02))

  let a = place("a", latitude: 52.3)
  let b = place("b", latitude: 52.4)
  let last = place("end", latitude: 52.5)
  map.addBreak(a)
  #expect(map.camera == .fit([home, a.coordinate]))
  map.chooseDestination(last)
  #expect(map.destination == last)
  #expect(map.camera == .fit([home, a.coordinate, last.coordinate]))
  map.addBreak(b)
  map.panelHeight = 300
  #expect(map.camera == .fit([home, a.coordinate, b.coordinate, last.coordinate]))
  try #require(map.stops.count == 2)
  map.moveStopUp(id: map.stops[1].id)
  #expect(map.camera == .fit([home, b.coordinate, a.coordinate, last.coordinate]))
  map.removeStop(id: map.stops[0].id)
  #expect(map.camera == .fit([home, a.coordinate, last.coordinate]))
  #expect(map.routePoints == [home, a.coordinate, last.coordinate])
}

@MainActor @Test func whatLiesOverTheMapIsThePanelOrTheDriveBar() async {
  let map = await located()
  map.panelHeight = 300
  map.driveBarHeight = 104
  #expect(map.covered == 300)
  map.addBreak(place("a", latitude: 52.3))
  #expect(await map.startRoute())
  #expect(map.covered == 104)
  map.stopRoute()
  #expect(map.covered == 300)
}

// MARK: - Driving

@MainActor @Test func noRouteWithoutALocation() async {
  let http = FakeHTTP { _ in carRoute }
  let map = model(http)
  map.addBreak(place("a"))
  #expect(await map.startRoute() == false)
  #expect(!map.isDriving)
  #expect(await http.requests.isEmpty)
}

@MainActor @Test func aFailedRouteDoesNotStartDriving() async {
  let map = await located(FakeHTTP { _ in throw Down() })
  map.addBreak(place("a"))
  let camera = map.camera
  #expect(await map.startRoute() == false)
  #expect(!map.isDriving)
  #expect(map.route == nil)
  #expect(map.camera == camera)
}

@MainActor @Test func theRouteGoesPastAllPoints() async throws {
  let http = FakeHTTP { _ in carRoute }
  let map = await located(http)
  map.addBreak(place("a", latitude: 52.3))
  map.chooseDestination(place("end", latitude: 52.5))
  #expect(await map.startRoute())

  let url = try #require(await http.urls.last)
  #expect(url.contains("/5.11,52.0894;5.3,52.3;5.3,52.5?"))
  #expect(map.isDriving && !map.hasArrived)
  #expect(map.route?.path == [home, end])
  #expect(!map.routeIsForTrucks)
  #expect(map.drivenKm == 0)
  #expect(map.truckPosition == home)
  #expect(map.remainingMin == 10)
  #expect(map.camera == .follow(home, heading: map.truckHeading))
}

@MainActor @Test func aRouteFromOurServerIsForTrucks() async {
  // Two points, in the format with 6 decimals.
  let answer = json(
    #"{"routes":[{"distance":1,"duration":1,"geometry":"_p~iF~ps|U_ulLnnqC"}]}"#)
  let map = model(FakeHTTP { _ in answer }, server: OwnServer(url: URL(string: "http://route.test")!))
  await map.findLocation()
  #expect(await map.startRoute())
  #expect(map.routeIsForTrucks)
  map.stopRoute()
  #expect(!map.routeIsForTrucks)
}

@MainActor @Test(.timeLimit(.minutes(1))) func twoStartsAskForOneRoute() async throws {
  let http = HeldHTTP()
  let map = await located(http)
  let first = await begin { await map.startRoute() }
  try await http.held.reach(1)
  let second = await begin { await map.startRoute() }
  await http.held.release(0, .success(carRoute))

  #expect(await first.value)
  #expect(await second.value)
  #expect(map.isDriving)
  #expect(await http.held.items.count == 1)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aCancelledStartDoesNotDrive() async throws {
  // Answers although it was cancelled.
  let http = HeldHTTP(held: Held(cancellable: false))
  let map = await located(http)
  let call = await begin { await map.startRoute() }
  try await http.held.reach(1)
  call.cancel()
  await http.held.release(0, .success(carRoute))

  #expect(await call.value == false)
  #expect(!map.isDriving)
  #expect(map.camera == .zoom(home, span: 0.02))
}

@MainActor @Test func theTruckDrivesToTheEndAndStaysThere() async throws {
  let map = await located()
  map.drive(for: 0.2)
  #expect(map.drivenKm == 0)
  #expect(await map.startRoute())
  let total = try #require(map.route?.totalKm)

  for _ in 1...4 { map.drive(for: 0.2) }
  #expect(abs(map.drivenKm - 4 * Simulation.km(in: 0.2)) < 1e-9)
  #expect(abs(map.remainingKm - total / 2) < 1e-9)
  #expect(abs(map.remainingMin - 5) < 1e-9)
  #expect(!map.hasArrived)
  let halfway = try #require(map.truckPosition)
  #expect(abs(halfway.latitude - (home.latitude + end.latitude) / 2) < 1e-9)
  #expect(map.camera == .follow(halfway, heading: map.truckHeading))

  for _ in 1...10 { map.drive(for: 0.2) }
  #expect(map.hasArrived)
  #expect(map.isDriving)
  #expect(map.remainingKm == 0)
  #expect(map.remainingMin == 0)
  #expect(map.truckPosition == end)
  #expect(map.camera == .follow(end, heading: map.truckHeading))
  // Not further than the step that got there.
  #expect(map.drivenKm < total + Simulation.km(in: 0.2))
}

@MainActor @Test func theMapDoesNotZoomOutWhileDriving() async {
  let map = await located()
  map.addBreak(place("a"))
  #expect(await map.startRoute())
  map.panelHeight = 100
  #expect(map.camera == .follow(home, heading: map.truckHeading))
}

@MainActor @Test func stoppingKeepsThePlanAndShowsItAgain() async {
  let map = await located()
  map.panelHeight = 200
  let a = place("a", latitude: 52.3)
  let last = place("end", latitude: 52.5)
  map.addBreak(a)
  map.chooseDestination(last)
  let stops = map.stops
  #expect(await map.startRoute())
  map.drive(for: 0.2)
  map.stopRoute()

  #expect(!map.isDriving && !map.hasArrived)
  #expect(map.route == nil)
  #expect(map.stops == stops)
  #expect(map.destination == last)
  #expect(map.truckPosition == home)
  #expect(map.remainingKm == 0 && map.remainingMin == 0)
  #expect(map.camera == .fit([home, a.coordinate, last.coordinate]))

  // A new start begins at the start.
  #expect(await map.startRoute())
  #expect(map.drivenKm == 0)
}

#if DEBUG
  @MainActor @Test func inACaptureTheDriveHoldsStill() async {
    let map = await located()
    map.captureDrivenKm = 0.5
    #expect(await map.startRoute())
    map.drive(for: 0.2)
    #expect(map.drivenKm == 0.5)
    #expect(map.camera == map.truckPosition.map { .follow($0, heading: map.truckHeading) })
    #expect(map.truckPosition != home)
  }
#endif
