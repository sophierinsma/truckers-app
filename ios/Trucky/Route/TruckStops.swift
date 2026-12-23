import Foundation

/// Truck stops from OpenStreetMap: from our own server, and else from the free Overpass API.
struct TruckStops {
  private static let overpassServers = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
  ].map { URL(string: $0)! }
  /// How far around a point we look, and how many we show at most.
  private static let radiusMeters = 25000
  private static let maxResults = 15

  private let http: any HTTP
  private let server: URL?
  private let delay: Duration
  private let pause: @Sendable (Duration) async throws -> Void

  /// `pause` waits `delay` before the next Overpass server joins in; tests pass their own.
  init(
    http: any HTTP, server: URL?, delay: Duration = .seconds(3),
    pause: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
  ) {
    self.http = http
    self.server = server
    self.delay = delay
    self.pause = pause
  }

  /// Nearest first. Places without a name are left out: a driver can't recognize them.
  func near(_ point: Coordinate) async throws -> [Place] {
    if let server {
      let ours = nearest((try? await ask(server, near: point)) ?? [], to: point)
      try Task.checkCancellation()
      // Our server only knows the Netherlands and Belgium.
      if !ours.isEmpty { return ours }
    }
    return nearest(try await askOverpass(near: point), to: point)
  }

  private func nearest(_ found: [Found], to point: Coordinate) -> [Place] {
    let places = found.compactMap { found -> Place? in
      guard let coordinate = found.coordinate, let name = found.name, !name.isEmpty else {
        return nil
      }
      return Place(id: found.id, name: name, coordinate: coordinate, kind: .stop)
    }
    let sorted = places.sorted {
      distanceKm(point, $0.coordinate) < distanceKm(point, $1.coordinate)
    }
    return Array(sorted.prefix(Self.maxResults))
  }

  private func ask(_ server: URL, near point: Coordinate) async throws -> [Found] {
    let url = server.appending(path: "truck-stops").appending(queryItems: [
      URLQueryItem(name: "lat", value: plain(point.latitude)),
      URLQueryItem(name: "lon", value: plain(point.longitude)),
    ])
    let data = try await http.data(for: URLRequest(service: url, timeout: 5))
    return try JSONDecoder().decode(ServerAnswer.self, from: data).places.map {
      Found(id: $0.id, name: $0.name, latitude: $0.lat, longitude: $0.lon)
    }
  }

  /// Asks the Overpass servers one after another, without giving up on the earlier ones:
  /// each next one joins after `delay`, or at once after an error. The first good answer
  /// wins and the rest are cancelled.
  private func askOverpass(near point: Coordinate) async throws -> [Found] {
    enum Event: Sendable {
      case answer([Found])
      case failed
      /// The delay after starting this many servers has passed.
      case waited(Int)
    }
    let servers = Self.overpassServers
    let body = Data("data=\(encodeURIComponent(query(near: point)))".utf8)

    return try await withThrowingTaskGroup(of: Event.self) { group in
      defer { group.cancelAll() }
      var started = 0
      var failures = 0

      func startNext() {
        guard started < servers.count else { return }
        let url = servers[started]
        started += 1
        group.addTask {
          do { return .answer(try await askOverpass(url, body: body)) } catch { return .failed }
        }
        guard started < servers.count else { return }
        group.addTask { [started] in
          try await pause(delay)
          return .waited(started)
        }
      }

      startNext()
      while let event = try await group.next() {
        try Task.checkCancellation()
        switch event {
        case .answer(let found):
          return found
        case .failed:
          failures += 1
          if failures == servers.count { throw BadAnswer() }
          startNext()
        case .waited(let count):
          // An older delay no longer counts: an error has started the next server since.
          if count == started { startNext() }
        }
      }
      throw BadAnswer()
    }
  }

  private func askOverpass(_ url: URL, body: Data) async throws -> [Found] {
    var request = URLRequest(service: url, timeout: 20)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.httpBody = body
    let data = try await http.data(for: request)
    return try JSONDecoder().decode(OverpassAnswer.self, from: data).elements.map {
      Found(
        id: "\($0.type)/\($0.id)", name: $0.tags?.name,
        latitude: $0.lat ?? $0.center?.lat, longitude: $0.lon ?? $0.center?.lon)
    }
  }

  /// The kinds of places that are useful for truck drivers: motorway service areas, truck
  /// stops, and restaurants, cafés and fuel stations marked as suitable for trucks (hgv).
  /// The spaces and empty lines are those of the original.
  private func query(near point: Coordinate) -> String {
    let around =
      "(around:\(Self.radiusMeters),\(plain(point.latitude)),\(plain(point.longitude)))"
    return """

          [out:json][timeout:25];
          (
            nwr["highway"="services"]\(around);
            nwr["amenity"="truck_stop"]\(around);
            nwr["amenity"~"^(restaurant|cafe|fast_food|fuel)$"]["hgv"~"^(yes|designated)$"]\(around);
          );
          out center 60;
        
      """
  }
}

/// A place as a service sent it, which may miss what we need.
private struct Found: Sendable {
  var id: String
  var name: String?
  var coordinate: Coordinate?

  init(id: String, name: String?, latitude: Double?, longitude: Double?) {
    self.id = id
    self.name = name
    if let latitude, let longitude {
      coordinate = Coordinate(latitude: latitude, longitude: longitude)
    }
  }
}

private struct ServerAnswer: Decodable {
  struct Stop: Decodable {
    var id: String
    var name: String?
    var lat: Double?
    var lon: Double?
  }

  var places: [Stop]
}

private struct OverpassAnswer: Decodable {
  struct Element: Decodable {
    /// Points have lat/lon; areas (like a service area) have a center.
    struct Center: Decodable {
      var lat: Double
      var lon: Double
    }
    struct Tags: Decodable { var name: String? }

    var type: String
    var id: Int
    var lat: Double?
    var lon: Double?
    var center: Center?
    var tags: Tags?
  }

  var elements: [Element]
}
