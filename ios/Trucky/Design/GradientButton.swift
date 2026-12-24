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

  @Environment(\.displayScale) private var displayScale

  private var height: CGFloat {
    small ? Theme.sizes.smallButtonHeight : Theme.sizes.buttonHeight
  }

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
          .modifier(CutBelow(height: height))
      }
      // The edge of an outline button makes it wider, as in the original.
      .padding(.horizontal, (small ? 14 : 20) + (gradient == nil ? 1.5 : 0))
      .frame(minWidth: minWidth)
      .frame(maxWidth: .infinity)
      .frame(height: height)
      .background {
        if let gradient {
          LinearFill(colors: gradient).clipShape(Capsule(style: .circular))
        } else {
          // In whole pixels, as the original draws it: 5 of them for 1.5 points at 3x.
          Capsule(style: .circular)
            .strokeBorder(contentColor, lineWidth: (1.5 * displayScale).rounded() / displayScale)
        }
      }
    }
    .buttonStyle(PressedButtonStyle())
  }
}

/// At the largest text sizes a label is higher than its button. The original then starts
/// it at the top of the button and cuts off what hangs out below.
private struct CutBelow: ViewModifier {
  let height: CGFloat

  func body(content: Content) -> some View {
    TopOfText(height: height) { content }.clipped()
  }

  private struct TopOfText: Layout {
    let height: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      let text = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
      return CGSize(width: text?.width ?? 0, height: min(text?.height ?? 0, height))
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      subviews.first?.place(
        at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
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
