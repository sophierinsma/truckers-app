import SwiftUI

/// In the scrolling part of a screen with text fields: a tap next to them closes the
/// keyboard, as in the original. Put it anywhere in that part.
struct TapClosesKeyboard: UIViewRepresentable {
  func makeUIView(context: Context) -> Finder { Finder() }

  func updateUIView(_ view: Finder, context: Context) {}

  /// Looks for the scroll view it is in and listens there.
  final class Finder: UIView, UIGestureRecognizerDelegate {
    private lazy var tap: UITapGestureRecognizer = {
      let tap = UITapGestureRecognizer(target: self, action: #selector(close))
      tap.delegate = self
      tap.cancelsTouchesInView = false
      return tap
    }()

    override func didMoveToWindow() {
      super.didMoveToWindow()
      tap.view?.removeGestureRecognizer(tap)
      guard window != nil else { return }
      var parent = superview
      while let view = parent, !(view is UIScrollView) { parent = view.superview }
      parent?.addGestureRecognizer(tap)
    }

    @objc private func close() {
      window?.endEditing(true)
    }

    /// Not on a text field: there a tap moves the cursor.
    func gestureRecognizer(
      _ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch
    ) -> Bool {
      var touched = touch.view
      while let view = touched {
        if view is UITextInput { return false }
        touched = view.superview
      }
      return true
    }
  }
}
