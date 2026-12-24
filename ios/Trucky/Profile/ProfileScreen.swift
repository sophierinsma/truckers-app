import SwiftUI

/// Your driver profile, with example numbers, and the two screens that open on top of it.
struct ProfileScreen: View {
  enum Opened { case settings, picture }

  /// Example friends: their character and their sky.
  private static let friends: [(avatar: String, sky: Sky)] = [
    ("avatar-12", .sunny), ("avatar-22", .clear), ("avatar-31", .winter), ("avatar-42", .autumn),
  ]

  private let store: ProfileStore
  @State private var opened: Opened?

  init(store: ProfileStore, opened: Opened? = nil) {
    self.store = store
    _opened = State(initialValue: opened)
  }

  var body: some View {
    ZStack {
      profile
        // Nothing under an open screen can be reached, also not with a screen reader.
        .allowsHitTesting(opened == nil)
        .accessibilityHidden(opened != nil)
      // They open and close at once, without animation.
      switch opened {
      case .settings: SettingsScreen(store: store) { opened = nil }
      case .picture: AvatarPickerScreen(store: store) { opened = nil }
      case nil: EmptyView()
      }
    }
  }

  private var profile: some View {
    Screen(title: t(.driverProfile), dusk: true) {
      header
      statistics
      about
      friends
    } headerRight: {
      HeaderButton(icon: .cogOutline, label: .settings) { opened = .settings }
    }
  }

  /// Name, level and XP. Tap the picture to choose another one.
  private var header: some View {
    let xp = PreviewData.Driver.xp
    let next = PreviewData.Driver.xpForNextLevel
    return Card {
      HStack(spacing: 16) {
        picture
        VStack(alignment: .leading, spacing: 6) {
          Text(store.saved.name)
            .textStyle(size: 24, weight: .bold, color: Theme.colors.text)
            .lineLimit(1)
          Tag(text: t(.level, ["level": PreviewData.Driver.level]), color: Theme.colors.purple)
          Text(verbatim: "\(grouped(xp)) / \(grouped(next)) XP")
            .textStyle(size: 13, color: Theme.colors.textMuted)
          ProgressBar(progress: Double(xp) / Double(next))
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  private var picture: some View {
    Button {
      opened = .picture
    } label: {
      AvatarFrame(size: 96, radius: 20, sky: store.saved.sky, avatar: store.saved.avatar)
        // A small pencil in the corner, to show you can change it.
        .overlay(alignment: .bottomTrailing) {
          CircleIcon(icon: .pencil, size: 14, color: Theme.colors.textOnAccent, side: 26)
            .background(Theme.colors.cyan, in: .circle)
            .overlay(Circle().strokeBorder(Theme.colors.background, lineWidth: 2))
            .offset(x: 4, y: 4)
        }
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityLabel(t(.profilePicture))
  }

  private var statistics: some View {
    Card {
      HStack(alignment: .top, spacing: 0) {
        stat(.roadVariant, "\(grouped(PreviewData.Driver.totalKm)) km", .totalDistance)
        stat(.flagOutline, "\(PreviewData.Driver.countries)", .countries)
        stat(.trophyOutline, "\(PreviewData.Driver.achievements)", .achievements)
      }
      .frame(minWidth: 0, maxWidth: .infinity)
    }
  }

  private func stat(_ icon: Icon.Name, _ value: String, _ label: TextKey) -> some View {
    VStack(spacing: 4) {
      Icon(icon, size: 26, color: Theme.colors.text)
      Text(value)
        .textStyle(size: 16, weight: .bold, color: Theme.colors.text)
      Text(t(label))
        .textStyle(size: 12, color: Theme.colors.textMuted)
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
  }

  private var about: some View {
    let bio = store.saved.bio
    return Card {
      cardTitle(t(.about))
      // As in the original, the text may be as wide as the whole card next to the icon,
      // so a long one runs out on the right.
      YogaRow(spacing: 8) {
        Icon(.truckOutline, size: 20, color: Theme.colors.textMuted)
        AboutText(
          text: bio.isEmpty ? t(.noBio) : bio,
          color: bio.isEmpty ? Theme.colors.textMuted : Theme.colors.text)
      }
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
  }

  private var friends: some View {
    Card {
      cardTitle(t(.friends, ["count": PreviewData.Driver.friendCount]))
      HStack(spacing: 10) {
        ForEach(Self.friends, id: \.avatar) { friend in
          AvatarFrame(size: 52, radius: 26, sky: friend.sky, avatar: friend.avatar)
        }
        // Adding friends is not there yet.
        CircleIcon(icon: .plus, size: 28, color: Theme.colors.text, side: 52)
          .background(Theme.colors.input, in: .circle)
          .overlay(Circle().strokeBorder(Theme.colors.border, lineWidth: 2))
      }
    }
  }

  private func cardTitle(_ text: String) -> some View {
    Text(text)
      .textStyle(Theme.type.cardTitle)
      .padding(.bottom, 10)
  }
}

/// An icon in the middle of a circle. Half a pixel is rounded down, as in the original.
private struct CircleIcon: View {
  let icon: Icon.Name
  let size: CGFloat
  let color: Color
  let side: CGFloat
  @Environment(\.displayScale) private var displayScale

  var body: some View {
    // The box of an icon is one pixel larger than its size.
    let room = ((side - size) * displayScale - 1) / 2
    let margin = room.rounded(.down) / displayScale
    Icon(icon, size: size, color: color)
      .offset(x: margin, y: margin)
      .frame(width: side, height: side, alignment: .topLeading)
  }
}
