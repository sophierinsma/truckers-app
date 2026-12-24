import SwiftUI

/// The small button next to the title of the profile and its screens.
struct HeaderButton: View {
  let icon: Icon.Name
  /// What screen readers say.
  let label: TextKey
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Icon(icon, size: 26, color: Theme.colors.text)
        // Easier to hit (`hitSlop`), without taking more room.
        .padding(10)
        .contentShape(Rectangle())
    }
    .buttonStyle(StillButtonStyle())
    .padding(-10)
    .accessibilityLabel(t(label))
  }
}
