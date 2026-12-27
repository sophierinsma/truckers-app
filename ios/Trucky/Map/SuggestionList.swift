import SwiftUI

/// The places offered for what is typed in a field. A tap on one looks it up at once.
struct SuggestionList: View {
  let entry: AddressEntry
  let suggestions: (String) -> AsyncStream<[PlaceSuggestion]>
  let find: (Address) async -> AddressSearch

  private static let shape = RoundedRectangle(cornerRadius: 18, style: .circular)

  var body: some View {
    // Always there, without height when there is nothing to offer: it also does the asking.
    VStack(spacing: 0) {
      if !entry.suggestions.isEmpty {
        VStack(spacing: 0) {
          ForEach(entry.suggestions) { suggestion in
            if suggestion != entry.suggestions.first {
              Theme.colors.border.frame(height: 1).padding(.leading, 45)
            }
            row(suggestion)
          }
        }
        .background(Theme.colors.input, in: Self.shape)
        .overlay(Self.shape.strokeBorder(Theme.colors.border, lineWidth: 1))
        .padding(.vertical, 8)
      }
    }
    .frame(maxWidth: .infinity)
    .task(id: entry.text) { await entry.suggest(suggestions) }
  }

  private func row(_ suggestion: PlaceSuggestion) -> some View {
    Button {
      // Not tied to the view, as with the button of the field.
      Task { await entry.choose(suggestion, find) }
    } label: {
      HStack(spacing: 8) {
        Icon(.mapMarkerOutline, size: 22, color: Theme.colors.cyan)
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: suggestion.title).textStyle(size: 16, color: Theme.colors.text)
          if !suggestion.detail.isEmpty {
            Text(verbatim: suggestion.detail).textStyle(size: 13, color: Theme.colors.textMuted)
          }
        }
        .lineLimit(1)
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      }
      // In line with the icon and the text of the field.
      .padding(.horizontal, 15)
      .padding(.vertical, 6)
      .frame(minHeight: 44)
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityLabel(suggestion.text)
  }
}

extension View {
  /// Around a `ScrollView`: whenever places are offered, what has this id moves to its top, so
  /// that they are in view above the keyboard.
  func showsSuggestions(of entry: AddressEntry, at id: some Hashable) -> some View {
    ScrollViewReader { scroll in
      onChange(of: entry.suggestions) { _, places in
        if !places.isEmpty { withAnimation { scroll.scrollTo(id, anchor: .top) } }
      }
    }
  }

  /// Around a `ScrollView`: when there is something new to tell, the end of what has this id comes
  /// into view.
  func scrolls(to id: some Hashable, for news: [some Equatable]) -> some View {
    ScrollViewReader { scroll in
      onChange(of: news) { _, news in
        if !news.isEmpty { withAnimation { scroll.scrollTo(id, anchor: .bottom) } }
      }
    }
  }
}
