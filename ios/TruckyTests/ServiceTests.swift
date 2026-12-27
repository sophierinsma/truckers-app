import CoreLocation
import Foundation
import Testing
@testable import Trucky

// The names and the query come from the original (src/route). No test uses the network.

private let utrecht = Coordinate(latitude: 52.0894, longitude: 5.11)
private let server = OwnServer(url: URL(string: "http://route.test:8003")!)
private let userAgent = "TruckersApp/0.1 (prototype)"
private let badAnswers = ["{}", "[]", "<!DOCTYPE html><html>Bad gateway</html>", ""]

private final class BundleMarker {}

func fixture(_ name: String) throws -> Data {
  let url = try #require(
    Bundle(for: BundleMarker.self).url(forResource: name, withExtension: "json"), "\(name)")
  return try Data(contentsOf: url)
}

private func body(_ request: URLRequest) -> String {
  String(decoding: request.httpBody ?? Data(), as: UTF8.self)
}

// MARK: - HTTP

/// Answers with the status in the address, or never for status 0.
private final class StubProtocol: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}

  override func startLoading() {
    let status = Int(request.url!.lastPathComponent)!
    guard status > 0 else { return }
    let response = HTTPURLResponse(
      url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data("answer".utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
}

private func stubbedWeb() -> WebHTTP {
  let configuration = URLSessionConfiguration.ephemeral
  configuration.protocolClasses = [StubProtocol.self]
  return WebHTTP(session: URLSession(configuration: configuration))
}

private func stubRequest(_ status: Int) -> URLRequest {
  URLRequest(url: URL(string: "http://stub.test/\(status)")!)
}

@Test(arguments: [200, 204, 299]) func aGoodStatusGivesTheData(status: Int) async throws {
  let data = try await stubbedWeb().data(for: stubRequest(status))
  #expect(data == Data("answer".utf8))
}

@Test(arguments: [199, 300, 400, 404, 500, 503]) func anyOtherStatusThrows(status: Int) async {
  await #expect(throws: HTTPStatusError(status: status)) {
    try await stubbedWeb().data(for: stubRequest(status))
  }
}

@Test(.timeLimit(.minutes(1))) func noAnswerEndsAtTheTimeout() async {
  var request = stubRequest(0)
  request.timeoutInterval = 0.1
  await #expect(throws: URLError.self) { try await stubbedWeb().data(for: request) }
}

@Test(.timeLimit(.minutes(1))) func cancellingEndsARequest() async throws {
  var request = stubRequest(0)
  request.timeoutInterval = 3600
  let data = Task { [request] in try await stubbedWeb().data(for: request) }
  try await Task.sleep(for: .milliseconds(50))
  data.cancel()
  await #expect(throws: (any Error).self) { try await data.value }
}

// The original stops after this time in all, not only when nothing comes in.
@Test(.timeLimit(.minutes(1))) func theDeadlineStopsWorkThatGoesOn() async {
  await #expect(throws: URLError(.timedOut)) {
    try await withDeadline(0.05) {
      while true { try await Task.sleep(for: .milliseconds(5)) }
    }
  }
}

@Test(arguments: [
  (nil, nil), ("", nil), ("http://", nil), ("https://", nil),
  ("http://localhost:8003", "http://localhost:8003"),
  ("https://route.example", "https://route.example"),
] as [(String?, String?)]) func anEmptyServerSettingMeansNoServer(value: String?, url: String?) {
  #expect(Bundle.routingServer(from: value, key: nil)?.url.absoluteString == url)
}

@Test(arguments: [(nil, nil), ("", nil), ("abc", "abc")] as [(String?, String?)])
func anEmptyKeySettingMeansNoKey(value: String?, key: String?) {
  #expect(Bundle.routingServer(from: "https://route.example", key: value)?.key == key)
}

// The key opens our own server. The other services have no business with it.
@Test func theKeyGoesToOurOwnServerOnly() async throws {
  let ours = OwnServer(url: URL(string: "https://route.test")!, key: "s3cret")
  // Our server is down, so all the others are asked too.
  let http = FakeHTTP { _ in throw HTTPStatusError(status: 503) }
  _ = try? await Router(http: http, server: ours).route(through: [utrecht, utrecht])
  _ = try? await TruckStops(http: http, server: ours).near(utrecht)
  _ = try? await PlaceSearch(http: http, geocoder: FakeGeocoder()).find("Domplein", near: utrecht)

  let requests = await http.requests
  #expect(
    requests.map { $0.url!.host()! } == [
      "route.test", "router.project-osrm.org", "route.test", "overpass-api.de",
      "overpass.private.coffee", "photon.komoot.io",
    ])
  for request in requests {
    let isOurs = request.url!.host() == "route.test"
    #expect(request.value(forHTTPHeaderField: "X-Api-Key") == (isOurs ? "s3cret" : nil))
    #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
    #expect(!"\(request.url!)".contains("s3cret"))
  }
}

@Test func withoutAKeyNoneIsSent() async {
  let http = FakeHTTP { _ in throw Down() }
  _ = try? await Router(http: http, server: server).route(through: [utrecht, utrecht])
  #expect(await http.requests.first?.value(forHTTPHeaderField: "X-Api-Key") == nil)
}

@Test func theFixturesAreNotInTheApp() {
  #expect(Bundle.main.url(forResource: "server-route", withExtension: "json") == nil)
  #expect(Bundle.main.url(forResource: "overpass", withExtension: "json") == nil)
}

// MARK: - Search

private func photon(_ properties: String, at coordinates: String = "[5.12, 52.09]") -> Data {
  json(
    """
    {"features":[{"geometry":{"coordinates":\(coordinates)},"properties":{\(properties)}}]}
    """)
}

private let nothing = json(#"{"type":"FeatureCollection","features":[]}"#)
private let geocoded = Place(id: "1", name: "Apple", coordinate: utrecht, kind: .stop)

@Test func asksPhotonNearTheDriver() async throws {
  let answer = try fixture("photon")
  let http = FakeHTTP { _ in answer }
  let geocoder = FakeGeocoder()
  let search = PlaceSearch(http: http, geocoder: geocoder)
  let place = try #require(try await search.find("Domplein, Utrecht", near: utrecht))

  #expect(place.name == "Domplein, Utrecht")
  #expect(place.coordinate == Coordinate(latitude: 52.0910551, longitude: 5.1219044))
  #expect(place.kind == .stop)
  #expect(place.id.hasPrefix("W/7010307/"))
  #expect(
    await http.urls == [
      "https://photon.komoot.io/api/?q=Domplein%2C%20Utrecht&limit=1&lat=52.0894&lon=5.11"
    ])
  let request = try #require(await http.requests.first)
  #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
  #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
  #expect(request.timeoutInterval == 10)
  #expect(await geocoder.asked.isEmpty)
}

@Test func withoutAPositionPhotonGetsNone() async throws {
  let http = FakeHTTP { _ in nothing }
  _ = try await PlaceSearch(http: http, geocoder: FakeGeocoder()).find("a&b=c+d #é", near: nil)
  #expect(await http.urls == ["https://photon.komoot.io/api/?q=a%26b%3Dc%2Bd%20%23%C3%A9&limit=1"])
}

@Test func triesAgainWithASpaceThenAsksApple() async throws {
  let http = FakeHTTP { _ in nothing }
  let geocoder = FakeGeocoder(geocoded)
  let place = try await PlaceSearch(http: http, geocoder: geocoder).find("eetcafe55", near: nil)

  #expect(place == geocoded)
  #expect(
    await http.urls == [
      "https://photon.komoot.io/api/?q=eetcafe55&limit=1",
      "https://photon.komoot.io/api/?q=eetcafe%2055&limit=1",
    ])
  // Apple gets the text as typed.
  #expect(await geocoder.asked == ["eetcafe55"])
}

@Test func anErrorMovesOnToTheNextStep() async throws {
  let http = FakeHTTP { request in
    if request.url!.absoluteString.contains("q=eetcafe55") { throw Down() }
    return photon(#""name":"Eetcafé 55","city":"Bolsward""#)
  }
  let search = PlaceSearch(http: http, geocoder: FakeGeocoder())
  let place = try await search.find("eetcafe55", near: nil)
  #expect(place?.name == "Eetcafé 55, Bolsward")
  #expect(await http.requests.count == 2)
}

@Test func nothingFoundGivesNil() async throws {
  let http = FakeHTTP { _ in throw Down() }
  let geocoder = FakeGeocoder(error: Down())
  let place = try await PlaceSearch(http: http, geocoder: geocoder).find("Qzxvq 999", near: utrecht)
  #expect(place == nil)
  // It has its space already, so Photon is asked once.
  #expect(await http.requests.count == 1)
  #expect(await geocoder.asked == ["Qzxvq 999"])
}

@Test(arguments: [
  (#""name":"Eetcafé 55","street":"Markt","city":"Bolsward""#, "Eetcafé 55, Bolsward"),
  (#""street":"Stationsweg","housenumber":"1","city":"Utrecht""#, "Stationsweg 1, Utrecht"),
  (#""street":"Stationsweg""#, "Stationsweg"),
  // Without a name and a street: the typed text.
  (#""housenumber":null,"city":"Bolsward""#, "De Kade van Dam, Bolsward"),
  ("", "De Kade van Dam"),
  // No city twice.
  (#""name":"Utrecht","city":"Utrecht""#, "Utrecht"),
  (#""name":"Domplein","city":"""#, "Domplein"),
]) func namesAsTheOriginal(properties: String, name: String) async throws {
  let http = FakeHTTP { _ in photon(properties) }
  let search = PlaceSearch(http: http, geocoder: FakeGeocoder())
  #expect(try await search.find("de kade van DAM", near: nil)?.name == name)
}

// The second try names the place after the text it sent.
@Test func theNameFollowsTheSpacedText() async throws {
  let http = FakeHTTP { request in
    request.url!.absoluteString.contains("q=kade5") ? nothing : photon("")
  }
  let search = PlaceSearch(http: http, geocoder: FakeGeocoder())
  #expect(try await search.find("kade5", near: nil)?.name == "Kade 5")
}

@Test(arguments: badAnswers + [
  #"{"features":null}"#,
  #"{"features":[{}]}"#,
  #"{"features":[{"geometry":{"coordinates":null},"properties":{}}]}"#,
  #"{"features":[{"geometry":{"coordinates":[null,null]},"properties":{}}]}"#,
  #"{"features":[{"geometry":{"coordinates":[5.1]},"properties":{}}]}"#,
]) func aBadPhotonAnswerGoesOnToApple(answer: String) async throws {
  let http = FakeHTTP { _ in json(answer) }
  let search = PlaceSearch(http: http, geocoder: FakeGeocoder(geocoded))
  #expect(try await search.find("Domplein", near: nil) == geocoded)
}

@Test(.timeLimit(.minutes(1))) func aCancelledSearchStopsAtOnce() async throws {
  let http = HeldHTTP()
  let geocoder = FakeGeocoder(geocoded)
  let search = Task { try await PlaceSearch(http: http, geocoder: geocoder).find("kade5", near: nil) }
  try await http.held.reach(1)
  search.cancel()

  #expect(try await search.value == nil)
  #expect(await http.held.cancelled == [0])
  #expect(await http.held.items.count == 1)
  #expect(await geocoder.asked.isEmpty)
}

/// What the services say without internet, or with too little of it.
private let withoutInternet: [any Error] = [
  URLError(.notConnectedToInternet), URLError(.networkConnectionLost), URLError(.timedOut),
  URLError(.dataNotAllowed), URLError(.cannotFindHost),
]

@Test(arguments: withoutInternet, [CLError(.network) as any Error, Down()])
func withoutInternetTheSearchSaysSo(photon: any Error, apple: any Error) async {
  let http = FakeHTTP { _ in throw photon }
  let search = PlaceSearch(http: http, geocoder: FakeGeocoder(error: apple))
  await #expect(throws: NoConnection.self) { try await search.find("Domplein", near: nil) }
}

// One of the two has looked, so there is a connection and no such address.
@Test func anAnswerFromOneOfTheTwoIsAConnection() async throws {
  let offline = FakeHTTP { _ in throw URLError(.cannotConnectToHost) }
  for geocoder in [FakeGeocoder(), FakeGeocoder(error: CLError(.geocodeFoundNoResult))] {
    #expect(try await PlaceSearch(http: offline, geocoder: geocoder).find("Q", near: nil) == nil)
  }
  // Apple also says "network" when it is asked too often.
  let busy = FakeGeocoder(error: CLError(.network))
  let empty = FakeHTTP { _ in nothing }
  #expect(try await PlaceSearch(http: empty, geocoder: busy).find("Q", near: nil) == nil)
  let refusing = FakeHTTP { _ in throw HTTPStatusError(status: 503) }
  #expect(try await PlaceSearch(http: refusing, geocoder: busy).find("Q", near: nil) == nil)
  // An answer nobody can read is an answer too.
  for answer in ["<html>", #"{"features":[{"geometry":{"coordinates":[5.1]},"properties":{}}]}"#] {
    let garbled = FakeHTTP { request in
      if request.url!.absoluteString.contains("q=kade5") { return json(answer) }
      throw URLError(.networkConnectionLost)
    }
    #expect(try await PlaceSearch(http: garbled, geocoder: busy).find("kade5", near: nil) == nil)
  }
  // The connection came back during the search.
  let later = FakeHTTP { request in
    if request.url!.absoluteString.contains("q=kade5") { throw URLError(.networkConnectionLost) }
    return nothing
  }
  #expect(try await PlaceSearch(http: later, geocoder: busy).find("kade5", near: nil) == nil)
}

// MARK: - Truck stops

/// The query of the original, spaces and all.
private let query = """

      [out:json][timeout:25];
      (
        nwr["highway"="services"](around:25000,52.0894,5.11);
        nwr["amenity"="truck_stop"](around:25000,52.0894,5.11);
        nwr["amenity"~"^(restaurant|cafe|fast_food|fuel)$"]["hgv"~"^(yes|designated)$"](around:25000,52.0894,5.11);
      );
      out center 60;
    
  """

/// Without the third one of the original, in Russia: these get to see where the driver is.
private let overpassServers = [
  "https://overpass-api.de/api/interpreter",
  "https://overpass.private.coffee/api/interpreter",
]

private let oneStop = json(
  #"{"elements":[{"type":"node","id":7,"lat":52.1,"lon":5.1,"tags":{"name":"De Kroon"}}]}"#)

/// Never reaches the next server: for tests where only errors may do that.
@Sendable private func never(_: Duration) async throws {
  try await Task.sleep(for: .seconds(3600))
}

@Test func ourServerIsAskedFirst() async throws {
  let answer = try fixture("server-truck-stops")
  let http = FakeHTTP { _ in answer }
  let places = try await TruckStops(http: http, server: server).near(utrecht)

  #expect(places.map(\.name) == ["TotalEnergies Truck Atoomweg", "Voordaan", "Nijpoort", "De Forten"])
  #expect(places.first?.id == "node/5086840086")
  #expect(places.first?.coordinate == Coordinate(latitude: 52.106242, longitude: 5.065641))
  #expect(await http.urls == ["http://route.test:8003/truck-stops?lat=52.0894&lon=5.11"])
  let request = try #require(await http.requests.first)
  #expect(request.timeoutInterval == 5)
  #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
}

@Test func ourServersListFollowsTheSameRules() async throws {
  // Farthest first, one without a name, and more than fit.
  let places = (1...20).reversed().map { i in
    #"{"id":"n\#(i)","name":"\#(i == 2 ? "" : "Stop \(i)")","lat":\#(52.0894 + Double(i) / 1000),"lon":5.11}"#
  }
  let answer = json(#"{"places":[\#(places.joined(separator: ","))]}"#)
  let http = FakeHTTP { _ in answer }
  let found = try await TruckStops(http: http, server: server).near(utrecht)
  #expect(found.map(\.name) == ([1] + Array(3...16)).map { "Stop \($0)" })
}

@Test(arguments: badAnswers + [
  #"{"places":[]}"#,
  #"{"places":null}"#,
  #"{"places":[{"id":"node/1","name":"X","lat":null,"lon":null}]}"#,
  #"{"places":[{"id":"node/1","name":"","lat":52,"lon":5}]}"#,
]) func ourServerWithoutAListMeansOverpass(answer: String) async throws {
  let http = FakeHTTP { request in request.url!.host() == "route.test" ? json(answer) : oneStop }
  let places = try await TruckStops(http: http, server: server, pause: never).near(utrecht)
  #expect(places.map(\.name) == ["De Kroon"])
  #expect(await http.urls.last == overpassServers[0])
  #expect(await http.requests.count == 2)
}

@Test func ourServerDownMeansOverpass() async throws {
  let http = FakeHTTP { request in
    if request.url!.host() == "route.test" { throw HTTPStatusError(status: 503) }
    return oneStop
  }
  let places = try await TruckStops(http: http, server: server, pause: never).near(utrecht)
  #expect(places.map(\.id) == ["node/7"])
}

@Test func overpassGetsTheQueryOfTheOriginal() async throws {
  let http = FakeHTTP { _ in oneStop }
  _ = try await TruckStops(http: http, server: nil, pause: never).near(utrecht)

  let request = try #require(await http.requests.first)
  #expect(await http.urls == [overpassServers[0]])
  #expect(request.httpMethod == "POST")
  #expect(request.timeoutInterval == 20)
  #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
  #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
  #expect(
    request.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
  #expect(body(request).hasPrefix("data=%0A%20%20%20%20%5Bout%3Ajson%5D"))
  #expect(body(request).dropFirst(5).removingPercentEncoding == query)
}

@Test func areasUseTheirCenterAndNamelessPlacesAreLeftOut() async throws {
  let answer = try fixture("overpass")
  let http = FakeHTTP { _ in answer }
  let places = try await TruckStops(http: http, server: nil, pause: never).near(utrecht)

  #expect(places.map(\.name) == ["TotalEnergies Truck Atoomweg", "Lingehorst", "Bisde", "TinQ"])
  let bisde = try #require(places.first { $0.name == "Bisde" })
  #expect(bisde.id == "way/57375235")
  #expect(bisde.coordinate == Coordinate(latitude: 51.9119161, longitude: 5.1792185))
  #expect(bisde.kind == .stop)
}

@Test func nearestFirstAndAtMostFifteen() async throws {
  // Farthest first, and the odd ones without a name.
  let elements = (1...40).reversed().map { i in
    let tags = i.isMultiple(of: 2) ? #","tags":{"name":"Stop \#(i)"}"# : #","tags":{}"#
    return #"{"type":"node","id":\#(i),"lat":\#(52.0894 + Double(i) / 1000),"lon":5.11\#(tags)}"#
  }
  let answer = json(#"{"elements":[\#(elements.joined(separator: ","))]}"#)
  let http = FakeHTTP { _ in answer }
  let places = try await TruckStops(http: http, server: nil, pause: never).near(utrecht)
  #expect(places.map(\.name) == (1...15).map { "Stop \($0 * 2)" })
}

@Test(arguments: [
  #"{"elements":[]}"#,
  #"{"elements":[{"type":"node","id":1,"lat":null,"lon":null,"tags":{"name":"X"}}]}"#,
  #"{"elements":[{"type":"way","id":1,"center":null,"tags":null}]}"#,
]) func anAreaWithoutStopsGivesAnEmptyList(answer: String) async throws {
  let http = FakeHTTP { _ in json(answer) }
  let places = try await TruckStops(http: http, server: nil, pause: never).near(utrecht)
  #expect(places.isEmpty)
  #expect(await http.requests.count == 1)
}

@Test(.timeLimit(.minutes(1)), arguments: badAnswers + [#"{"elements":null}"#])
func whenEveryOverpassServerAnswersBadlyItThrows(answer: String) async {
  let http = FakeHTTP { _ in json(answer) }
  await #expect(throws: (any Error).self) {
    try await TruckStops(http: http, server: nil, pause: never).near(utrecht)
  }
  #expect(await http.urls == overpassServers)
}

private typealias Timers = Held<Duration, Void>

private func stagger(
  _ http: HeldHTTP, _ timers: Timers, server: OwnServer? = nil
) -> Task<[Place], any Error> {
  Task {
    try await TruckStops(http: http, server: server) { try await timers.hold($0) }.near(utrecht)
  }
}

@Test(.timeLimit(.minutes(1))) func theSecondServerStartsThreeSecondsAfterTheFirst() async throws {
  let http = HeldHTTP()
  let timers = Timers()
  let find = stagger(http, timers)
  try await http.held.reach(1)
  try await timers.reach(1)
  #expect(await timers.items == [.seconds(3)])
  #expect(await http.held.items.count == 1)

  await timers.release(0, .success(()))
  try await http.held.reach(2)
  #expect(await http.held.items.map { $0.url!.absoluteString } == overpassServers)

  // The first good answer wins, also from a server that started later.
  await http.held.release(1, .success(oneStop))
  #expect(try await find.value.map(\.name) == ["De Kroon"])
  #expect(await http.held.cancelled == [0])
}

@Test(.timeLimit(.minutes(1))) func aQuickAnswerAsksOneServer() async throws {
  let http = HeldHTTP()
  let find = stagger(http, Timers())
  try await http.held.reach(1)
  await http.held.release(0, .success(oneStop))
  _ = try await find.value
  #expect(await http.held.items.count == 1)
}

@Test(.timeLimit(.minutes(1))) func anErrorStartsTheSecondServerAtOnce() async throws {
  let http = HeldHTTP()
  let timers = Timers()
  let find = stagger(http, timers)
  try await http.held.reach(1)
  try await timers.reach(1)

  await http.held.release(0, .failure(Down()))
  try await http.held.reach(2)
  // The time of the failed server no longer counts, and no server is asked twice.
  await timers.release(0, .success(()))
  try await Task.sleep(for: .milliseconds(50))
  #expect(await http.held.items.count == 2)

  await http.held.release(1, .success(oneStop))
  #expect(try await find.value.count == 1)
}

@Test(.timeLimit(.minutes(1))) func aCancelledListStopsEveryRequest() async throws {
  let http = HeldHTTP()
  let timers = Timers()
  let find = stagger(http, timers)
  try await http.held.reach(1)
  try await timers.reach(1)
  await timers.release(0, .success(()))
  try await http.held.reach(2)
  find.cancel()

  await #expect(throws: CancellationError.self) { try await find.value }
  #expect(await http.held.cancelled == [0, 1])
  #expect(await http.held.items.count == 2)
}

@Test(.timeLimit(.minutes(1))) func cancellingDuringOurServerAsksNoOneElse() async throws {
  let http = HeldHTTP()
  let find = stagger(http, Timers(), server: server)
  try await http.held.reach(1)
  find.cancel()

  await #expect(throws: CancellationError.self) { try await find.value }
  #expect(await http.held.cancelled == [0])
  #expect(await http.held.items.count == 1)
}

// MARK: - Route

private let stops = [
  utrecht,
  Coordinate(latitude: 52.0910551, longitude: 5.1219044),
  Coordinate(latitude: 52.0781, longitude: 5.146),
]

private struct Points: Decodable {
  var count: Int
  var first: [[Double]]
  var last: [[Double]]
}

@Test func decodesTheShapeOfARealRoute() async throws {
  let answer = try fixture("server-route")
  let points = try JSONDecoder().decode(Points.self, from: fixture("server-route-points"))
  let http = FakeHTTP { _ in answer }
  let route = try await Router(http: http, server: server).route(through: stops)

  #expect(route.forTrucks)
  #expect(abs(route.distanceKm - 155.947172) < 1e-9)
  #expect(abs(route.durationMin - 7460.142 / 60) < 1e-9)
  #expect(route.path.count == points.count)
  // The file has longitude first.
  let expected = points.first + points.last
  let got = route.path.prefix(points.first.count) + route.path.suffix(points.last.count)
  #expect(expected.count == 40)
  for (point, lonLat) in zip(got, expected) {
    #expect(abs(point.longitude - lonLat[0]) < 1e-6 && abs(point.latitude - lonLat[1]) < 1e-6)
  }
}

@Test func decodesTheExampleOfTheFormat() {
  // Google's example, which has 5 decimals: read with 6 it is ten times smaller.
  let path = decodePolyline6("_p~iF~ps|U_ulLnnqC_mqNvxq`@")
  let expected = [(3.85, -12.02), (4.07, -12.095), (4.3252, -12.6453)]
  #expect(path.count == 3)
  for (point, (latitude, longitude)) in zip(path, expected) {
    #expect(abs(point.latitude - latitude) < 1e-9 && abs(point.longitude - longitude) < 1e-9)
  }
}

@Test(arguments: [
  "", "_", "_p~iF", "_p~iF~ps|", " ", "<html>", "~~~~~~~~~~~~~~~~~~~~~~~~", "é",
]) func aBrokenShapeGivesNoPoints(shape: String) {
  #expect(decodePolyline6(shape).isEmpty)
}

@Test func asksOurServerForATruckRoute() async throws {
  let answer = try fixture("server-route")
  let http = FakeHTTP { _ in answer }
  _ = try await Router(http: http, server: server, language: "nl-NL").route(through: stops)

  #expect(await http.urls == ["http://route.test:8003/route"])
  let request = try #require(await http.requests.first)
  #expect(request.httpMethod == "POST")
  #expect(request.timeoutInterval == 20)
  #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
  #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
  let sent = try #require(
    JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? NSDictionary)
  let expected: NSDictionary = [
    "costing": "truck", "format": "osrm", "shape_format": "polyline6",
    "locations": [
      ["lat": 52.0894, "lon": 5.11], ["lat": 52.0910551, "lon": 5.1219044],
      ["lat": 52.0781, "lon": 5.146],
    ],
    "costing_options": [
      "truck": [
        "height": 4.0, "width": 2.55, "length": 16.5, "weight": 40, "axle_load": 11.5,
        "axle_count": 5, "top_speed": 90,
      ]
    ],
    "banner_instructions": true, "language": "nl-NL",
    "filters": ["action": "include", "attributes": ["shape_attributes.speed_limit"]],
  ]
  #expect(sent == expected)
}

private func checkCarRoute(_ route: Route, _ requests: [URLRequest]) throws {
  #expect(!route.forTrucks)
  #expect(abs(route.distanceKm - 7.3089) < 1e-9)
  #expect(abs(route.durationMin - 1077.4 / 60) < 1e-9)
  #expect(route.path.count == 5)
  #expect(route.path.first == Coordinate(latitude: 52.088754, longitude: 5.108133))
  let request = try #require(requests.last)
  #expect(
    request.url?.absoluteString
      == "https://router.project-osrm.org/route/v1/driving/5.11,52.0894;5.1219044,52.0910551;5.146,52.0781?overview=full&geometries=geojson"
  )
  #expect(request.httpMethod == "GET")
  #expect(request.timeoutInterval == 20)
  #expect(request.value(forHTTPHeaderField: "User-Agent") == userAgent)
}

@Test func withoutAServerOsrmGivesACarRoute() async throws {
  let answer = try fixture("osrm")
  let http = FakeHTTP { _ in answer }
  let route = try await Router(http: http, server: nil).route(through: stops)
  try checkCarRoute(route, await http.requests)
  #expect(await http.requests.count == 1)
}

private let badRoutes = badAnswers + [
  #"{"routes":[]}"#,
  #"{"routes":null}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":null}]}"#,
  #"{"routes":[{"distance":null,"duration":null,"geometry":"_p~iF~ps|U"}]}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":""}]}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":{"coordinates":null}}]}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":{"coordinates":[]}}]}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":{"coordinates":[[null,null]]}}]}"#,
  #"{"routes":[{"distance":1,"duration":1,"geometry":{"coordinates":[[5]]}}]}"#,
]

@Test(arguments: badRoutes) func aBadAnswerOfOurServerMeansACarRoute(answer: String) async throws {
  let osrm = try fixture("osrm")
  let http = FakeHTTP { request in request.url!.host() == "route.test" ? json(answer) : osrm }
  let route = try await Router(http: http, server: server).route(through: stops)
  try checkCarRoute(route, await http.requests)
  #expect(await http.requests.count == 2)
}

// An error status, or no answer in time.
@Test(arguments: [HTTPStatusError(status: 400) as any Error, URLError(.timedOut)])
func ourServerDownMeansACarRoute(error: any Error) async throws {
  let osrm = try fixture("osrm")
  let http = FakeHTTP { request in
    if request.url!.host() == "route.test" { throw error }
    return osrm
  }
  let route = try await Router(http: http, server: server).route(through: stops)
  try checkCarRoute(route, await http.requests)
}

@Test(arguments: badRoutes) func aBadAnswerOfOsrmThrows(answer: String) async {
  let http = FakeHTTP { _ in json(answer) }
  await #expect(throws: (any Error).self) {
    try await Router(http: http, server: nil).route(through: stops)
  }
}

@Test(.timeLimit(.minutes(1))) func aCancelledRouteAsksNoOneElse() async throws {
  let http = HeldHTTP()
  let route = Task { try await Router(http: http, server: server).route(through: stops) }
  try await http.held.reach(1)
  route.cancel()

  await #expect(throws: CancellationError.self) { try await route.value }
  #expect(await http.held.cancelled == [0])
  #expect(await http.held.items.count == 1)
}
