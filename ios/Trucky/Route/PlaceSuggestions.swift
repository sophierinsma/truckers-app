import MapKit

/// A place offered while you type an address.
struct PlaceSuggestion: Identifiable, Hashable, Sendable {
  /// "Damrak 1", or the name of a business.
  var title: String
  /// Where that is: "Amsterdam, Netherlands".
  var detail: String

  var id: Self { self }
  /// Both on one line.
  var text: String { detail.isEmpty ? title : "\(title), \(detail)" }
}

/// What is looked for: a text, or one of the places offered for it.
enum Address: Hashable, Sendable {
  case typed(String)
  case suggested(PlaceSuggestion)
}

/// Offers places while you type.
protocol PlaceSuggester: Sendable {
  /// The places for this text, the best first. Better ones can follow. Ends the answers to an
  /// earlier text.
  @MainActor func suggestions(for text: String, near: Coordinate?) -> AsyncStream<[PlaceSuggestion]>
  /// Nil when it does not exist after all.
  @MainActor func place(for suggestion: PlaceSuggestion) async throws -> Place?
}

/// Offers nothing: for the captures.
struct NoSuggestions: PlaceSuggester {
  func suggestions(for text: String, near: Coordinate?) -> AsyncStream<[PlaceSuggestion]> {
    AsyncStream { $0.finish() }
  }

  func place(for suggestion: PlaceSuggestion) async throws -> Place? { nil }
}

/// The suggestions of Apple's maps. It waits by itself while you type fast.
@MainActor final class AppleSuggester: NSObject, PlaceSuggester {
  /// Within this many meters a place counts as nearby. With 100 km Apple no longer puts the
  /// nearest street of a name first. Places further away are offered too.
  private static let nearby = 50_000.0

  private let completer = MKLocalSearchCompleter()
  /// Who waits for the answers.
  private var listener: AsyncStream<[PlaceSuggestion]>.Continuation?

  override init() {
    super.init()
    completer.resultTypes = [.address, .pointOfInterest]
    completer.delegate = self
  }

  func suggestions(for text: String, near: Coordinate?) -> AsyncStream<[PlaceSuggestion]> {
    let (answers, new) = AsyncStream.makeStream(
      of: [PlaceSuggestion].self, bufferingPolicy: .bufferingNewest(1))
    listener?.finish()
    listener = new
    if let near {
      completer.region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: near.latitude, longitude: near.longitude),
        latitudinalMeters: Self.nearby, longitudinalMeters: Self.nearby)
    }
    if completer.queryFragment == text {
      // The other field asked the same: Apple does not answer that again.
      tell()
    } else {
      completer.queryFragment = text
    }
    return answers
  }

  private func tell() {
    listener?.yield(completer.results.map { PlaceSuggestion(title: $0.title, detail: $0.subtitle) })
  }

  func place(for suggestion: PlaceSuggestion) async throws -> Place? {
    let request: MKLocalSearch.Request
    if let picked = completer.results.first(where: {
      $0.title == suggestion.title && $0.subtitle == suggestion.detail
    }) {
      request = MKLocalSearch.Request(completion: picked)
    } else {
      // Newer places came in just before the tap.
      request = MKLocalSearch.Request()
      request.naturalLanguageQuery = suggestion.text
    }
    guard let found = try await MKLocalSearch(request: request).start().mapItems.first else {
      return nil
    }
    let spot = found.location.coordinate
    return Place(
      id: "\(Int(Date().timeIntervalSince1970 * 1000))",
      name: named(suggestion.title, in: found.addressRepresentations?.cityName),
      coordinate: Coordinate(latitude: spot.latitude, longitude: spot.longitude),
      kind: .stop)
  }
}

extension AppleSuggester: @MainActor MKLocalSearchCompleterDelegate {
  func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) { tell() }

  /// Without internet, for instance. The places for an earlier text would be wrong.
  func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
    listener?.yield([])
  }
}
