import SwiftUI

/// Your name and a short text about you: changes count once you tap Save. And a switch for
/// developers, which counts at once.
struct SettingsScreen: View {
  private let store: ProfileStore
  @Bindable private var driving: DriveSettings
  private let onClose: () -> Void
  @State private var name: String
  @State private var bio: String

  init(store: ProfileStore, driving: DriveSettings, onClose: @escaping () -> Void) {
    self.store = store
    self.driving = driving
    self.onClose = onClose
    _name = State(initialValue: store.saved.name)
    _bio = State(initialValue: store.saved.bio)
  }

  var body: some View {
    Screen(title: t(.settings), dusk: true) {
      Card {
        label(.name)
        LimitedField(
          text: $name, placeholder: .namePlaceholder, label: .name, limit: Profile.nameLimit)
        label(.about)
          .padding(.top, 16)
        LimitedField(
          text: $bio, placeholder: .bioPlaceholder, label: .about, limit: Profile.bioLimit,
          lines: true)
      }
      .background(TapClosesKeyboard())
      Card {
        label(.developer)
        Toggle(isOn: $driving.simulates) {
          Text(t(.simulateDrive))
            .textStyle(size: 16, color: Theme.colors.text)
        }
        .tint(Theme.colors.cyan)
        Text(t(.simulateDriveHint))
          .textStyle(Theme.type.hint)
          .padding(.top, 6)
      }
      .background(TapClosesKeyboard())
    } footer: {
      GradientButton(label: t(.save), icon: .contentSaveOutline, gradient: Theme.gradients.cyan) {
        store.save(name: name, bio: bio)
        onClose()
      }
    } headerRight: {
      HeaderButton(icon: .close, label: .close, action: onClose)
    }
    // Dragging leaves the keyboard open, as in the original.
    .scrollDismissesKeyboard(.never)
  }

  private func label(_ key: TextKey) -> some View {
    Text(t(key))
      .textStyle(Theme.type.label)
      .padding(.bottom, 8)
  }
}
