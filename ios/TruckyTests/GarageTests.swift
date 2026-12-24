import Foundation
import Testing
@testable import Trucky

// What src/storage/garage.ts and src/mock/previewData.ts say about the garage.

/// Runs with defaults of its own, which are gone afterwards.
@MainActor private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
  let name = "garage-tests-\(UUID().uuidString)"
  let defaults = try #require(UserDefaults(suiteName: name))
  defer { defaults.removePersistentDomain(forName: name) }
  try body(defaults)
}

private let chosen = GarageChoices(
  paint: "racing-red", livery: .flames, patternColor: .amber, accessories: [.horns, .spoiler],
  light: .blue, rims: .gold, tires: .neon)

/// What the store reads when this is what was stored.
@MainActor private func read(_ stored: String) throws -> GarageChoices {
  var result = GarageChoices.standard
  try withDefaults { defaults in
    defaults.set(Data(stored.utf8), forKey: "garage-choices")
    result = GarageStore(defaults: defaults).saved
  }
  return result
}

private let fields: [String: String] = [
  "paint": #""racing-red""#, "livery": #""flames""#, "patternColor": #""amber""#,
  "accessories": #"["horns","spoiler"]"#, "light": #""blue""#, "rims": #""gold""#,
  "tires": #""neon""#,
]

/// `chosen` with this one field at its standard.
private func withStandard(_ field: String) -> GarageChoices {
  var result = chosen
  let standard = GarageChoices.standard
  switch field {
  case "paint": result.paint = standard.paint
  case "livery": result.livery = standard.livery
  case "patternColor": result.patternColor = standard.patternColor
  case "accessories": result.accessories = standard.accessories
  case "light": result.light = standard.light
  case "rims": result.rims = standard.rims
  default: result.tires = standard.tires
  }
  return result
}

private func object(_ fields: [String: String]) -> String {
  "{" + fields.map { "\"\($0.key)\":\($0.value)" }.joined(separator: ",") + "}"
}

@MainActor struct GarageTests {
  @Test func theTwentyPaintsOfTheOriginal() {
    let expected: [(String, String, UInt32, Bool)] = [
      ("azure-stripe", "Azure Stripe", 0x2f6bff, true),
      ("arctic-white", "Arctic White", 0xe6e8f0, false),
      ("racing-red", "Racing Red", 0xd6334a, false),
      ("sunset-orange", "Sunset Orange", 0xfb8c35, false),
      ("neon-violet", "Neon Violet", 0x9a61fd, true),
      ("midnight-black", "Midnight Black", 0x1f2430, false),
      ("forest-green", "Forest Green", 0x2e8b57, false),
      ("sunflower", "Sunflower", 0xf5c518, false),
      ("sky-blue", "Sky Blue", 0x5ab8ff, false),
      ("lagoon-teal", "Lagoon Teal", 0x14b8a6, false),
      ("chrome-silver", "Chrome Silver", 0xaeb6c2, true),
      ("gold-rush", "Gold Rush", 0xd4a84a, true),
      ("ruby-red", "Ruby Red", 0xc4102e, true),
      ("emerald", "Emerald", 0x12a05c, true),
      ("copper", "Copper", 0xc46a3a, true),
      ("midnight-blue", "Midnight Blue", 0x23389a, true),
      ("gunmetal", "Gunmetal", 0x5a6372, true),
      ("rose-gold", "Rose Gold", 0xe3a08e, true),
      ("lime-flash", "Lime Flash", 0x8fd400, true),
      ("pearl-white", "Pearl White", 0xf2efe6, true),
    ]
    #expect(Paint.all.map(\.id) == expected.map(\.0))
    #expect(Paint.all.map(\.name) == expected.map(\.1))
    #expect(Paint.all.map(\.color) == expected.map(\.2))
    #expect(Paint.all.map(\.metallic) == expected.map(\.3))
  }

  @Test func thePatternAndLightColorsOfTheOriginal() {
    #expect(PatternColor.allCases.map(\.rawValue) == ["pink", "cyan", "amber", "white", "black"])
    #expect(PatternColor.allCases.map(\.color) == [0xff2a6d, 0x33e3fc, 0xf5b54a, 0xffffff, 0x111827])
    #expect(LightColor.allCases.map(\.rawValue) == ["warm", "cold", "white", "blue"])
    #expect(LightColor.allCases.map(\.color) == [0xffc985, 0xcfe6ff, 0xffffff, 0x5f9bff])
  }

  @Test func theRimAndTireColorsOfTheOriginal() {
    #expect(TruckLook.Rims.allCases.map(\.color) == [0xb8c0c8, 0xe8edf3, 0x1b1e24, 0xd9a93a, nil])
    #expect(TruckLook.Tires.allCases.map(\.lineColor) == [0x141414, 0xeef0f2, 0xe02a3c, 0x33e3fc])
  }

  @Test func theStandardChoices() {
    #expect(
      GarageChoices.standard.look
        == TruckLook(
          cab: 0x2f6bff, metallic: true, livery: .none, liveryColor: 0xff2a6d, accessories: [],
          lights: 0xffc985, rims: .steel, tires: .standard))
  }

  @Test func theChoicesBecomeTheLook() {
    #expect(
      chosen.look
        == TruckLook(
          cab: 0xd6334a, metallic: false, livery: .flames, liveryColor: 0xf5b54a,
          accessories: [.horns, .spoiler], lights: 0x5f9bff, rims: .gold, tires: .neon))
  }

  @Test func nothingSavedGivesTheStandard() throws {
    try withDefaults { #expect(GarageStore(defaults: $0).saved == .standard) }
  }

  @Test func whatIsSavedIsReadBack() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      store.save(chosen)
      #expect(store.saved == chosen)
      #expect(GarageStore(defaults: defaults).saved == chosen)
    }
  }

  @Test func theChoicesAreStoredAsJSONWithTheirNames() throws {
    try withDefaults { defaults in
      GarageStore(defaults: defaults).save(chosen)
      let data = try #require(defaults.data(forKey: "garage-choices"))
      let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
      #expect(json["paint"] as? String == "racing-red")
      #expect(json["livery"] as? String == "flames")
      #expect(json["patternColor"] as? String == "amber")
      #expect(json["accessories"] as? [String] == ["horns", "spoiler"])
      #expect(json["light"] as? String == "blue")
      #expect(json["rims"] as? String == "gold")
      #expect(json["tires"] as? String == "neon")
    }
  }

  @Test(arguments: Array(fields.keys))
  func aMissingOrUnknownFieldGivesItsStandardOnly(field: String) throws {
    #expect(try read(object(fields)) == chosen)
    var missing = fields
    missing[field] = nil
    #expect(try read(object(missing)) == withStandard(field))
    for wrong in [#""nonsense""#, "7", #"{"a":1}"#] {
      var broken = fields
      broken[field] = wrong
      #expect(try read(object(broken)) == withStandard(field), "\(field): \(wrong)")
    }
  }

  @Test func anUnknownAccessoryIsLeftOutAndTheOthersStay() throws {
    let saved = try read(#"{"accessories":["horns","jetpack","beacon"]}"#)
    #expect(saved.accessories == [.horns, .beacon])
  }

  @Test(arguments: ["", "not json", "{\"paint\":", "[1,2]", "null", "7"])
  func brokenJSONGivesTheStandard(stored: String) throws {
    #expect(try read(stored) == .standard)
  }

  @Test func aValueThatIsNotDataGivesTheStandard() throws {
    try withDefaults { defaults in
      defaults.set("racing-red", forKey: "garage-choices")
      #expect(GarageStore(defaults: defaults).saved == .standard)
    }
  }

  @Test func lightsOffIsRememberedAndIsNotAMissingLight() throws {
    try withDefaults { defaults in
      var off = chosen
      off.light = nil
      GarageStore(defaults: defaults).save(off)
      let read = GarageStore(defaults: defaults).saved
      #expect(read.light == nil && read.look.lights == nil)
    }
    #expect(try read(#"{"light":null}"#).light == nil)
    #expect(try read("{}").light == .warm)
  }

  // MARK: - While choosing

  @Test func fiveLiveriesInARowStoreTheLast() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      var draft = GarageDraft(store.saved)
      for livery in [TruckLook.Livery.stripes, .flames, .blotches, .none, .flames] {
        draft.change { $0.livery = livery }
      }
      draft.save(to: store)
      #expect(store.saved.livery == .flames)
      #expect(GarageStore(defaults: defaults).saved.livery == .flames)
    }
  }

  @Test func savingFiveTimesInARowStoresTheLast() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      var draft = GarageDraft(store.saved)
      for livery in [TruckLook.Livery.stripes, .flames, .blotches, .none, .flames] {
        draft.change { $0.livery = livery }
        draft.save(to: store)
      }
      #expect(GarageStore(defaults: defaults).saved.livery == .flames)
    }
  }

  @Test func theSaveButtonIsQuietBrightOrSaved() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      var draft = GarageDraft(store.saved)
      #expect(draft.button(saved: store.saved) == .quiet)
      draft.change { $0.rims = .gold }
      #expect(draft.button(saved: store.saved) == .bright)
      draft.save(to: store)
      #expect(draft.button(saved: store.saved) == .saved)
      // Until the next change, also one that changes nothing.
      draft.change { $0.rims = .gold }
      #expect(draft.button(saved: store.saved) == .quiet)
      // It can also be tapped without changes.
      draft.save(to: store)
      #expect(draft.button(saved: store.saved) == .saved)
    }
  }

  @Test func theOrderOfTheAccessoriesIsNoChange() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      var draft = GarageDraft(store.saved)
      draft.toggle(.horns)
      draft.toggle(.beacon)
      draft.save(to: store)
      draft.toggle(.horns)
      draft.toggle(.beacon)
      #expect(draft.choices.accessories.isEmpty)
      draft.toggle(.beacon)
      draft.toggle(.horns)
      #expect(draft.button(saved: store.saved) == .quiet)
    }
  }

  @Test func choicesThatWereNotSavedAreGone() throws {
    try withDefaults { defaults in
      let store = GarageStore(defaults: defaults)
      var draft = GarageDraft(store.saved)
      draft.change { $0.paint = "copper" }
      // The next visit starts again from what was saved.
      #expect(GarageDraft(store.saved).choices == .standard)
    }
  }
}
