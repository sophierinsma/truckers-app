import Testing
@testable import Trucky

// Animated.timing without an easing is inOut(ease), with ease = bezier(0.42, 0, 1, 1): the
// first half follows that curve at double speed, the second half is its mirror image.
@Test func theFadeFollowsTheCurveOfTheOriginal() {
  let fade = OriginalEaseInOut(duration: 0.45)
  #expect(fade.progress(at: 0) == 0)
  #expect(abs(fade.progress(at: 0.1125) - 0.1577) < 0.0005)
  #expect(abs(fade.progress(at: 0.225) - 0.5) < 0.0005)
  #expect(abs(fade.progress(at: 0.3375) - 0.8423) < 0.0005)
  #expect(fade.progress(at: 0.45) == 1)
}
