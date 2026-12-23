import SwiftUI
import Testing
@testable import Trucky

@Test func shades() {
  #expect(shade(0x2f6bff, 0.45) == 0x8daeff)
  #expect(shade(0x2f6bff, -0.4) == 0x1c4099)
}

@Test func lightColors() {
  #expect(isLight(0xe6e8f0))
  #expect(!isLight(0xd6334a))
}

// React Native's own table (RCTUtils.mm). Icons do not grow.
@Test func textGrowsLikeTheOriginal() {
  #expect(textScale(.extraSmall) == 0.823)
  #expect(textScale(.large) == 1)
  #expect(textScale(.extraExtraLarge) == 1.235)
  #expect(textScale(.accessibilityExtraExtraExtraLarge) == 3.571)
}

// SwiftUI hands the views its own sizes: each must find its row of the table.
@Test func textSizesOfSwiftUIFindTheirRow() {
  let scales = DynamicTypeSize.allCases.map { textScale(UIContentSizeCategory($0)) }
  #expect(scales == [0.823, 0.882, 0.941, 1, 1.118, 1.235, 1.353, 1.786, 2.143, 2.643, 3.143, 3.571])
}

// The garage and the avatar picker show their tiles four in a row.
@Test func tilesInRowsOfFour() {
  #expect(rowsOfFour([1, 2, 3, 4, 5]) == [[1, 2, 3, 4], [5, nil, nil, nil]])
  #expect(rowsOfFour([Int]()).isEmpty)
}

// The loading screen shows at least 1.6 seconds, so it never just flashes by.
@Test func loadingScreenStaysAMinimumTime() {
  #expect(LoadingScreen.wait(after: 0) == 1.6)
  #expect(abs(LoadingScreen.wait(after: 1) - 0.6) < 0.001)
  #expect(LoadingScreen.wait(after: 4) == 0)
}

@Test func theFiveTabsInOrder() {
  #expect(Tab.allCases == [.map, .garage, .cabin, .season, .profile])
  #expect(Tab.allCases.map(\.text) == [.tabMap, .tabGarage, .tabCabin, .tabSeason, .tabProfile])
}

// The original adds 0.001 point before it rounds the box of a text up to whole pixels
// (TextMeasurementRounding.h): the box of an icon is one pixel wider and higher.
@MainActor @Test(arguments: [24, 28] as [CGFloat]) func iconsTakeTheRoomOfTheOriginal(size: CGFloat) {
  let host = UIHostingController(rootView: Icon(.truckOutline, size: size, color: .white))
  let taken = host.sizeThatFits(in: CGSize(width: 500, height: 500))
  let pixel = 1 / host.traitCollection.displayScale
  #expect(abs(taken.width - (size + pixel)) < 0.01)
  #expect(abs(taken.height - (size + pixel)) < 0.01)
}

// SwiftUI puts views in the window with animations off. An animation made then ends at
// once, which leaves the blur at full.
@MainActor @Test func theBlurIsHeldPartWayAlsoWhereAnimationsAreOff() async throws {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  window.isHidden = false
  defer { window.isHidden = true }
  let view = PausedBlurView()
  view.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
  view.intensity = 25
  UIView.performWithoutAnimation { window.addSubview(view) }
  // It ends, if it does, when the screen is next drawn.
  try await Task.sleep(for: .milliseconds(500))
  let animator = try #require(view.animator)
  #expect(animator.state == .active)
  #expect(abs(animator.fractionComplete - 0.25) < 0.001)
  view.removeFromSuperview()
}

// The light glass of the folded card is rounder above than below, as in the original.
@MainActor @Test func theBlurCanBeRounderAbove() throws {
  let view = PausedBlurView()
  view.frame = CGRect(x: 0, y: 0, width: 200, height: 70)
  view.cornerRadius = 24
  view.topRadius = 28
  view.layoutIfNeeded()
  let mask = try #require(view.mask?.layer as? CAShapeLayer)
  let shape = try #require(mask.path)
  // Inside a corner of 24, outside one of 28.
  #expect(!shape.contains(CGPoint(x: 7.5, y: 7.5)))
  #expect(shape.contains(CGPoint(x: 7.5, y: 70 - 7.5)))
  #expect(view.layer.cornerRadius == 0)
}

// A paused animation finishes while the app is away: the blur has to be made again.
@MainActor @Test func theBlurIsHeldPartWayAgainWhenTheAppReturns() throws {
  let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
  let view = PausedBlurView()
  view.intensity = 25
  window.addSubview(view)
  let first = try #require(view.animator)
  #expect(abs(first.fractionComplete - 0.25) < 0.001)

  NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
  let second = try #require(view.animator)
  #expect(second !== first)
  #expect(abs(second.fractionComplete - 0.25) < 0.001)

  view.removeFromSuperview()
  #expect(view.animator == nil)
}

// The original mixes the color and the opacity of two stops each by themselves: halfway
// from half see-through red to nearly see-through blue is purple, not mostly red.
@MainActor @Test func seeThroughColorsMixAsInTheOriginal() throws {
  let renderer = ImageRenderer(
    content: LinearFill(colors: [Color(hex: 0xff0000, opacity: 0.8), Color(hex: 0x0000ff, opacity: 0)])
      .frame(width: 10, height: 100)
      .background(.black))
  let image = try #require(renderer.cgImage)
  var pixel = [UInt8](repeating: 0, count: 4)
  let context = try #require(
    CGContext(
      data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  context.draw(image, in: CGRect(x: -5, y: -50, width: image.width, height: image.height))
  // Half red and half blue, at 40%: 51 and 51. Premultiplied it would be 102 and 0.
  #expect(abs(Int(pixel[0]) - 51) <= 4 && abs(Int(pixel[2]) - 51) <= 4, "\(pixel)")
}
