import SwiftUI

extension Color {
  /// A color written as 0xrrggbb, in sRGB.
  init(hex: UInt32, opacity: Double = 1) {
    self.init(
      .sRGB,
      red: Double((hex >> 16) & 255) / 255,
      green: Double((hex >> 8) & 255) / 255,
      blue: Double(hex & 255) / 255,
      opacity: opacity)
  }
}

/// Make a color lighter (amount > 0) or darker (amount < 0), from -1 to 1.
func shade(_ hex: UInt32, _ amount: Double) -> UInt32 {
  let target: Double = amount > 0 ? 255 : 0
  return [16, 8, 0].reduce(0) { result, shift in
    let channel = Double((hex >> shift) & 255)
    return result | UInt32((channel + (target - channel) * abs(amount)).rounded()) << shift
  }
}

/// Is this a light color? Then a dark check mark is easier to see on it.
func isLight(_ hex: UInt32) -> Bool {
  let red = Double((hex >> 16) & 255)
  let green = Double((hex >> 8) & 255)
  let blue = Double(hex & 255)
  return red * 0.3 + green * 0.6 + blue * 0.1 > 180
}

/// The look of the app: the same names and values as `theme.ts` of the original.
enum Theme {
  static let colors = Colors()
  static let sizes = Sizes()
  static let gradients = Gradients()
  static let type = TextStyles()
  static let sunset = Sunset()

  struct Colors: Sendable {
    let background = Color(hex: 0x091224)
    let panel = Color(hex: 0x0b1325)
    let input = Color(hex: 0x15213b)
    let panelGlass = Color(hex: 0x0b1325, opacity: 0.58)
    let panelGlassLight = Color(hex: 0x0b1325, opacity: 0.35)
    let glassBorder = Color(hex: 0xffffff, opacity: 0.14)
    let cyan = Color(hex: 0x33e3fc)
    let purple = Color(hex: 0x9a61fd)
    let amber = Color(hex: 0xf5b54a)
    let text = Color(hex: 0xffffff)
    let textMuted = Color(hex: 0xa0a6bb)
    let textOnAccent = Color(hex: 0x091224)
    let error = Color(hex: 0xff6b8b)
    let border = Color(hex: 0x22314f)
  }

  struct Sizes: Sendable {
    let buttonHeight: CGFloat = 48
    let smallButtonHeight: CGFloat = 36
    let cardRadius: CGFloat = 22
    let tileRadius: CGFloat = 18
  }

  /// Gradients for buttons from top to bottom; purple (XP bars) from left to right.
  struct Gradients: Sendable {
    let cyan = [Color(hex: 0x6cf3ff), Color(hex: 0x1fc8ef)]
    let amber = [Color(hex: 0xffb850), Color(hex: 0xfb8c35)]
    let purple = [Color(hex: 0x7b5cff), Color(hex: 0xc77dff)]
  }

  /// The retro sunset: from the bottom left (invisible) to the top right corner.
  struct Sunset: Sendable {
    let colors = [
      Color(hex: 0x0b1325, opacity: 0),
      Color(hex: 0x0b1325, opacity: 0),
      Color(hex: 0x7b2cbf, opacity: 0.45),
      Color(hex: 0xff4878, opacity: 0.5),
      Color(hex: 0xffa046, opacity: 0.55),
    ]
    let locations: [CGFloat] = [0, 0.5, 0.7, 0.85, 1]
  }

  /// The text styles that are the same everywhere. Use with `.textStyle(_:)`.
  struct TextStyles: Sendable {
    let title = TextStyle(size: 24, weight: .heavy, italic: true, color: Color(hex: 0xffffff))
    let label = TextStyle(
      size: 13, weight: .bold, color: Color(hex: 0xa0a6bb), tracking: 1.5, uppercase: true)
    let cardTitle = TextStyle(size: 16, weight: .bold, color: Color(hex: 0xffffff))
    let body = TextStyle(size: 16, color: Color(hex: 0xffffff))
    let hint = TextStyle(size: 14, color: Color(hex: 0xa0a6bb))
    // The buttons take their color from the button.
    let button = TextStyle(size: 16, weight: .bold)
    let smallButton = TextStyle(size: 14, weight: .bold)
  }
}
