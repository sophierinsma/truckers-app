import CoreText
import SwiftUI
import Testing
import UIKit
@testable import Trucky

@Test func iconFontIsLoaded() {
  #expect(UIFont(name: "MaterialDesignIcons", size: 20) != nil)
}

@Test func everyIconHasAGlyph() throws {
  let font = try #require(UIFont(name: "MaterialDesignIcons", size: 20))
  for name in Icon.Name.allCases {
    let characters = Array((name.glyph ?? "").utf16)
    var glyphs = [CGGlyph](repeating: 0, count: characters.count)
    let found = !characters.isEmpty
      && CTFontGetGlyphsForCharacters(font as CTFont, characters, &glyphs, characters.count)
    #expect(found, "\(name)")
  }
}

@MainActor private func size(of view: some View) -> CGSize {
  UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 1000, height: 1000))
}

// The original never scales its icons with the text size of the phone.
@MainActor @Test(arguments: [DynamicTypeSize.large, .accessibility5])
func anIconKeepsItsSize(textSize: DynamicTypeSize) {
  let icon = Icon(.close, size: 26, color: .white).dynamicTypeSize(textSize)
  #expect(size(of: icon) == size(of: Icon(.close, size: 26, color: .white)))
}

@Test func theStartScreenHasTheLogoOnTheBackgroundColor() throws {
  let logo = try #require(UIImage(named: "SplashLogo"))
  #expect(logo.size.width == 220)
  let color = try #require(UIColor(named: "Background"))
  var (red, green, blue, alpha) = (CGFloat(0), CGFloat(0), CGFloat(0), CGFloat(0))
  color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
  #expect([red, green, blue, alpha].map { Int(($0 * 255).rounded()) } == [0x09, 0x12, 0x24, 255])
}

@Test func knowsTheRouteServer() throws {
  let server = try #require(Bundle.main.routingServer)
  #expect(server.url.scheme == "http" || server.url.scheme == "https")
  #expect(server.url.host()?.isEmpty == false)
  // Filled in from the build settings, also when it is empty.
  let key = try #require(Bundle.main.object(forInfoDictionaryKey: "RoutingKey") as? String)
  #expect(!key.contains("$") && server.key == (key.isEmpty ? nil : key))
}

@Test func allowsPlainHttpForLocalAddressesOnly() throws {
  let rules = try #require(
    Bundle.main.object(forInfoDictionaryKey: "NSAppTransportSecurity") as? [String: Any])
  #expect(rules.keys.sorted() == ["NSAllowsLocalNetworking"])
  #expect(rules["NSAllowsLocalNetworking"] as? Bool == true)
}
