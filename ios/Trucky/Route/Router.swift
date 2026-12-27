import Foundation

/// A calculated route over the roads.
struct Route: Equatable, Sendable {
  /// All the points of the line on the map.
  var path: [Coordinate]
  var distanceKm: Double
  var durationMin: Double
  /// True if the route takes truck rules into account.
  var forTrucks: Bool
  // The rest comes from our own server only. The numbers count the points of the path.
  var maneuvers: [Maneuver] = []
  /// For each piece between two points how fast a truck may drive there, in km/h, or nil when
  /// that is not known.
  var limits: [Double?] = []
  /// Where each planned place after the start is.
  var legEnds: [Int] = []
  var shortStops: [ShortStop] = []

  /// Where the truck goes for each of these places: the place, or where the route ends before it.
  func goals(_ places: [Coordinate]) -> [Coordinate] {
    guard legEnds.count == places.count else { return places }
    var goals = places
    for stop in shortStops where places.indices.contains(stop.place) {
      goals[stop.place] = path[legEnds[stop.place]]
    }
    return goals
  }
}

/// A planned place the truck does not come to, because it could not leave it without turning round
/// on the road, or because the street is closed to trucks.
struct ShortStop: Equatable, Sendable {
  enum Reason: String, Sendable { case deadEnd = "dead_end", closed }

  /// Which of the planned places after the start.
  var place: Int
  /// How far before it the route stops. 0: it does go there, for want of a safe place before it.
  var km: Double
  var reason: Reason
}

/// The truck our server plans for, as Valhalla names it: meters, tonnes and km/h.
struct TruckProfile: Encodable, Sendable {
  var height, width, length, weight, axle_load: Double
  var axle_count, top_speed: Int

  static let standard = TruckProfile(
    height: 4.0, width: 2.55, length: 16.5, weight: 40, axle_load: 11.5, axle_count: 5,
    top_speed: 90)
}

/// Plans a truck route on our own server, or else a car route with OSRM.
struct Router {
  private let http: any HTTP
  private let server: OwnServer?
  /// The language of the directions, as Valhalla names it.
  private let language: String

  init(http: any HTTP, server: OwnServer?, language: String = Router.appLanguage) {
    self.http = http
    self.server = server
    self.language = language
  }

  /// The language the texts of the app are in.
  static var appLanguage: String {
    let languages = ["nl": "nl-NL", "de": "de-DE", "fr": "fr-FR"]
    return Bundle.main.preferredLocalizations.first.flatMap { languages[$0] } ?? "en-US"
  }

  /// A route past all points, in order. `heading`: which way the truck drives already, in degrees
  /// from the north, so that the route does not begin with turning around. `trucksOnly`: fails
  /// when there is no route for trucks, instead of giving one for cars. `intoDeadEnds`: the places
  /// after the start where the driver has room to turn.
  func route(
    through points: [Coordinate], heading: Double? = nil, trucksOnly: Bool = false,
    intoDeadEnds: Set<Int> = []
  ) async throws -> Route {
    guard !trucksOnly else {
      guard let server else { throw NoTruckRoute() }
      return try await truckRoute(server, points, heading: heading, intoDeadEnds)
    }
    if let server {
      let truck = try? await truckRoute(server, points, heading: heading, intoDeadEnds)
      // A cancelled route must not go on to OSRM.
      try Task.checkCancellation()
      if let truck { return truck }
    }
    return try await carRoute(points)
  }

  private func truckRoute(
    _ server: OwnServer, _ points: [Coordinate], heading: Double?, _ intoDeadEnds: Set<Int>
  ) async throws -> Route {
    struct Question: Encodable {
      struct Location: Encodable {
        var lat, lon: Double
        var heading, heading_tolerance: Int?
        var into_dead_end: Bool?
      }
      /// Only what the app uses of what the server knows about each piece of the road.
      struct Filters: Encodable {
        var action = "include"
        var attributes = ["shape_attributes.speed_limit"]
      }
      var locations: [Location]
      var costing = "truck"
      var costing_options = ["truck": TruckProfile.standard]
      var format = "osrm"
      var shape_format = "polyline6"
      var banner_instructions = true
      var language: String
      var filters = Filters()
    }
    // Right through Europe takes the server several seconds.
    var request = server.request("route", timeout: 20)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    var locations = points.map { Question.Location(lat: $0.latitude, lon: $0.longitude) }
    if let heading, !locations.isEmpty {
      locations[0].heading = (Int(heading.rounded()) % 360 + 360) % 360
      locations[0].heading_tolerance = 60
    }
    for place in intoDeadEnds where locations.indices.contains(place + 1) {
      locations[place + 1].into_dead_end = true
    }
    request.httpBody = try JSONEncoder().encode(Question(locations: locations, language: language))

    let answer: RouteAnswer<String> = try await ask(request)
    return try answer.route(forTrucks: true, path: decodePolyline6)
  }

  /// The free OSRM demo server, which has a car profile only.
  private func carRoute(_ points: [Coordinate]) async throws -> Route {
    struct LineString: Decodable { var coordinates: [[Double]] }  // longitude, latitude
    let coordinates = points.map { "\(plain($0.longitude)),\(plain($0.latitude))" }
      .joined(separator: ";")
    let url = URL(
      string: "https://router.project-osrm.org/route/v1/driving/\(coordinates)"
        + "?overview=full&geometries=geojson")!

    let answer: RouteAnswer<LineString> = try await ask(URLRequest(service: url, timeout: 20))
    return try answer.route(forTrucks: false) { line in
      try line.coordinates.map { lonLat in
        guard lonLat.count >= 2 else { throw BadAnswer() }
        return Coordinate(latitude: lonLat[1], longitude: lonLat[0])
      }
    }
  }

  private func ask<Answer: Decodable>(_ request: URLRequest) async throws -> Answer {
    try JSONDecoder().decode(Answer.self, from: try await http.data(for: request))
  }
}

struct NoTruckRoute: Error {}

/// The OSRM format, which our server speaks too. Only the shape of the line differs.
private struct RouteAnswer<Geometry: Decodable>: Decodable {
  struct Line: Decodable {
    var distance: Double  // meters
    var duration: Double  // seconds
    var geometry: Geometry
    var legs: Directions?
  }

  var routes: [Line]
  var short_stops: ShortStops?

  func route(forTrucks: Bool, path: (Geometry) throws -> [Coordinate]) throws -> Route {
    guard let first = routes.first else { throw BadAnswer() }
    let points = try path(first.geometry)
    guard !points.isEmpty else { throw BadAnswer() }
    var route = Route(
      path: points, distanceKm: first.distance / 1000, durationMin: first.duration / 60,
      forTrucks: forTrucks)
    if forTrucks {
      first.legs?.fill(&route)
      route.shortStops = (short_stops?.stops ?? []).filter { route.legEnds.indices.contains($0.place) }
    }
    return route
  }
}

/// The places the route of our server does not reach; none if that part is not as expected.
private struct ShortStops: Decodable {
  private struct Stop: Decodable {
    var location: Int
    var metres: Double
    var why: String
  }

  var stops: [ShortStop]

  init(from decoder: any Decoder) throws {
    let given = (try? decoder.singleValueContainer().decode([Stop].self)) ?? []
    stops = given.compactMap { stop in
      ShortStop.Reason(rawValue: stop.why).map {
        ShortStop(place: stop.location - 1, km: stop.metres / 1000, reason: $0)
      }
    }
  }
}

/// The turns and the limits in the answer of our server: one leg to each planned place. Whatever is
/// not as expected leaves them out: the line of the route is what counts.
private struct Directions: Decodable {
  struct Leg: Decodable {
    struct Annotation: Decodable {
      /// `none`: there is no limit, on a German motorway.
      struct Limit: Decodable { var speed: Double?, none: Bool? }
      var maxspeed: [Limit]
    }
    struct Admin: Decodable { var iso_3166_1: String? }
    struct Step: Decodable {
      struct Maneuver: Decodable {
        var type: String
        var modifier: String?
        var exit: Int?
        var instruction: String?
      }
      /// What to show on the way to the maneuver at the end of the step.
      struct Banner: Decodable {
        struct Text: Decodable { var text: String }
        var primary: Text
      }
      struct Crossing: Decodable {
        var geometry_index: Int
        var admin_index: Int?
        var classes: [String]?
      }
      var maneuver: Maneuver
      var bannerInstructions: [Banner]?
      var intersections: [Crossing]
    }
    var annotation: Annotation
    var admins: [Admin]?
    var steps: [Step]
  }

  var legs: [Leg]

  init(from decoder: any Decoder) throws {
    legs = (try? decoder.singleValueContainer().decode([Leg].self)) ?? []
  }

  func fill(_ route: inout Route) {
    // Each piece of the path belongs to one leg. The numbers in a leg start at zero.
    let pieces = legs.map(\.annotation.maxspeed.count)
    guard !legs.isEmpty, pieces.reduce(0, +) == route.path.count - 1 else { return }
    var start = 0
    for (leg, count) in zip(legs, pieces) {
      let end = start + count
      route.limits += limits(leg, along: route.path[start...end])
      route.maneuvers += maneuvers(leg, from: start, to: end)
      route.legEnds.append(end)
      start = end
    }
  }

  private func limits(_ leg: Leg, along path: ArraySlice<Coordinate>) -> [Double?] {
    var crossings = leg.steps.flatMap(\.intersections)[...]
    var road: Leg.Step.Crossing?
    return leg.annotation.maxspeed.enumerated().map { piece, limit in
      while let next = crossings.first, next.geometry_index <= piece {
        road = crossings.removeFirst()
      }
      guard let sign = limit.none == true ? .infinity : limit.speed else { return nil }
      let admins = leg.admins ?? []
      let country = road?.admin_index.flatMap { admins.indices.contains($0) ? admins[$0] : nil }
      return TruckLimits.limit(
        sign: sign, country: country?.iso_3166_1,
        motorway: road?.classes?.contains("motorway") ?? false, at: path[path.startIndex + piece])
    }
  }

  private func maneuvers(_ leg: Leg, from start: Int, to end: Int) -> [Maneuver] {
    var found: [Maneuver] = []
    for (before, step) in zip(leg.steps, leg.steps.dropFirst()) {
      let what = step.maneuver
      let at = min(max(start, start + (step.intersections.first?.geometry_index ?? 0)), end)
      let kind: Maneuver.Kind
      switch what.type {
      case "exit roundabout", "exit rotary":
        // Part of the roundabout before it.
        if let last = found.indices.last { found[last].end = max(at, found[last].at) }
        continue
      case "roundabout", "rotary": kind = .roundabout(exit: what.exit)
      case "arrive": kind = .arrive
      default: kind = .turn(Self.degrees[what.modifier ?? ""] ?? 0)
      }
      found.append(
        Maneuver(
          kind: kind, text: kind == .arrive ? "" : before.bannerInstructions?.first?.primary.text ?? "",
          spoken: what.instruction ?? "", at: kind == .arrive ? end : at,
          end: kind == .arrive ? end : at))
    }
    return found
  }

  private static let degrees: [String: Double] = [
    "uturn": 180, "sharp right": 135, "right": 90, "slight right": 45, "straight": 0,
    "slight left": -45, "left": -90, "sharp left": -135,
  ]
}

/// Reads Google's polyline format with 6 decimals, latitude first. Empty when the text
/// is not whole.
func decodePolyline6(_ text: String) -> [Coordinate] {
  var bytes = ArraySlice(text.utf8)
  var path: [Coordinate] = []
  var latitude = 0
  var longitude = 0

  /// The next difference: groups of 5 bits, lowest first; 0x20 says more follow.
  func next() -> Int? {
    var result = 0
    // No difference between two places needs more than 35 bits.
    for shift in stride(from: 0, to: 35, by: 5) {
      guard let byte = bytes.popFirst(), 63...126 ~= byte else { return nil }
      let group = Int(byte) - 63
      result |= (group & 0x1F) << shift
      if group < 0x20 { return result & 1 == 1 ? ~(result >> 1) : result >> 1 }
    }
    return nil
  }

  while !bytes.isEmpty {
    guard let north = next(), let east = next() else { return [] }
    latitude += north
    longitude += east
    path.append(
      Coordinate(latitude: Double(latitude) / 1e6, longitude: Double(longitude) / 1e6))
  }
  return path
}
