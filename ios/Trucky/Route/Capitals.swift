import Foundation

/// Small words that stay lowercase inside a name, like "Laan van Meerdervoort".
private let smallWords: Set = [
  "van", "de", "der", "den", "het", "aan", "op", "von", "la", "le", "du", "des",
]

/// Fix the capitals of typed text: "amaliastraat 5, bolsward" → "Amaliastraat 5, Bolsward".
func fixCapitals(_ text: String) -> String {
  text.components(separatedBy: " ")
    .enumerated()
    .map { index, word in
      let lower = word.lowercased()
      if index > 0 && smallWords.contains(lower) { return lower }
      return lower.prefix(1).uppercased() + lower.dropFirst()
    }
    .joined(separator: " ")
    // A town after a comma gets its capital, also when it starts with a small word.
    .replacing(/, [a-zà-ÿ]/.matchingSemantics(.unicodeScalar)) { $0.output.uppercased() }
}
