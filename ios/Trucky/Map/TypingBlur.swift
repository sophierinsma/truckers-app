import SwiftUI

/// Closes the keyboard, whichever field it is typing in.
@MainActor func closeKeyboard() {
  UIApplication.shared.sendAction(
    #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

/// While you type, a blurred layer lies over the map. A tap on it closes the keyboard.
/// Without the keyboard it is not there at all.
final class TypingBlurView: UIView {
  private static let fadeTime = 0.25

  private(set) var blur: PausedBlurView?
  private var typing = false

  override init(frame: CGRect) {
    super.init(frame: frame)
    alpha = 0
    isHidden = true
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(keyboardShows), name: UIResponder.keyboardWillShowNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(keyboardHides), name: UIResponder.keyboardWillHideNotification,
      object: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    typing && bounds.contains(point) ? self : nil
  }

  @objc private func keyboardShows() { setTyping(true) }
  @objc private func keyboardHides() { setTyping(false) }

  @objc private func tapped() { closeKeyboard() }

  private func setTyping(_ new: Bool) {
    guard new != typing else { return }
    typing = new
    if new {
      isHidden = false
      if blur == nil {
        let blur = PausedBlurView()
        blur.intensity = 30
        blur.frame = bounds
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(blur)
        self.blur = blur
      }
    }
    fade(to: new ? 1 : 0)
  }

  /// With the curve of the original, which no animation of UIKit has.
  private func fade(to target: Float) {
    let from = layer.presentation()?.opacity ?? layer.opacity
    let curve = OriginalEaseInOut(duration: Self.fadeTime)
    let animation = CAKeyframeAnimation(keyPath: "opacity")
    animation.values = (0...15).map { step in
      from + (target - from) * Float(curve.progress(at: Self.fadeTime * Double(step) / 15))
    }
    animation.duration = Self.fadeTime
    CATransaction.begin()
    CATransaction.setCompletionBlock { [weak self] in
      // Not when the keyboard came back during the fade.
      guard let self, !typing else { return }
      blur?.removeFromSuperview()
      blur = nil
      isHidden = true
    }
    layer.opacity = target
    layer.add(animation, forKey: "fade")
    CATransaction.commit()
  }
}

struct TypingBlur: UIViewRepresentable {
  func makeUIView(context: Context) -> TypingBlurView { TypingBlurView() }
  func updateUIView(_ view: TypingBlurView, context: Context) {}
}
