import Foundation
import Testing
@testable import Trucky

private let languages = ["en", "nl", "de", "fr"]

private func texts(_ language: String) throws -> Bundle {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  return try #require(Bundle(path: path))
}

private func blanks(_ text: String) -> [String] {
  text.matches(of: /\{[a-z]+\}/).map { String($0.output) }.sorted()
}

@Test(arguments: languages) func everyTextExists(language: String) throws {
  let texts = try texts(language)
  for key in TextKey.allCases {
    let text = texts.localizedString(forKey: key.rawValue, value: "MISSING", table: nil)
    #expect(text != "MISSING" && !text.isEmpty, "\(language) \(key)")
  }
}

@Test(arguments: languages) func everyLanguageHasTheSameBlanks(language: String) throws {
  let english = try texts("en")
  let other = try texts(language)
  for key in TextKey.allCases {
    let expected = blanks(english.localizedString(forKey: key.rawValue, value: nil, table: nil))
    let found = blanks(other.localizedString(forKey: key.rawValue, value: nil, table: nil))
    #expect(found == expected, "\(language) \(key)")
  }
}

@Test func fillsInBlanks() {
  #expect(fill("{days} days left", ["days": 6]) == "6 days left")
  #expect(fill("Level {level}", ["level": "25"]) == "Level 25")
}

// Like String.replace in the original.
@Test func fillsOnlyTheFirstOfTwoEqualBlanks() {
  #expect(fill("{n} and {n}", ["n": 1]) == "1 and {n}")
}

@Test func looksUpTheTextAndFillsIt() {
  let text = t(.daysLeft, ["days": 6])
  #expect(text.contains("6") && !text.contains("{") && text != "daysLeft")
}

@Test(arguments: languages) func thePermissionQuestionsAreTranslated(language: String) throws {
  let texts = try texts(language)
  for key in ["NSLocationWhenInUseUsageDescription", "NSLocalNetworkUsageDescription"] {
    let text = texts.localizedString(forKey: key, value: "MISSING", table: "InfoPlist")
    #expect(text != "MISSING" && !text.isEmpty, "\(language) \(key)")
  }
}
