import SwiftUI

/// How far something whose bottom is at `containerBottom` (on screen) must go up to stay
/// above the keyboard: what `KeyboardAvoidingView` of the original adds as padding.
func keyboardLift(containerBottom: CGFloat, keyboardTop: CGFloat) -> CGFloat {
  max(0, containerBottom - keyboardTop)
}

/// The animation the keyboard moves with.
func keyboardAnimation(duration: Double, curve: Int) -> Animation {
  switch curve {
  case UIView.AnimationCurve.easeIn.rawValue: .easeIn(duration: duration)
  case UIView.AnimationCurve.easeOut.rawValue: .easeOut(duration: duration)
  case UIView.AnimationCurve.linear.rawValue: .linear(duration: duration)
  case UIView.AnimationCurve.easeInOut.rawValue: .easeInOut(duration: duration)
  // The keyboard's own curve (7) has no name. UIKit makes this spring of it, whatever
  // the duration says.
  default: .interpolatingSpring(mass: 3, stiffness: 1000, damping: 500)
  }
}

private struct AboveKeyboard: ViewModifier {
  @State private var lift: CGFloat = 0
  @State private var bottom: CGFloat = 0

  func body(content: Content) -> some View {
    content
      .offset(y: -lift)
      // Outside the offset: where the view is without it.
      .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bottom = $0 }
      .onReceive(
        NotificationCenter.default.publisher(
          for: UIResponder.keyboardWillChangeFrameNotification)
      ) { note in
        guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
          return
        }
        let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
        let curve = note.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int
        let new = keyboardLift(containerBottom: bottom, keyboardTop: end.minY)
        guard let duration, duration > 0 else {
          lift = new
          return
        }
        withAnimation(keyboardAnimation(duration: duration, curve: curve ?? 7)) { lift = new }
      }
  }
}

extension View {
  /// Rises with the keyboard. For what stands at the bottom of a screen whose tree
  /// ignores the keyboard.
  func aboveKeyboard() -> some View {
    modifier(AboveKeyboard())
  }
}
