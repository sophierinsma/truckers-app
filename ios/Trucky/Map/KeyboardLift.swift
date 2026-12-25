import SwiftUI

/// How far something whose bottom is at `containerBottom` (on screen) must go up to stay
/// above the keyboard: what `KeyboardAvoidingView` of the original adds as padding. A top
/// of 0 is what iOS can report with "Prefer Cross-Fade Transitions" on: no lift then.
func keyboardLift(containerBottom: CGFloat, keyboardTop: CGFloat) -> CGFloat {
  keyboardTop > 0 ? max(0, containerBottom - keyboardTop) : 0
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
      // Show and hide, as the original listens: a floating keyboard of an iPad says it
      // hides, and only that its frame changes.
      .onReceive(
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)
      ) { note in
        guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
          return
        }
        move(to: keyboardLift(containerBottom: bottom, keyboardTop: end.minY), with: note)
      }
      .onReceive(
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)
      ) { move(to: 0, with: $0) }
  }

  /// Moves along with the keyboard, as this notification of it says.
  private func move(to new: CGFloat, with note: Notification) {
    let duration = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double
    let curve = note.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? Int
    guard let duration, duration > 0 else {
      lift = new
      return
    }
    withAnimation(keyboardAnimation(duration: duration, curve: curve ?? 7)) { lift = new }
  }
}

extension View {
  /// Rises with the keyboard. For what stands at the bottom of a screen whose tree
  /// ignores the keyboard.
  func aboveKeyboard() -> some View {
    modifier(AboveKeyboard())
  }
}
