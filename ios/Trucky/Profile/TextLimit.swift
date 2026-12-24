import UIKit

/// What must go from a text that is too long, as a range of UTF-16 units, or nil if it
/// fits. It goes from before the cursor, where it was just typed or pasted, and never
/// takes half an emoji. So a full field stays as it was, as in the original.
func excess(in text: String, before cursor: Int, limit: Int) -> Range<Int>? {
  let length = text.utf16.count
  guard length > limit else { return nil }
  // Where one whole character ends and the next begins.
  let edges = text.reduce(into: [0]) { $0.append($0.last! + $1.utf16.count) }
  func edge(upTo offset: Int) -> Int { edges.last { $0 <= offset } ?? 0 }
  let over = length - limit
  let end = edge(upTo: cursor)
  // Not enough before the cursor: then the end goes.
  guard end >= over else { return edge(upTo: limit)..<length }
  return edge(upTo: end - over)..<end
}

/// The text cut off at the limit, never through an emoji.
func limited(_ text: String, to limit: Int) -> String {
  var units = Array(text.utf16)
  guard let range = excess(in: text, before: units.count, limit: limit) else { return text }
  units.removeSubrange(range)
  return String(decoding: units, as: UTF16.self)
}

/// Shortens what is in a text field to the limit, unless a word is still being composed
/// (Chinese, Japanese, accents).
@MainActor func shorten(_ input: some UITextInput, to limit: Int) {
  guard input.markedTextRange == nil,
    let all = input.textRange(from: input.beginningOfDocument, to: input.endOfDocument),
    let text = input.text(in: all)
  else { return }
  let cursor = input.selectedTextRange.map {
    input.offset(from: input.beginningOfDocument, to: $0.end)
  }
  guard
    let range = excess(in: text, before: cursor ?? text.utf16.count, limit: limit),
    let start = input.position(from: input.beginningOfDocument, offset: range.lowerBound),
    let end = input.position(from: input.beginningOfDocument, offset: range.upperBound),
    let tooMuch = input.textRange(from: start, to: end)
  else { return }
  input.replace(tooMuch, withText: "")
}
