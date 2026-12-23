import SwiftUI

/// The dark blur of the original (expo-blur): the effect of iOS, held part of the way
/// with a paused animation. `intensity` goes from 0 to 100.
struct BlurView: UIViewRepresentable {
  let intensity: Double
  /// The view clips itself: a mask of SwiftUI around it would break the blur.
  var cornerRadius: CGFloat = 0
  /// Which corners are round.
  var corners = Corners.all

  enum Corners {
    case all, top

    var mask: CACornerMask {
      let top: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
      return self == .top ? top : top.union([.layerMinXMaxYCorner, .layerMaxXMaxYCorner])
    }
  }

  func makeUIView(context: Context) -> PausedBlurView {
    PausedBlurView()
  }

  func updateUIView(_ view: PausedBlurView, context: Context) {
    view.cornerRadius = cornerRadius
    view.layer.maskedCorners = corners.mask
    view.intensity = intensity
  }
}

final class PausedBlurView: UIVisualEffectView {
  var intensity: Double = 0 {
    didSet { if intensity != oldValue { restart() } }
  }
  var cornerRadius: CGFloat = 0 {
    didSet { setNeedsLayout() }
  }
  private(set) var animator: UIViewPropertyAnimator?

  init() {
    super.init(effect: nil)
    clipsToBounds = true
    isUserInteractionEnabled = false
    // A paused animation finishes while the app is away: the blur would be at full.
    NotificationCenter.default.addObserver(
      self, selector: #selector(restart), name: UIApplication.didBecomeActiveNotification,
      object: nil)
  }

  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    layer.cornerRadius = min(cornerRadius, bounds.width / 2, bounds.height / 2)
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    restart()
  }

  @objc private func restart() {
    // An animator that is thrown away while paused crashes: stop it first.
    animator?.stopAnimation(true)
    animator = nil
    effect = nil
    guard window != nil else { return }
    // SwiftUI puts views in the window with animations off. An animation made then ends at
    // once: the blur would be at full.
    let enabled = UIView.areAnimationsEnabled
    UIView.setAnimationsEnabled(true)
    defer { UIView.setAnimationsEnabled(enabled) }
    let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [unowned self] in
      effect = UIBlurEffect(style: .dark)
    }
    // expo-blur never goes below 1%.
    animator.fractionComplete = min(max(intensity / 100, 0.01), 1)
    self.animator = animator
  }
}
