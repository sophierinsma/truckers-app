import SwiftUI

/// What the driver typed, and how the search for it went.
@MainActor @Observable
final class AddressEntry {
  var text = "" {
    didSet { if text != oldValue { error = nil } }
  }
  private(set) var searching = false
  /// Why the last search found nothing.
  private(set) var error: TextKey?

  func submit(_ find: (String) async -> AddressSearch) async {
    let address = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !address.isEmpty, !searching else { return }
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
  var typing: FocusState<Bool>.Binding
  let find: (String) async -> AddressSearch

  @State private var entry = AddressEntry()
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
    HStack(spacing: 8) {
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
