import SwiftUI

/// The curve of an `Animated.timing` of the original without an easing of its own:
/// inOut(ease). SwiftUI's `.easeInOut` is another curve.
struct OriginalEaseInOut: CustomAnimation {
  let duration: TimeInterval

  /// How far the animation is after so many seconds, from 0 to 1.
  func progress(at time: TimeInterval) -> Double {
    let ease = UnitCurve.bezier(
      startControlPoint: UnitPoint(x: 0.42, y: 0), endControlPoint: UnitPoint(x: 1, y: 1))
    let t = min(max(time / duration, 0), 1)
    return t < 0.5 ? ease.value(at: 2 * t) / 2 : 1 - ease.value(at: 2 * (1 - t)) / 2
  }

  func animate<V: VectorArithmetic>(
    value: V, time: TimeInterval, context: inout AnimationContext<V>
  ) -> V? {
    // nil ends the animation.
    time < duration ? value.scaled(by: progress(at: time)) : nil
  }
}
