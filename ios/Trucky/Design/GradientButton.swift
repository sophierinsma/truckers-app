import SwiftUI

/// The one button of the app: a pill, always the same height and text size. With
/// `gradient` it is filled (main actions), without it is an outline. It takes the width
/// it gets; in a row, add `.fixedSize(horizontal: true, vertical: false)`.
struct GradientButton: View {
  let label: String
  var icon: Icon.Name?
  var gradient: [Color]?
  /// The color of the edge, text and icon of an outline button.
  var outlineColor = Theme.colors.cyan
  /// For tight spots like the folded route card.
  var small = false
  /// Shows a spinner instead of the icon.
  var busy = false
  var minWidth: CGFloat?
  let action: () -> Void

  private var contentColor: Color {
    gradient == nil ? outlineColor : Theme.colors.textOnAccent
  }

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        if busy {
          ProgressView().tint(contentColor)
        } else if let icon {
          Icon(icon, size: small ? 16 : 20, color: contentColor)
        }
        Text(label)
          .textStyle(small ? Theme.type.smallButton : Theme.type.button)
          .foregroundStyle(contentColor)
          .lineLimit(1)
      }
      .padding(.horizontal, small ? 14 : 20)
      .frame(minWidth: minWidth)
      .frame(maxWidth: .infinity)
      .frame(height: small ? Theme.sizes.smallButtonHeight : Theme.sizes.buttonHeight)
      .background {
        if let gradient {
          LinearFill(colors: gradient).clipShape(Capsule(style: .circular))
        } else {
          Capsule(style: .circular).strokeBorder(contentColor, lineWidth: 1.5)
        }
      }
    }
    .buttonStyle(PressedButtonStyle())
  }
}

/// Slightly see-through while pressed, so you feel it react.
private struct PressedButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .contentShape(Capsule())
      .opacity(configuration.isPressed ? 0.8 : 1)
  }
}
