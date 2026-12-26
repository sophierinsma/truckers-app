import SwiftUI
import Testing
@testable import Trucky

// A part that asks for more than the screen has, if only a third of a point, widens the
// whole app: all of it shares one stack, with the map under the other tabs.

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { Coordinate(latitude: 52.0894, longitude: 5.11) }
}

private let screen = CGSize(width: 393, height: 759)

@MainActor private func width(
  of view: some View, _ textSize: DynamicTypeSize, in room: CGFloat = screen.width
) -> CGFloat {
  UIHostingController(rootView: view.dynamicTypeSize(textSize))
    .sizeThatFits(in: CGSize(width: room, height: screen.height)).width
}

private func texts(_ language: String) throws -> Bundle {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  return try #require(Bundle(path: path))
}

/// Notes what `t` gives while SwiftUI builds it.
private struct Probe: View {
  final class Seen { var text = "" }
  let seen: Seen

  var body: some View {
    seen.text = t(.driverProfile)
    return Text(seen.text)
  }
}

/// The views measured here get their texts in this language, not only the test.
@MainActor private func expectTexts(in language: String, _ textSize: DynamicTypeSize) {
  let seen = Probe.Seen()
  _ = width(of: Probe(seen: seen), textSize)
  let expected = [
    "en": "Driver profile", "nl": "Chauffeursprofiel", "de": "Fahrerprofil", "fr": "Profil chauffeur",
  ]
  #expect(seen.text == expected[language])
}

/// Up to the largest text size of the phone.
private let sizes: [DynamicTypeSize] = [.large, .xxLarge, .accessibility2, .accessibility5]

@MainActor struct WidthTests {
  @Test(arguments: ["en", "nl", "de", "fr"], sizes)
  func theGarageIsExactlyAsWideAsTheScreen(language: String, textSize: DynamicTypeSize) throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = GarageStore(defaults: defaults)
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, textSize)
      for category in GarageScreen.Category.allCases {
        let garage = GarageScreen(store: store, category: category)
        #expect(width(of: garage, textSize) == screen.width, "\(category)")
      }
    }
  }

  // The map stays under the other tabs, with its folded card.
  @Test(arguments: ["en", "nl", "de", "fr"], sizes)
  func theMapUnderTheTabsIsExactlyAsWideAsTheScreen(language: String, textSize: DynamicTypeSize)
    async throws
  {
    let http = FakeHTTP { _ in json("{}") }
    let map = MapModel(
      search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
      router: Router(http: http, server: nil), locationFinder: Finder())
    // Without a location there is no card.
    await map.findLocation()
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = GarageStore(defaults: defaults)
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, textSize)
      let screen = MapScreen(
        model: map, truckStops: TruckStops(http: http, server: nil), garage: store)
      #expect(width(of: screen, textSize) == 393)
    }
  }

  @Test(arguments: ["en", "nl", "de", "fr"], sizes)
  func theProfileAndItsScreensAreExactlyAsWideAsTheScreen(
    language: String, textSize: DynamicTypeSize
  ) throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    let driving = DriveSettings(defaults: defaults)
    // A long name and about text.
    store.save(
      name: String(repeating: "W", count: Profile.nameLimit),
      bio: String(repeating: "Long haul ", count: 14))
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, textSize)
      #expect(width(of: ProfileScreen(store: store, driving: driving), textSize) == screen.width, "profile")
      // As the app shows them: over the profile.
      for opened in [ProfileScreen.Opened.settings, .picture] {
        let over = ProfileScreen(store: store, driving: driving, opened: opened)
        #expect(width(of: over, textSize) == screen.width, "\(opened)")
      }
      // The picker opens on the characters.
      let skies = AvatarPickerScreen(store: store, part: .skies) {}
      #expect(width(of: skies, textSize) == screen.width, "skies")
    }
  }

  @Test(arguments: ["en", "nl", "de", "fr"], sizes)
  func theSeasonAndTheCabinAreExactlyAsWideAsTheScreen(
    language: String, textSize: DynamicTypeSize
  ) throws {
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, textSize)
      #expect(width(of: SeasonScreen(), textSize) == screen.width, "season")
      #expect(width(of: CabinScreen(), textSize) == screen.width, "cabin")
      for item in CabinItem.allCases {
        var choice = CabinChoice()
        choice.tap(item)
        #expect(width(of: CabinScreen(choice: choice), textSize) == screen.width, "\(item)")
      }
    }
  }

  // A row that is wider than the panel makes all of them wider, and the buttons at their
  // ends cannot be reached.
  @Test(arguments: ["en", "nl", "de", "fr"], sizes)
  func theRowForAnAddressIsExactlyAsWideAsItsRoom(language: String, textSize: DynamicTypeSize)
    throws
  {
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, textSize)
      // The room inside the panel.
      for button in [TextKey.add, .choose] {
        #expect(width(of: AddressRow(button: button), textSize, in: 351) == 351, "\(button)")
      }
    }
  }

  // Business names and addresses can be long.
  @Test(arguments: sizes) func thePlacesOfferedAreExactlyAsWideAsTheirRoom(
    textSize: DynamicTypeSize
  ) async {
    let long = PlaceSuggestion(
      title: String(repeating: "Transportbedrijf ", count: 6),
      detail: String(repeating: "Industrieweg 1234, ", count: 6))
    let entry = AddressEntry()
    entry.text = "transport"
    await entry.suggest { _ in
      AsyncStream {
        $0.yield([long])
        $0.finish()
      }
    }
    let list = SuggestionList(entry: entry, suggestions: { _ in AsyncStream { $0.finish() } }) {
      _ in .found
    }
    #expect(entry.suggestions == [long])
    #expect(width(of: list, textSize, in: 351) == 351)
  }

  // The button can take all the room of the folded card. The title then has none, and may
  // not make the card as high as the screen with a letter on each line.
  @Test(arguments: ["nl", "de", "fr"])
  func withoutRoomForItsTitleTheFoldedCardIsAsHighAsItsButton(language: String) async throws {
    let http = FakeHTTP { _ in json("{}") }
    let map = MapModel(
      search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
      router: Router(http: http, server: nil), locationFinder: Finder())
    await map.findLocation()
    try Texts.$bundle.withValue(texts(language)) {
      expectTexts(in: language, .accessibility5)
      let panel = RoutePanel(model: map, truckStops: TruckStops(http: http, server: nil)) { _ in }
      let size = UIHostingController(rootView: panel.dynamicTypeSize(.accessibility5))
        .sizeThatFits(in: screen)
      #expect(size.height < 100)
    }
  }
}

private struct AddressRow: View {
  let button: TextKey
  @State private var entry = AddressEntry()
  @FocusState private var typing: Bool

  var body: some View {
    AddressField(
      placeholder: .addStopPlaceholder, button: button, entry: entry, typing: $typing
    ) { _ in .found }
  }
}
