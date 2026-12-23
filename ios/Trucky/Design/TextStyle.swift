import SwiftUI

/// How much the original makes all text bigger or smaller for the text size of the phone:
/// the table of React Native (RCTUtils.mm), without a limit.
func textScale(_ category: UIContentSizeCategory) -> CGFloat {
  switch category {
  case .extraSmall: 0.823
  case .small: 0.882
  case .medium: 0.941
  case .extraLarge: 1.118
  case .extraExtraLarge: 1.235
  case .extraExtraExtraLarge: 1.353
  case .accessibilityMedium: 1.786
  case .accessibilityLarge: 2.143
  case .accessibilityExtraLarge: 2.643
  case .accessibilityExtraExtraLarge: 3.143
  case .accessibilityExtraExtraExtraLarge: 3.571
  default: 1
  }
}

/// A text of the original: its values from the `StyleSheet`.
struct TextStyle: Sendable {
  var size: CGFloat
  var weight: Font.Weight = .regular
  var italic = false
  /// Without a color the text keeps the color around it.
  var color: Color?
  /// `letterSpacing`: the original does not make it bigger with the text size.
  var tracking: CGFloat = 0
  var uppercase = false
}

private struct TextStyleModifier: ViewModifier {
  let style: TextStyle
  @Environment(\.dynamicTypeSize) private var textSize

  func body(content: Content) -> some View {
    // A font with a size of its own: SwiftUI does not scale it a second time.
    let font = Font.system(
      size: style.size * textScale(UIContentSizeCategory(textSize)), weight: style.weight)
    let text =
      content
      .font(style.italic ? font.italic() : font)
      .kerning(style.tracking)
      .textCase(style.uppercase ? .uppercase : nil)
    // Without a color of its own the text must not set one at all.
    if let color = style.color {
      text.foregroundStyle(color)
    } else {
      text
    }
  }
}

extension View {
  func textStyle(_ style: TextStyle) -> some View {
    modifier(TextStyleModifier(style: style))
  }

  func textStyle(
    size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false, color: Color? = nil,
    tracking: CGFloat = 0
  ) -> some View {
    textStyle(
      TextStyle(size: size, weight: weight, italic: italic, color: color, tracking: tracking))
  }
}
