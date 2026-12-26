import MapKit
import SwiftUI
import Testing
import UIKit
@testable import Trucky

// The places offered while you type an address. The original does not have them.

private let home = Coordinate(latitude: 52.0894, longitude: 5.11)
private let breukelen = PlaceSuggestion(title: "Stationsweg", detail: "Breukelen, Netherlands")
private let maarssen = PlaceSuggestion(title: "Stationsweg", detail: "Maarssen, Netherlands")
private let found = Place(
  id: "1", name: "Stationsweg, Breukelen",
  coordinate: Coordinate(latitude: 52.1713, longitude: 5.0001), kind: .stop)

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { home }
}

/// Offers the same places for every text, and remembers what it was asked.
@MainActor private final class FakeSuggester: PlaceSuggester {
  struct Question: Equatable {
    var text: String
    var near: Coordinate?
  }

  private(set) var asked: [Question] = []
  private(set) var picked: [PlaceSuggestion] = []
  var offered = [breukelen, maarssen]
  var answer: Result<Place?, any Error> = .success(found)

  func suggestions(for text: String, near: Coordinate?) -> AsyncStream<[PlaceSuggestion]> {
    asked.append(Question(text: text, near: near))
    return answers([offered])
  }

  func place(for suggestion: PlaceSuggestion) async throws -> Place? {
    picked.append(suggestion)
    return try answer.get()
  }
}

private func answers(_ all: [[PlaceSuggestion]]) -> AsyncStream<[PlaceSuggestion]> {
  AsyncStream { answer in
    all.forEach { answer.yield($0) }
    answer.finish()
  }
}

@MainActor private func model(
  _ suggester: FakeSuggester, _ http: any HTTP = FakeHTTP { _ in throw Down() }
) -> MapModel {
  MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder(), suggester: suggester),
    router: Router(http: http, server: nil), locationFinder: Finder())
}

// MARK: - The field

@MainActor @Test(arguments: [
  ("", nil), ("st", nil), (" st ", nil), ("sta", "sta"), ("  Stationsweg \n", "Stationsweg"),
] as [(String, String?)])
func placesAreOfferedFromThreeLettersOn(typed: String, asked: String?) async {
  let entry = AddressEntry()
  entry.text = typed
  var texts: [String] = []
  await entry.suggest {
    texts.append($0)
    return answers([[breukelen]])
  }
  #expect(texts == [asked].compactMap { $0 })
  #expect(entry.suggestions == (asked == nil ? [] : [breukelen]))
}

@MainActor @Test func theLastAnswerCountsAndFourPlacesAtMost() async {
  let entry = AddressEntry()
  entry.text = "stationsw"
  let many = (1...9).map { PlaceSuggestion(title: "Stationsweg \($0)", detail: "Utrecht") }
  await entry.suggest { _ in answers([[breukelen], many]) }
  #expect(entry.suggestions == Array(many.prefix(4)))
}

// Two rows with the same id would confuse the list.
@MainActor @Test func aPlaceIsOfferedOnce() async {
  let entry = AddressEntry()
  entry.text = "stationsw"
  await entry.suggest { _ in answers([[breukelen, maarssen, breukelen]]) }
  #expect(entry.suggestions == [breukelen, maarssen])
}

@MainActor @Test func theOldPlacesStayUntilTheNewOnesComeAndGoWithTheText() async {
  let entry = AddressEntry()
  entry.text = "stationsw"
  await entry.suggest { _ in answers([[breukelen]]) }
  entry.text = "stationswe"
  #expect(entry.suggestions == [breukelen])
  entry.text = "st"
  #expect(entry.suggestions.isEmpty)
}

@MainActor @Test(.timeLimit(.minutes(1))) func anAnswerToAnEarlierTextDoesNotCount() async throws {
  let entry = AddressEntry()
  entry.text = "stationsw"
  let (stream, answer) = AsyncStream.makeStream(of: [PlaceSuggestion].self)
  let asking = Task { await entry.suggest { _ in stream } }
  answer.yield([breukelen])
  while entry.suggestions.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
  entry.text = ""
  answer.yield([maarssen])
  answer.finish()
  await asking.value
  #expect(entry.suggestions.isEmpty)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aPickedPlaceIsLookedForAndEmptiesTheField()
  async throws
{
  let held = Held<Address, AddressSearch>()
  let entry = AddressEntry()
  entry.text = "stationsw"
  await entry.suggest { _ in answers([[breukelen, maarssen]]) }
  let find: (Address) async -> AddressSearch = { (try? await held.hold($0)) ?? .notFound }
  let picking = Task { await entry.choose(maarssen, find) }
  try await held.reach(1)
  // Nothing to tap a second time.
  #expect(entry.searching && entry.suggestions.isEmpty)
  await entry.choose(breukelen, find)
  await held.release(0, .success(.found))
  await picking.value

  #expect(await held.items == [.suggested(maarssen)])
  #expect(entry.text.isEmpty && entry.suggestions.isEmpty)
  #expect(!entry.searching && entry.error == nil)
}

@MainActor @Test(arguments: [
  (AddressSearch.noConnection, TextKey.noConnection), (.notFound, .addressNotFound),
])
func aPickedPlaceThatFailsSaysSoAndCanBePickedAgain(result: AddressSearch, error: TextKey) async {
  let entry = AddressEntry()
  entry.text = "stationsw"
  await entry.suggest { _ in answers([[breukelen]]) }
  await entry.choose(breukelen) { _ in result }
  #expect(entry.error == error && !entry.searching)
  #expect(entry.text == "stationsw" && entry.suggestions == [breukelen])
}

// MARK: - The model

@MainActor @Test func placesAreOfferedNearTheLastStopOrNearYou() async {
  let suggester = FakeSuggester()
  let map = model(suggester)
  _ = map.suggestions(for: "stat")
  await map.findLocation()
  _ = map.suggestions(for: "stati")
  map.addBreak(found)
  _ = map.suggestions(for: "statio")
  #expect(
    suggester.asked == [
      .init(text: "stat", near: nil), .init(text: "stati", near: home),
      .init(text: "statio", near: found.coordinate),
    ])
}

@MainActor @Test func aPickedPlaceGoesIntoThePlanWithoutAnotherSearch() async {
  let http = FakeHTTP { _ in throw Down() }
  let suggester = FakeSuggester()
  let map = model(suggester, http)
  #expect(await map.addStop(.suggested(breukelen)) == .found)
  #expect(await map.addBreak(address: .suggested(maarssen)) == .found)
  #expect(await map.chooseDestination(address: .suggested(breukelen)) == .found)
  #expect(map.stops.map(\.name) == [found.name, found.name])
  #expect(map.stops.map(\.kind) == [.stop, .rest])
  #expect(map.destination == found)
  #expect(suggester.picked == [breukelen, maarssen, breukelen])
  #expect(await http.requests.isEmpty)
}

@MainActor @Test(arguments: [
  (.success(nil), .notFound), (.failure(MKError(.placemarkNotFound)), .notFound),
  (.failure(MKError(.serverFailure)), .noConnection),
  (.failure(URLError(.notConnectedToInternet)), .noConnection),
] as [(Result<Place?, any Error>, AddressSearch)])
func aPickedPlaceThatIsGoneIsNotABadConnection(
  answer: Result<Place?, any Error>, result: AddressSearch
) async {
  let suggester = FakeSuggester()
  suggester.answer = answer
  let map = model(suggester)
  #expect(await map.addStop(.suggested(breukelen)) == result)
  #expect(map.stops.isEmpty)
}

@Test(arguments: [
  ("Damrak 1", "Amsterdam", "Damrak 1, Amsterdam"), ("Utrecht", "Utrecht", "Utrecht"),
  ("Domplein", nil, "Domplein"), ("Domplein", "", "Domplein"),
] as [(String, String?, String)])
func aPlaceIsNamedWithItsTown(name: String, city: String?, text: String) {
  #expect(named(name, in: city) == text)
}

// MARK: - On screen

extension SafetyTests {
  // On the smallest phone too the places must be in view, above the keyboard.
  @Test(arguments: [CGSize(width: 393, height: 852), CGSize(width: 375, height: 667)])
  func aPlaceCanBePickedWhileTyping(size: CGSize) async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let suggester = FakeSuggester()
    func places(in town: String) -> [PlaceSuggestion] {
      (1...4).map { PlaceSuggestion(title: "Stationsweg \($0)", detail: town) }
    }
    suggester.offered = places(in: "Utrecht")
    let map = model(suggester)
    // The field starts below the edge of the panel.
    for index in 1...5 {
      var stop = found
      stop.id = "\(index)"
      map.addBreak(stop)
    }
    let window = try app(map, defaults)
    window.frame.size = size
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.editRoute)) }
    #expect(try #require(element(t(.editRoute), in: window)).accessibilityActivate())
    try await until { textField(in: window) != nil }
    let field = try #require(textField(in: window))
    #expect(field.becomeFirstResponder())
    // iOS brings the field into view first. Nobody types within a tenth of a second.
    try await Task.sleep(for: .milliseconds(400))
    field.insertText("stationsw")

    let scroll = try #require(scrollView(around: field))
    func expectInView(_ town: String) async throws {
      try await until { spoken(window).contains("Stationsweg 4, \(town)") }
      // It scrolls there.
      try await Task.sleep(for: .milliseconds(700))
      let seen = scroll.convert(scroll.bounds, to: nil)
      for index in 1...4 {
        let row = try #require(element("Stationsweg \(index), \(town)", in: window))
        let frame = window.convert(row.accessibilityFrame, from: window.screen.coordinateSpace)
        #expect(seen.insetBy(dx: 0, dy: -1).contains(frame), "\(town) \(index): \(frame) in \(seen)")
      }
    }
    try await expectInView("Utrecht")
    #expect(suggester.asked.last == .init(text: "stationsw", near: found.coordinate))

    // Scrolled away, new places come into view again.
    suggester.offered = places(in: "Ede")
    scroll.contentOffset.y = 0
    field.insertText("e")
    try await expectInView("Ede")

    let last = "Stationsweg 4, Ede"
    #expect(try #require(element(last, in: window)).accessibilityActivate())
    try await until { map.stops.count == 6 }
    #expect(suggester.picked.map(\.title) == ["Stationsweg 4"])
    try await until { !spoken(window).contains(last) && field.text == "" }
  }

  // In the lists of truck stops the places stand above the truck stops.
  @Test func theEndPointCanBePickedWhileTyping() async throws {
    try askForAccessibility(true)
    defer { try? askForAccessibility(false) }
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let map = model(FakeSuggester())
    let window = try app(map, defaults)
    defer { window.isHidden = true }
    try await until { spoken(window).contains(t(.addStops)) }
    #expect(try #require(element(t(.addStops), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.chooseTruckStop)) }
    #expect(try #require(element(t(.chooseTruckStop), in: window)).accessibilityActivate())
    try await until { spoken(window).contains(t(.back)) }
    let field = try #require(textField(in: window))
    #expect(field.becomeFirstResponder())
    field.insertText("stationsw")

    try await until { spoken(window).contains("Stationsweg, Maarssen, Netherlands") }
    let row = try #require(element("Stationsweg, Maarssen, Netherlands", in: window))
    #expect(row.accessibilityActivate())
    try await until { map.destination == found }
    // Back to the route.
    try await until { spoken(window).contains(t(.startRoute)) }
  }
}

@MainActor private func textField(in view: UIView) -> UITextField? {
  view as? UITextField ?? view.subviews.lazy.compactMap { textField(in: $0) }.first
}

@MainActor private func scrollView(around view: UIView) -> UIScrollView? {
  view.superview.flatMap { $0 as? UIScrollView ?? scrollView(around: $0) }
}
