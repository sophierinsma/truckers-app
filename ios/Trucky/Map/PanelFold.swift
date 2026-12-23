import SwiftUI

/// How the route panel folds into the floating card and back, and how both follow a
/// finger. The numbers are those of src/components/RoutePanel.tsx.
@MainActor @Observable
final class PanelFold {
  /// Runs a change with an animation and says when it is over.
  typealias Animate = @MainActor (Animation, () -> Void, @escaping @MainActor () -> Void) -> Void

  /// `Animated.spring` with speed 16 and bounciness 3.
  static let spring = Animation.interpolatingSpring(mass: 1, stiffness: 427.1, damping: 35.82)
  private static let panelDown = Animation(OriginalEaseInOut(duration: 0.2))
  private static let cardDown = Animation(OriginalEaseInOut(duration: 0.15))
  /// How far below its place the card starts when it slides in.
  private static let cardSlide: CGFloat = 140

  /// Whether a finger that has moved this far takes hold of the card: up or down more
  /// than 8 points. Sideways it stays a tap, as in the original.
  static func takesCard(_ translation: CGSize) -> Bool {
    abs(translation.height) > 8
  }

  /// Folded down: only the small card.
  private(set) var folded = true
  /// How far the panel and the card are moved down from their place.
  private(set) var panelOffset: CGFloat = 0
  private(set) var cardOffset: CGFloat = 0
  /// How far down the panel goes when it folds.
  var panelHeight: CGFloat = 400

  /// The finger on the handle or on the card.
  private struct Finger {
    /// Where the finger was when it took over: the card measures from there.
    var from: CGSize
    var moved: CGSize
    var time: Date
    /// Downwards, in points per millisecond, over the last step.
    var speed = 0.0
  }

  @ObservationIgnored private var finger: Finger?
  /// On the way out: nothing else may start until the other one is there.
  @ObservationIgnored private var leaving = false
  @ObservationIgnored private let animate: Animate

  init(animate: @escaping Animate = PanelFold.withSwiftUI) {
    self.animate = animate
  }

  static func withSwiftUI(
    _ animation: Animation, _ change: () -> Void, _ done: @escaping @MainActor () -> Void
  ) {
    withAnimation(animation, change) { MainActor.assumeIsolated(done) }
  }

  /// Slides the panel all the way down, then lets the card come up.
  func fold() {
    guard !folded, !leaving else { return }
    leave(Self.panelDown) {
      panelOffset = panelHeight
    } then: { [self] in
      cardOffset = Self.cardSlide
      folded = true
    }
  }

  /// Slides the card down, then lets the panel come up from below.
  func unfold() {
    guard folded, !leaving else { return }
    leave(Self.cardDown) {
      cardOffset = Self.cardSlide
    } then: { [self] in
      panelOffset = panelHeight
      folded = false
    }
  }

  private func leave(
    _ animation: Animation, _ change: () -> Void, then swap: @escaping @MainActor () -> Void
  ) {
    leaving = true
    finger = nil
    animate(animation, change) { [self] in
      leaving = false
      swap()
    }
  }

  /// The panel or the card is on screen: it springs to its place.
  func appeared() {
    settle()
  }

  private func settle() {
    animate(Self.spring) {
      if folded { cardOffset = 0 } else { panelOffset = 0 }
    } _: {
    }
  }

  // MARK: - The finger

  /// The finger has moved this far since it came down.
  func drag(translation: CGSize, at time: Date) {
    guard !leaving else { return }
    var now: Finger
    if let last = finger {
      now = last
      let milliseconds = time.timeIntervalSince(last.time) * 1000
      if milliseconds > 0 {
        now.speed = (translation.height - last.from.height - last.moved.height) / milliseconds
      }
      now.moved = CGSize(
        width: translation.width - last.from.width, height: translation.height - last.from.height)
      now.time = time
    } else if folded {
      guard Self.takesCard(translation) else { return }
      now = Finger(from: translation, moved: .zero, time: time)
    } else {
      now = Finger(from: .zero, moved: translation, time: time)
    }
    finger = now
    // The panel only goes down, the card only up, at half the speed so it feels heavy.
    if folded {
      cardOffset = min(0, now.moved.height * 0.5)
    } else {
      panelOffset = max(0, now.moved.height)
    }
  }

  /// `onCard`: whether the finger is still on the card.
  func release(onCard: Bool = false) {
    guard let finger else {
      // The gesture also takes a finger that only slid sideways, which cancels the tap on
      // the card's buttons. The original only takes over up or down, so it is still a tap.
      if onCard { unfold() }
      return
    }
    self.finger = nil
    let (moved, speed) = (finger.moved, finger.speed)
    if folded {
      if moved.height < -40 || speed < -0.5 { unfold() } else { settle() }
    } else {
      // A tap on the handle folds too.
      let tap = abs(moved.height) < 5 && abs(moved.width) < 5
      if tap || moved.height > 100 || speed > 0.5 { fold() } else { settle() }
    }
  }

  /// The system took the finger away.
  func cancelDrag() {
    guard finger != nil else { return }
    finger = nil
    settle()
  }
}
