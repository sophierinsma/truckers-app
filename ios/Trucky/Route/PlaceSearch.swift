import MapKit

/// Apple's address search, or nothing in the captures.
protocol Geocoder: Sendable {
  /// Nil when there is no such address.
  func find(_ text: String) async throws -> Place?
}

/// Nobody could be asked, so whether there is such an address is not known.
struct NoConnection: Error {}

/// Finds a place by name or address.
struct PlaceSearch {
  private let http: any HTTP
  private let geocoder: any Geocoder
  let suggester: any PlaceSuggester

  init(
    http: any HTTP, geocoder: any Geocoder, suggester: any PlaceSuggester = NoSuggestions()
  ) {
    self.http = http
    self.geocoder = geocoder
    self.suggester = suggester
  }

  /// The place that was picked. Nil when it does not exist after all.
  func find(_ suggestion: PlaceSuggestion) async throws(NoConnection) -> Place? {
    do {
      return try await suggester.place(for: suggestion)
    } catch let error as MKError where error.code == .placemarkNotFound {
      return nil
    } catch {
      if Task.isCancelled { return nil }
      throw NoConnection()
    }
  }

  /// Tries Photon with the text as typed, then with a space between letters and numbers
  /// ("eetcafe55" → "eetcafe 55"), then Apple. Nil when nothing was found.
  func find(_ text: String, near: Coordinate?) async throws(NoConnection) -> Place? {
    let spaced = text.replacing(/([a-zA-Z])([0-9])/.matchingSemantics(.unicodeScalar)) {
      "\($0.1) \($0.2)"
    }
    var attempts: [() async throws -> Place?] = [{ try await photon(text, near: near) }]
    if spaced != text { attempts.append({ try await photon(spaced, near: near) }) }
    attempts.append({ try await geocoder.find(text) })

    var answered = false
    var unreachable = false
    for attempt in attempts {
      // Also after a step that failed because the search was cancelled.
      if Task.isCancelled { return nil }
      // A failed step is not logged: the error holds the address.
      do {
        if let place = try await attempt() { return place }
        answered = true
      } catch is URLError {
        unreachable = true
      } catch let error as CLError {
        // Without internet Apple says "network", but also when it is asked too often.
        if error.code == .geocodeFoundNoResult { answered = true }
      } catch is HTTPStatusError, is DecodingError, is BadAnswer {
        answered = true
      } catch {}
    }
    if unreachable && !answered && !Task.isCancelled { throw NoConnection() }
    return nil
  }

  /// Photon is a free search service built on OpenStreetMap. It also finds businesses by
  /// name, and copes with small typos.
  private func photon(_ text: String, near: Coordinate?) async throws -> Place? {
    var query = "q=\(encodeURIComponent(text))&limit=1"
    // Prefer results close to the driver.
    if let near { query += "&lat=\(plain(near.latitude))&lon=\(plain(near.longitude))" }
    var request = URLRequest(
      service: URL(string: "https://photon.komoot.io/api/?\(query)")!, timeout: 10)
    request.setValue("application/json", forHTTPHeaderField: "Accept")

    let answer = try JSONDecoder().decode(PhotonAnswer.self, from: try await http.data(for: request))
    guard let feature = answer.features.first else { return nil }
    let lonLat = feature.geometry.coordinates
    guard lonLat.count >= 2 else { throw BadAnswer() }
    let properties = feature.properties
    let milliseconds = Int(Date().timeIntervalSince1970 * 1000)
    return Place(
      id: "\(properties.osm_type ?? "")/\(properties.osm_id ?? 0)/\(milliseconds)",
      name: properties.name(typed: text),
      coordinate: Coordinate(latitude: lonLat[1], longitude: lonLat[0]),
      kind: .stop)
  }
}

/// What Photon sends back (only the parts we use).
private struct PhotonAnswer: Decodable {
  struct Feature: Decodable {
    struct Geometry: Decodable { var coordinates: [Double] }  // longitude, latitude
    var geometry: Geometry
    var properties: Properties
  }

  struct Properties: Decodable {
    var osm_type: String?
    var osm_id: Int?
    var name: String?
    var street: String?
    var housenumber: String?
    var city: String?

    /// A readable name, e.g. "Eetcafé 55, Bolsward" or "Stationsweg 1, Utrecht".
    func name(typed: String) -> String {
      let address = joined(street, housenumber)
      return named(name ?? (address.isEmpty ? fixCapitals(typed) : address), in: city)
    }
  }

  var features: [Feature]
}

/// "Markt 5", or whichever of the two there is.
private func joined(_ street: String?, _ number: String?) -> String {
  [street, number].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
}

/// Escapes the same characters as the function of this name in JavaScript.
func encodeURIComponent(_ text: String) -> String {
  let kept = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
  return text.addingPercentEncoding(withAllowedCharacters: kept) ?? ""
}

/// The phone's own map service. Good at plain addresses, not at business names.
struct AppleGeocoder: Geocoder {
  @available(iOS, deprecated: 26.0)
  func find(_ text: String) async throws -> Place? {
    let lookup = await AppleLookup()
    return try await withTaskCancellationHandler {
      try await lookup.find(text)
    } onCancel: {
      Task { await lookup.cancel() }
    }
  }
}

/// One search with `CLGeocoder`, which takes only one request at a time.
///
/// Apple has deprecated it, but the original uses it (expo-location) and the replacement
/// gives no separate street, number and city. Marking what uses it as deprecated too keeps
/// the build free of warnings.
@available(iOS, deprecated: 26.0)
@MainActor private final class AppleLookup {
  private let geocoder = CLGeocoder()

  func find(_ text: String) async throws -> Place? {
    // Cancelling before this leaves `cancel()` nothing to stop.
    try Task.checkCancellation()
    let found = try await geocoder.geocodeAddressString(text)
    guard let location = found.first?.location else { return nil }

    // Ask for the official address at that spot, so the name is written correctly.
    var name = fixCapitals(text)
    // Without that answer the typed text stays.
    if !Task.isCancelled,
      let address = try? await geocoder.reverseGeocodeLocation(location).first,
      let street = address.thoroughfare, !street.isEmpty
    {
      name = joined(street, address.subThoroughfare)
      if let city = address.locality, !city.isEmpty { name += ", \(city)" }
    }
    try Task.checkCancellation()
    return Place(
      id: "\(Int(Date().timeIntervalSince1970 * 1000))",
      name: name,
      coordinate: Coordinate(
        latitude: location.coordinate.latitude, longitude: location.coordinate.longitude),
      kind: .stop)
  }

  func cancel() {
    geocoder.cancelGeocode()
  }
}

/// "Damrak 1, Amsterdam". No town twice.
func named(_ name: String, in city: String?) -> String {
  guard let city, !city.isEmpty, city != name else { return name }
  return "\(name), \(city)"
}
