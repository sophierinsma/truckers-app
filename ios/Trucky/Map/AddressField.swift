import SwiftUI

/// What the driver typed, the places offered for it, and how the search went.
@MainActor @Observable
final class AddressEntry {
  /// Places are offered from this many letters on.
  private static let fewestLetters = 3
  private static let mostPlaces = 4

  var text = "" {
    didSet {
      guard text != oldValue else { return }
      error = nil
      if typed.count < Self.fewestLetters { offered = [] }
    }
  }
  private(set) var searching = false
  /// Why the last search found nothing.
  private(set) var error: TextKey?

  private var offered: [PlaceSuggestion] = []
  /// The places to pick from: none while one is looked up.
  var suggestions: [PlaceSuggestion] { searching ? [] : offered }

  private var typed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// Asks for places with what is typed. Until they come the ones for the text before stay.
  func suggest(_ ask: (String) -> AsyncStream<[PlaceSuggestion]>) async {
    let asked = typed
    guard asked.count >= Self.fewestLetters else { return }
    for await places in ask(asked) {
      // Typed on, or found.
      guard typed == asked else { return }
      var seen = Set<PlaceSuggestion>()
      offered = Array(places.filter { seen.insert($0).inserted }.prefix(Self.mostPlaces))
    }
  }

  /// Looks up the place that was tapped.
  func choose(_ suggestion: PlaceSuggestion, _ find: (Address) async -> AddressSearch) async {
    await look(for: .suggested(suggestion), find)
  }

  func submit(_ find: (Address) async -> AddressSearch) async {
    guard !typed.isEmpty else { return }
    await look(for: .typed(typed), find)
  }

  private func look(
    for address: Address, _ find: (Address) async -> AddressSearch
  ) async {
    guard !searching else { return }
    searching = true
    error = nil
    let result = await find(address)
    searching = false
    guard result != .found else {
      text = ""
      return
    }
    if !Task.isCancelled { error = result == .noConnection ? .noConnection : .addressNotFound }
  }
}

/// A text field with a button, for typing an address.
struct AddressField: View {
  let placeholder: TextKey
  let button: TextKey
  let entry: AddressEntry
  var typing: FocusState<Bool>.Binding
  let find: (Address) async -> AddressSearch

  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      field
      GradientButton(
        label: t(button), gradient: Theme.gradients.cyan, busy: entry.searching, minWidth: 96,
        action: submit
      )
      .fixedSize(horizontal: true, vertical: false)
    }
    // What does not fit runs off at the right, as in the original, and does not widen the
    // panel's other rows.
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    if let error = entry.error { ErrorText(key: error) }
  }

  private var field: some View {
    @Bindable var entry = entry
    return HStack(spacing: 8) {
      Icon(.mapMarkerOutline, size: 22, color: Theme.colors.textMuted)
      TextField(
        "", text: $entry.text,
        prompt: Text(t(placeholder)).foregroundStyle(Theme.colors.textMuted)
      )
      .accessibilityLabel(t(placeholder))
      .font(.system(size: 16 * Trucky.textScale(UIContentSizeCategory(textSize))))
      .foregroundStyle(Theme.colors.text)
      .textInputAutocapitalization(.words)
      .submitLabel(.done)
      .focused(typing)
      .onSubmit(submit)
      .frame(height: Theme.sizes.buttonHeight)
    }
    // Inside the border of 1.
    .padding(.horizontal, 15)
    .padding(.vertical, 1)
    .background(Theme.colors.input, in: Capsule(style: .circular))
    .overlay(Capsule(style: .circular).strokeBorder(Theme.colors.border, lineWidth: 1))
    // All of it opens the keyboard, not only the line of the text.
    .contentShape(Capsule())
    .onTapGesture { typing.wrappedValue = true }
  }

  /// Not tied to the view: an address is still added when the panel folds meanwhile.
  private func submit() {
    Task { await entry.submit(find) }
  }
}
