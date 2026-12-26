import SwiftUI
import Testing
import UIKit
@testable import Trucky

// What src/storage/profile.ts, the profile screens and AvatarBackground.tsx say.

private func texts(_ language: String) throws -> Bundle {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  return try #require(Bundle(path: path))
}

private let chosen = Profile(name: "Sam", bio: "Long haul", sky: .winter, avatar: "avatar-7")

/// What the store reads when this is what was stored.
@MainActor private func read(_ stored: String) -> Profile {
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  defaults.set(Data(stored.utf8), forKey: "profile")
  return ProfileStore(defaults: defaults).saved
}

private func stored(_ defaults: UserDefaults) throws -> [String: String] {
  let data = try #require(defaults.data(forKey: "profile"))
  return try JSONDecoder().decode([String: String].self, from: data)
}

@MainActor struct ProfileStoreTests {
  @Test func whatIsSavedIsThereTheNextTime() {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    #expect(store.saved == Profile.standard)
    store.save(chosen)
    #expect(store.saved == chosen)
    #expect(ProfileStore(defaults: defaults).saved == chosen)
  }

  @Test func theStandardProfile() {
    #expect(
      Profile.standard == Profile(name: t(.defaultName), bio: "", sky: .sunset, avatar: "avatar-1"))
    #expect(Profile.avatars == (1...42).map { "avatar-\($0)" })
    #expect(
      Sky.allCases.map(\.rawValue) == [
        "sunset", "sunny", "morning", "clear", "rainy", "autumn", "winter",
      ])
  }

  @Test(arguments: [#""moon""#, "3", "null"])
  func anUnknownSkyOrCharacterGivesTheFirstOne(value: String) {
    let profile = read(#"{"name":"Sam","bio":"Long haul","sky":\#(value),"avatar":"avatar-7"}"#)
    #expect(profile == Profile(name: "Sam", bio: "Long haul", sky: .sunset, avatar: "avatar-7"))
    let other = read(#"{"name":"Sam","bio":"Long haul","sky":"winter","avatar":\#(value)}"#)
    #expect(other == Profile(name: "Sam", bio: "Long haul", sky: .winter, avatar: "avatar-1"))
  }

  @Test func aCharacterThatDoesNotExistGivesTheFirstOne() {
    #expect(read(#"{"avatar":"avatar-43"}"#).avatar == "avatar-1")
  }

  @Test func aMissingOrBrokenFieldGivesOnlyItsOwnStandard() {
    #expect(read(#"{"bio":7,"sky":"winter"}"#) == Profile(
      name: t(.defaultName), bio: "", sky: .winter, avatar: "avatar-1"))
    #expect(read("not json") == Profile.standard)
  }

  @Test func aNameOfOnlySpacesBecomesTheStandardOne() {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    store.save(name: " \n ", bio: "")
    #expect(store.saved.name == t(.defaultName))
  }

  @Test func otherNamesLoseTheSpacesAroundThem() {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    store.save(name: "  Sam de Vries \n", bio: " kept as typed ")
    #expect(store.saved.name == "Sam de Vries")
    #expect(store.saved.bio == " kept as typed ")
  }

  // Save can be tapped while a word is still being composed, past the limit.
  @Test func savingShortensWhatIsTooLong() {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    let a = String(repeating: "a", count: 28)
    store.save(name: "  \(a) bcd", bio: String(repeating: "b", count: 139) + "😀")
    #expect(store.saved.name == a + " b")
    #expect(store.saved.bio == String(repeating: "b", count: 139))
    #expect(ProfileStore(defaults: defaults).saved == store.saved)
    // No space is left at the end of a shortened name.
    store.save(name: a + "c defg", bio: "")
    #expect(store.saved.name == a + "c")
  }

  @Test func aStoredTextThatIsTooLongIsShortenedWhenRead() {
    let long = String(repeating: "x", count: 200)
    let profile = read(#"{"name":"\#(long)","bio":"\#(long)"}"#)
    #expect(profile.name == String(repeating: "x", count: 30))
    #expect(profile.bio == String(repeating: "x", count: 140))
  }

  @Test func aNameNobodyTypedFollowsTheLanguageOfThePhone() throws {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    try Texts.$bundle.withValue(texts("nl")) {
      let store = ProfileStore(defaults: defaults)
      #expect(store.saved.name == "Chauffeur")
      // Only the picture is chosen.
      store.save(avatar: "avatar-3", sky: .rainy)
    }
    #expect(try stored(defaults)["name"] == nil)
    try Texts.$bundle.withValue(texts("de")) {
      let store = ProfileStore(defaults: defaults)
      #expect(store.saved.name == "Fahrer")
      #expect(store.saved.avatar == "avatar-3")
      // The settings show the standard name; saved as it is, it is still not typed.
      store.save(name: store.saved.name, bio: "hi")
    }
    #expect(try stored(defaults)["name"] == nil)
  }

  @Test func theSettingsAndThePictureDoNotUndoEachOther() {
    let (defaults, remove) = scratchDefaults()
    defer { remove() }
    let store = ProfileStore(defaults: defaults)
    store.save(name: "Sam", bio: "Long haul")
    store.save(avatar: "avatar-7", sky: .winter)
    #expect(store.saved == chosen)
    store.save(name: "Kim", bio: "")
    #expect(store.saved == Profile(name: "Kim", bio: "", sky: .winter, avatar: "avatar-7"))
  }

  @Test(arguments: [("en_US", "248,500"), ("nl_NL", "248.500"), ("de_DE", "248.500")])
  func numbersFollowTheRegion(region: String, expected: String) {
    #expect(grouped(248_500, locale: Locale(identifier: region)) == expected)
  }

  @Test func everyCharacterHasAPicture() {
    for name in Profile.avatars {
      #expect(UIImage(named: name)?.size == CGSize(width: 256, height: 256), "\(name)")
    }
  }
}

private let family = "👨‍👩‍👧‍👦"

struct TextLimitTests {
  private func cut(_ text: String, cursor: Int? = nil, to limit: Int = 30) -> String {
    var units = Array(text.utf16)
    if let range = excess(in: text, before: cursor ?? units.count, limit: limit) {
      units.removeSubrange(range)
    }
    return String(decoding: units, as: UTF16.self)
  }

  private let full = "abcdefghijklmnopqrstuvwxyz1234"

  @Test func aTextThatFitsStaysAsItIs() {
    #expect(excess(in: full, before: 30, limit: 30) == nil)
    #expect(excess(in: "", before: 0, limit: 30) == nil)
  }

  @Test func typingAndPastingStopAtTheLimit() {
    #expect(cut(full + "5") == full)
    #expect(cut(full + full) == full)
    #expect(cut(String(repeating: "a", count: 200), to: 140).count == 140)
  }

  // As in the original: what does not fit is what was just put in, not the end.
  @Test func inTheMiddleOfAFullFieldNothingMoreGoesIn() {
    let typed = "abcXdefghijklmnopqrstuvwxyz1234"
    #expect(cut(typed, cursor: 4) == full)
    #expect(cut("abcPASTEdefghijklmnopqrstuvwxyz", cursor: 8) == "abcPASTdefghijklmnopqrstuvwxyz")
  }

  // The limit counts UTF-16 units, as JavaScript does.
  @Test func anEmojiIsNotCutInHalf() {
    let almost = String(full.dropLast())
    #expect(cut(almost + "😀") == almost)
    #expect(cut(almost + family) == almost)
    #expect(cut(String(full.dropLast(2)) + "😀") == String(full.dropLast(2)) + "😀")
  }
}

@MainActor struct LimitedInputTests {
  @Test func aFieldShortensWhatIsPasted() {
    let view = UITextView()
    view.insertText(String(repeating: "a", count: 29) + "😀bc")
    shorten(view, to: 30)
    #expect(view.text == String(repeating: "a", count: 29))
    #expect(view.selectedRange.location == 29)
  }

  // Chinese, Japanese and accents are first put together in marked text.
  @Test func textThatIsStillBeingComposedIsLeftAlone() {
    let view = UITextView()
    view.insertText("abc")
    view.setMarkedText("nihao", selectedRange: NSRange(location: 5, length: 0))
    shorten(view, to: 4)
    #expect(view.text == "abcnihao")
    view.setMarkedText("你好", selectedRange: NSRange(location: 2, length: 0))
    view.unmarkText()
    shorten(view, to: 4)
    #expect(view.text == "abc你")
  }
}

@Observable private final class Typed {
  var text = ""
  var label = TextKey.name
  var size = DynamicTypeSize.large
}

private struct Hosted: View {
  @Bindable var typed: Typed
  let lines: Bool

  var body: some View {
    LimitedField(
      text: $typed.text, placeholder: .namePlaceholder, label: typed.label, limit: 5, lines: lines
    )
    .dynamicTypeSize(typed.size)
  }
}

/// The UIKit field that `LimitedField` puts on screen, with its own coordinator.
@MainActor private func field<View: UIView & UITextInput>(
  _ kind: View.Type, _ typed: Typed, lines: Bool
) async throws -> (view: View, window: UIWindow) {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  window.rootViewController = UIHostingController(rootView: Hosted(typed: typed, lines: lines))
  window.makeKeyAndVisible()
  func find(_ view: UIView) -> View? {
    view as? View ?? view.subviews.lazy.compactMap(find).first
  }
  try await until { find(window) != nil }
  let view = try #require(find(window))
  #expect(view.becomeFirstResponder())
  return (view, window)
}

@MainActor private func until(_ done: () -> Bool) async throws {
  while !done() { try await Task.sleep(for: .milliseconds(5)) }
}

// The original's field is as high as its example text needs.
@MainActor struct ExampleTextTests {
  private func height(_ text: String, _ textSize: DynamicTypeSize) -> CGFloat {
    let field = LimitedField(
      text: .constant(text), placeholder: .bioPlaceholder, label: .about,
      limit: Profile.bioLimit, lines: true)
    // The width inside the card of the settings.
    return UIHostingController(rootView: field.dynamicTypeSize(textSize))
      .sizeThatFits(in: CGSize(width: 327, height: 2000)).height
  }

  @Test(arguments: ["en", "nl", "de", "fr"])
  func anEmptyFieldHasRoomForItsExample(language: String) throws {
    let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
    let bundle = try #require(Bundle(path: path))
    Texts.$bundle.withValue(bundle) {
      #expect(height("", .large) == 96)
      let largest = height(t(.bioPlaceholder), .accessibility5)
      #expect(largest > 96)
      #expect(height("", .accessibility5) == largest)
    }
  }
}

@MainActor struct LimitedFieldTests {
  @Test(.timeLimit(.minutes(1))) func theNameFieldKeepsItsLimit() async throws {
    let typed = Typed()
    let (view, window) = try await field(UITextField.self, typed, lines: false)
    defer { window.isHidden = true }
    view.insertText("abcdefgh")
    #expect(view.text == "abcde")
    #expect(typed.text == "abcde")
  }

  @Test(.timeLimit(.minutes(1))) func theAboutFieldKeepsItsLimit() async throws {
    let typed = Typed()
    let (view, window) = try await field(UITextView.self, typed, lines: true)
    defer { window.isHidden = true }
    view.insertText("abcdefgh")
    #expect(view.text == "abcde")
    #expect(typed.text == "abcde")
  }

  // Setting the font restyles all text, also a word that is being composed.
  @Test(.timeLimit(.minutes(1)), arguments: [false, true])
  func aFieldIsStyledAgainOnlyWhenItsStyleChanges(lines: Bool) async throws {
    let typed = Typed()
    let (view, window) =
      lines
      ? try await field(UITextView.self, typed, lines: true) as (UIView & UITextInput, UIWindow)
      : try await field(UITextField.self, typed, lines: false) as (UIView & UITextInput, UIWindow)
    defer { window.isHidden = true }
    view.insertText("abc")
    let other = UIFont.italicSystemFont(ofSize: 11)
    func styled() -> NSAttributedString? {
      (view as? UITextView)?.attributedText ?? (view as? UITextField)?.attributedText
    }
    func font() -> UIFont? { styled()?.attribute(.font, at: 0, effectiveRange: nil) as? UIFont }
    let changed = NSMutableAttributedString(attributedString: try #require(styled()))
    changed.addAttribute(.font, value: other, range: NSRange(location: 0, length: 1))
    (view as? UITextView)?.attributedText = changed
    (view as? UITextField)?.attributedText = changed
    typed.label = .about
    try await until { view.accessibilityLabel == t(.about) }
    #expect(font() == other)
    // Another text size of the phone still arrives.
    typed.size = .xxxLarge
    try await until { font() != other }
    #expect(font()?.pointSize == 16 * textScale(.extraExtraExtraLarge))
  }
}

struct SkyTests {
  // Percentages of the picture, on whole pixels as the original lays them out.
  @Test func theSunAndTheStarsStandWhereTheOriginalPutsThem() {
    let size = CGSize(width: 100, height: 100)
    let sun = Sky.sunset.marks[0]
    #expect(sun.frame(in: size, scale: 3) == CGRect(x: 6, y: 10, width: 34, height: 34))
    #expect(Sky.morning.marks[0].y == 14)
    // The moon and eight stars.
    #expect(Sky.clear.marks.count == 9)
    #expect(Sky.rainy.marks.count == 10)
    #expect(Sky.winter.marks.count == 9)
    #expect(Sky.autumn.marks.map(\.color) == [0xe0452b, 0xffcf5a, 0xe0452b, 0xffcf5a, 0xe0452b, 0xffcf5a])
    let star = Sky.clear.marks[1].frame(in: CGSize(width: 184, height: 184), scale: 3)
    #expect(star == CGRect(x: 22, y: 18.333333333333332, width: 2, height: 2))
  }
}

// In the original a long text runs out of its card on the right.
@MainActor @Test(arguments: [
  "Long haul, mostly in Germany and France. I like early starts, quiet places to park.",
  String(repeating: "W", count: 140), "Short",
], [DynamicTypeSize.large, .accessibility3])
func theAboutTextStaysInItsCard(bio: String, textSize: DynamicTypeSize) throws {
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let store = ProfileStore(defaults: defaults)
  store.save(name: "Sam", bio: bio)
  let window = try testWindow(CGSize(width: 393, height: 852))
  window.rootViewController = UIHostingController(
    rootView: ProfileScreen(store: store, driving: DriveSettings(defaults: defaults))
      .dynamicTypeSize(textSize))
  window.isHidden = false
  defer { window.isHidden = true }
  window.layoutIfNeeded()

  var label: UILabel?
  var queue: [UIView] = [window]
  while label == nil, let view = queue.popLast() {
    if let found = view as? UILabel, found.text == bio { label = found }
    queue += view.subviews
  }
  let text = try #require(label)
  let place = window.convert(text.bounds, from: text)
  // The room in the card ends 33 points from the edge of the screen.
  #expect(place.maxX <= 360.5, "\(place)")
  // After the icon, also a short text, and with all of its lines.
  #expect(place.minX > 55 && (textSize != .large || place.minX < 63), "\(place)")
  let all = text.sizeThatFits(CGSize(width: place.width + 0.5, height: .greatestFiniteMagnitude))
  #expect(place.height >= all.height - 0.5, "\(place) \(all)")
}
