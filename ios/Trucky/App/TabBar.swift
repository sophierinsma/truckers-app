import SwiftUI

/// The main parts of the app, in the order of the bar.
enum Tab: CaseIterable {
  case map, garage, cabin, season, profile

  var icon: Icon.Name {
    switch self {
    case .map: .mapMarkerOutline
    case .garage: .truckOutline
    case .cabin: .bedOutline
    case .season: .crownOutline
    case .profile: .accountOutline
    }
  }

  var text: TextKey {
    switch self {
    case .map: .tabMap
    case .garage: .tabGarage
    case .cabin: .tabCabin
    case .season: .tabSeason
    case .profile: .tabProfile
    }
  }
}

extension Tab {
  /// The tab to be on once driving starts or stops. A route can still be on its way when
  /// the driver looks at another tab: then the map comes back, so that no other screen
  /// with its controls is there while driving (safety first).
  func after(driving: Bool) -> Tab { driving ? .map : self }
}

/// The bar at the bottom of the screen. It is drawn by the app, as in the original.
struct TabBar: View {
  let active: Tab
  /// The width of the screen.
  let width: CGFloat
  /// The room of the home bar of the iPhone.
  let bottomInset: CGFloat
  let onChange: (Tab) -> Void

  @Environment(\.displayScale) private var displayScale

  /// The width a label may take: from the left edge of its tab rounded down to the right
  /// edge rounded up to whole pixels, as the original lays out a text.
  static func labelRoom(_ index: Int, of count: Int, across width: CGFloat, displayScale: CGFloat)
    -> CGFloat
  {
    let tab = width * displayScale / CGFloat(count)
    // A little off, so a whole number stays one.
    let left = (CGFloat(index) * tab + 0.001).rounded(.down)
    let right = (CGFloat(index + 1) * tab - 0.001).rounded(.up)
    return (right - left) / displayScale
  }

  var body: some View {
    VStack(spacing: 0) {
      Theme.colors.border.frame(height: 1)
      HStack(alignment: .top, spacing: 0) {
        ForEach(Tab.allCases, id: \.self) { tab in button(tab) }
      }
      .padding(.bottom, max(bottomInset, 8))
    }
    .background(Theme.colors.background)
  }

  private func button(_ tab: Tab) -> some View {
    let chosen = tab == active
    let color = chosen ? Theme.colors.cyan : Theme.colors.textMuted
    return Button {
      onChange(tab)
    } label: {
      VStack(spacing: 0) {
        indicator(chosen)
          .padding(.bottom, 8)
        Icon(tab.icon, size: 28, color: color)
        Text(t(tab.text))
          .textStyle(size: 12, weight: .semibold, color: color)
          .frame(
            width: Self.labelRoom(
              Tab.allCases.firstIndex(of: tab) ?? 0, of: Tab.allCases.count, across: width,
              displayScale: displayScale)
          )
          // The tab stays as wide as its share.
          .frame(minWidth: 0, maxWidth: .infinity)
          .padding(.top, 2)
      }
      .frame(maxWidth: .infinity)
      .padding(.bottom, 4)
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityAddTraits(chosen ? .isSelected : [])
  }

  /// A glowing line above the active tab, 60% as wide as the tab.
  private func indicator(_ shown: Bool) -> some View {
    GeometryReader { tab in
      if shown {
        RoundedRectangle(cornerRadius: 2, style: .circular)
          .fill(Theme.colors.cyan)
          .glow(Theme.colors.cyan, opacity: 0.8, radius: 6)
          .frame(width: tab.size.width * 0.6)
          .frame(maxWidth: .infinity)
      }
    }
    .frame(height: 3)
  }
}
