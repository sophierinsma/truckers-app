import SwiftUI

/// The loading screen when the app starts: the name on a retro sunset, with a glowing bar
/// that fills up.
struct LoadingScreen: View {
  /// True once the app is ready: the bar fills up and the screen fades away.
  let ready: Bool
  /// Called when the screen has faded away.
  let onFinished: () -> Void

  /// How long the screen shows at least, so it never just flashes by.
  private nonisolated static let minimumTime = 1.6

  /// How long a ready app still waits, so many seconds after the screen appeared.
  nonisolated static func wait(after shown: TimeInterval) -> TimeInterval {
    max(0, minimumTime - shown)
  }

  @State private var appeared = Date()
  @State private var progress: CGFloat = 0
  @State private var logoShown = false
  @State private var fadedOut = false

  var body: some View {
    GeometryReader { screen in
      ZStack {
        // The night sky turning into a sunset towards the bottom right.
        LinearFill(
          colors: [0x06102a, 0x0d1440, 0x2a1060, 0x7a1a6e, 0xd4405a, 0xff7a2e].map {
            Color(hex: $0)
          },
          locations: [0, 0.3, 0.55, 0.75, 0.9, 1], start: UnitPoint(x: 0.2, y: 0),
          end: UnitPoint(x: 0.9, y: 1))
        VStack(spacing: 0) {
          logo
            .padding(.bottom, 36)
          bar
          Text(t(.loading))
            .textStyle(size: 13, weight: .semibold, color: Theme.colors.textMuted, tracking: 5)
            .padding(.top, 16)
        }
        .frame(width: screen.size.width * 0.7)
        .opacity(logoShown ? 1 : 0)
        .offset(y: logoShown ? 0 : 12)
      }
      .frame(width: screen.size.width, height: screen.size.height)
    }
    .background(Theme.colors.background)
    .ignoresSafeArea()
    .opacity(fadedOut ? 0 : 1)
    .onAppear {
      // Ease out: cubic for the logo, quad for the bar, which waits at 80%.
      withAnimation(.timingCurve(1.0 / 3, 1, 2.0 / 3, 1, duration: 0.6)) { logoShown = true }
      withAnimation(Self.easeOutQuad(duration: Self.minimumTime)) { progress = 0.8 }
    }
    .task(id: ready) {
      guard ready else { return }
      do {
        try await Task.sleep(for: .seconds(Self.wait(after: -appeared.timeIntervalSinceNow)))
        withAnimation(Self.easeOutQuad(duration: 0.3)) { progress = 1 }
        try await Task.sleep(for: .seconds(0.3))
        withAnimation(Animation(OriginalEaseInOut(duration: 0.45))) { fadedOut = true }
        try await Task.sleep(for: .seconds(0.45))
        onFinished()
      } catch {
        // The screen went away: nothing left to do.
      }
    }
  }

  private static func easeOutQuad(duration: TimeInterval) -> Animation {
    .timingCurve(1.0 / 3, 2.0 / 3, 2.0 / 3, 1, duration: duration)
  }

  /// A slanted glowing cyan bar and the name.
  private var logo: some View {
    YogaRow(spacing: 14) {
      RoundedRectangle(cornerRadius: 5, style: .circular)
        .fill(Theme.colors.cyan)
        .frame(width: 9, height: 56)
        // The glow slants along with the bar, as in the original.
        .glow(Theme.colors.cyan, opacity: 1, radius: 10)
        .skewed(degrees: -16)
      Text(verbatim: "Trucky")
        .textStyle(size: 60, weight: .black, italic: true, color: Theme.colors.text, tracking: -1)
        // The original cuts the slant of the last letter off at the edge of the text.
        .clipped()
    }
  }

  private var bar: some View {
    GeometryReader { track in
      RoundedRectangle(cornerRadius: 5, style: .circular)
        .fill(Theme.colors.cyan)
        .frame(width: track.size.width * progress)
        .glow(Theme.colors.cyan, opacity: 0.9, radius: 8)
    }
    .padding(3)  // 2 points of room inside an edge of 1
    .frame(height: 14)
    // The edge lies under the glow of the fill, as in the original.
    .background {
      let track = RoundedRectangle(cornerRadius: 7, style: .circular)
      track.fill(Color(hex: 0x050a1e, opacity: 0.7))
      track.strokeBorder(.white.opacity(0.12), lineWidth: 1)
    }
  }
}
