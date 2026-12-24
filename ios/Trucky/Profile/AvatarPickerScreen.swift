import SwiftUI

/// Your profile picture: choose your character and the sky behind it. The choice counts
/// once you tap Save.
struct AvatarPickerScreen: View {
  enum Part: Int { case characters, skies }

  private let store: ProfileStore
  private let onClose: () -> Void
  @State private var avatar: String
  @State private var sky: Sky
  /// The characters at each opening.
  @State private var part: Part

  init(store: ProfileStore, part: Part = .characters, onClose: @escaping () -> Void) {
    self.store = store
    self.onClose = onClose
    _avatar = State(initialValue: store.saved.avatar)
    _sky = State(initialValue: store.saved.sky)
    _part = State(initialValue: part)
  }

  var body: some View {
    Screen(title: t(.profilePicture), dusk: true) {
      // Your profile picture as it will look, big.
      AvatarFrame(size: 180, radius: 90, sky: sky, avatar: avatar)
        .frame(maxWidth: .infinity)
      Segmented(options: [t(.avatar), t(.background)], selected: part.rawValue) {
        part = Part(rawValue: $0) ?? .characters
      }
      switch part {
      case .characters: characters
      case .skies: skies
      }
    } footer: {
      GradientButton(label: t(.save), icon: .contentSaveOutline, gradient: Theme.gradients.cyan) {
        store.save(avatar: avatar, sky: sky)
        onClose()
      }
    } headerRight: {
      HeaderButton(icon: .close, label: .close, action: onClose)
    }
  }

  private var characters: some View {
    TileGrid(items: Array(Profile.avatars.indices)) { index in
      let name = Profile.avatars[index]
      OptionTile(active: avatar == name) {
        avatar = name
      } content: {
        Image(decorative: name).resizable()
      }
      .accessibilityLabel("\(t(.avatar)) \(index + 1)")
    }
  }

  /// The skies, with their names.
  private var skies: some View {
    TileGrid(items: Sky.allCases) { kind in
      OptionTile(active: sky == kind, label: t(kind.text)) {
        sky = kind
      } content: {
        SkySample(sky: kind)
      }
    }
  }
}

/// The sky in its tile: 80% of it, in the middle and on whole pixels.
private struct SkySample: View {
  let sky: Sky
  @Environment(\.displayScale) private var displayScale

  var body: some View {
    GeometryReader { tile in
      let frame = Sky.Mark(x: 10, y: 10, size: .percentOfWidth(80), color: 0)
        .frame(in: tile.size, scale: displayScale)
      AvatarBackground(sky: sky)
        .frame(width: frame.width, height: frame.height)
        .clipShape(.rect(cornerRadius: 12, style: .circular))
        .offset(x: frame.minX, y: frame.minY)
    }
  }
}
