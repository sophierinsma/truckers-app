import Foundation

/// A calculated route over the roads.
struct Route: Equatable, Sendable {
  /// All the points of the line on the map.
  var path: [Coordinate]
  var distanceKm: Double
  var durationMin: Double
  /// True if the route takes truck rules into account.
  var forTrucks: Bool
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
  private let server: URL?

  init(http: any HTTP, server: URL?) {
    self.http = http
    self.server = server
  }

  /// A route past all points, in order.
  func route(through points: [Coordinate]) async throws -> Route {
    if let server {
      let truck = try? await truckRoute(server, points)
      // A cancelled route must not go on to OSRM.
      try Task.checkCancellation()
      if let truck { return truck }
    }
    return try await carRoute(points)
  }

  private func truckRoute(_ server: URL, _ points: [Coordinate]) async throws -> Route {
    struct Question: Encodable {
      struct Location: Encodable { var lat, lon: Double }
      var locations: [Location]
      var costing = "truck"
      var costing_options = ["truck": TruckProfile.standard]
      var format = "osrm"
      var shape_format = "polyline6"
    }
    var request = URLRequest(service: server.appending(path: "route"), timeout: 5)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONEncoder().encode(
      Question(locations: points.map { .init(lat: $0.latitude, lon: $0.longitude) }))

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

/// The OSRM format, which our server speaks too. Only the shape of the line differs.
private struct RouteAnswer<Geometry: Decodable>: Decodable {
  struct Line: Decodable {
    var distance: Double  // meters
    var duration: Double  // seconds
    var geometry: Geometry
  }

  var routes: [Line]

  func route(forTrucks: Bool, path: (Geometry) throws -> [Coordinate]) throws -> Route {
    guard let first = routes.first else { throw BadAnswer() }
    let points = try path(first.geometry)
    guard !points.isEmpty else { throw BadAnswer() }
    return Route(
      path: points, distanceKm: first.distance / 1000, durationMin: first.duration / 60,
      forTrucks: forTrucks)
  }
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
