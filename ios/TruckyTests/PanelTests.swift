import SwiftUI
import Testing
import UIKit
@testable import Trucky

// What src/components/RoutePanel.tsx does that needs no screen.

private let down = Animation(OriginalEaseInOut(duration: 0.2))

/// Keeps the animations instead of running them; a test says when they are over.
@MainActor private final class Animator {
  var animations: [Animation] = []
  private var endings: [@MainActor () -> Void] = []

  func animate(
    _ animation: Animation, _ change: () -> Void, _ done: @escaping @MainActor () -> Void
  ) {
    animations.append(animation)
    change()
    endings.append(done)
  }

  /// Ends what runs now.
  func end() {
    let over = endings
    endings = []
    over.forEach { $0() }
  }
}

private let start = Date(timeIntervalSinceReferenceDate: 0)

@MainActor private func foldedCard() -> (PanelFold, Animator) {
  let animator = Animator()
  return (PanelFold(animate: animator.animate), animator)
}

/// An open panel, 400 high, at rest.
@MainActor private func openPanel() -> (PanelFold, Animator) {
  let (fold, animator) = foldedCard()
  fold.unfold()
  animator.end()
  fold.appeared()
  animator.end()
  fold.panelHeight = 400
  animator.animations = []
  return (fold, animator)
}

/// A finger that moves in steps of 100 ms.
@MainActor private func drag(_ fold: PanelFold, _ points: [CGSize], interval: Double = 0.1) {
  for (step, point) in points.enumerated() {
    fold.drag(translation: point, at: start + Double(step) * interval)
  }
}

private func y(_ height: CGFloat) -> CGSize { CGSize(width: 0, height: height) }

// MARK: - Folding

@MainActor @Test func theCardGoesDownAndThePanelSpringsUp() {
  let (fold, animator) = foldedCard()
  #expect(fold.folded)
  fold.panelHeight = 400
  fold.unfold()
  #expect(fold.cardOffset == 140)
  #expect(fold.folded)
  animator.end()
  #expect(!fold.folded)
  #expect(fold.panelOffset == 400)
  fold.appeared()
  #expect(fold.panelOffset == 0)
  #expect(
    animator.animations == [Animation(OriginalEaseInOut(duration: 0.15)), PanelFold.spring])
}

@MainActor @Test func thePanelGoesDownByItsHeightAndTheCardSpringsUp() {
  let (fold, animator) = openPanel()
  fold.fold()
  #expect(fold.panelOffset == 400)
  #expect(!fold.folded)
  animator.end()
  #expect(fold.folded)
  #expect(fold.cardOffset == 140)
  fold.appeared()
  #expect(fold.cardOffset == 0)
  #expect(animator.animations == [down, PanelFold.spring])
}

@MainActor @Test func aSecondTapWhileItMovesDoesNothing() {
  let (fold, animator) = openPanel()
  fold.fold()
  fold.fold()
  // A finger on the handle meanwhile: it neither stops the panel nor folds it again.
  drag(fold, [y(0), y(30)])
  fold.release()
  fold.cancelDrag()
  #expect(fold.panelOffset == 400)
  #expect(animator.animations == [down])
  animator.end()
  #expect(fold.folded)

  let (card, cardAnimator) = foldedCard()
  card.unfold()
  card.unfold()
  drag(card, [y(-10), y(-200)])
  card.release()
  #expect(card.cardOffset == 140)
  #expect(cardAnimator.animations.count == 1)
}

// MARK: - Dragging the handle

@MainActor @Test(arguments: [
  (CGSize(width: 0, height: 0), true),
  (CGSize(width: 4, height: -4), true),
  (CGSize(width: 0, height: 6), false),
  (CGSize(width: 6, height: 0), false),
  (CGSize(width: 0, height: 100), false),
  (CGSize(width: 0, height: 101), true),
])
func aSlowDragFoldsPast100PointsAndATapFoldsToo(end: CGSize, folds: Bool) {
  let (fold, animator) = openPanel()
  // Slow: the last step stands still.
  drag(fold, [.zero, end, end])
  fold.release()
  #expect(animator.animations == [folds ? down : PanelFold.spring])
  #expect(fold.panelOffset == (folds ? 400 : 0))
}

@MainActor @Test func thePanelFollowsTheFingerOnlyDownwards() {
  let (fold, _) = openPanel()
  drag(fold, [y(0), y(60)])
  #expect(fold.panelOffset == 60)
  drag(fold, [y(-60)])
  #expect(fold.panelOffset == 0)
}

@MainActor @Test(arguments: [(60.0, true), (50.0, false)])
func aFlickDownFolds(last: Double, folds: Bool) {
  let (fold, _) = openPanel()
  // 100 ms after 0: 60 points is 0.6 points per ms, 50 is just not more than 0.5.
  drag(fold, [y(0), y(last)])
  fold.release()
  #expect(fold.panelOffset == (folds ? 400 : 0))
}

@MainActor @Test func aDragThatIsTakenAwaySpringsBack() {
  let (fold, animator) = openPanel()
  drag(fold, [y(0), y(150)])
  fold.cancelDrag()
  #expect(fold.panelOffset == 0)
  #expect(animator.animations == [PanelFold.spring])
  // After a release there is nothing left to take away.
  drag(fold, [y(0), y(150), y(150)])
  fold.release()
  fold.cancelDrag()
  #expect(fold.panelOffset == 400)
}

// MARK: - Swiping the card

@MainActor @Test func theCardFollowsAtHalfSpeedOnceTheFingerHasGoneUp8Points() {
  let (fold, animator) = foldedCard()
  drag(fold, [y(0), y(-8), CGSize(width: 40, height: -3)])
  #expect(fold.cardOffset == 0)
  // It takes over here and measures from this point, as the original does.
  drag(fold, [y(-10), y(-70)])
  #expect(fold.cardOffset == -30)
  drag(fold, [y(30)])
  #expect(fold.cardOffset == 0)
  #expect(animator.animations.isEmpty)
}

@MainActor @Test(arguments: [(-51.0, true), (-50.0, false)])
func theCardOpensMoreThan40PointsUp(end: Double, opens: Bool) {
  let (fold, _) = foldedCard()
  drag(fold, [y(-10), y(end), y(end)])
  fold.release()
  #expect(fold.cardOffset == (opens ? 140 : 0))
}

@MainActor @Test func aFlickUpOpensTheCard() {
  let (fold, _) = foldedCard()
  drag(fold, [y(-10), y(-16)], interval: 0.01)
  fold.release()
  #expect(fold.cardOffset == 140)
}

@MainActor @Test func aTouchThatBarelyMovesLeavesTheCard() {
  let (fold, animator) = foldedCard()
  drag(fold, [y(0), y(-5)])
  fold.release()
  #expect(fold.folded && fold.cardOffset == 0)
  #expect(animator.animations.isEmpty)
}

// MARK: - The keyboard

@Test(arguments: [
  // The keyboard covers 336 points of an 852 high screen, 83 of them the tab bar.
  (769.0, 516.0, 253.0),
  (769.0, 852.0, 0.0),
  (769.0, 800.0, 0.0),
  // What "Prefer Cross-Fade Transitions" can report.
  (769.0, 0.0, 0.0),
])
func thePanelRisesByWhatTheKeyboardCoversAboveTheTabBar(
  bottom: Double, keyboardTop: Double, lift: Double
) {
  #expect(keyboardLift(containerBottom: bottom, keyboardTop: keyboardTop) == CGFloat(lift))
}

/// A view at the bottom of a window that rises with the keyboard, and where it is.
@MainActor private final class Lifted {
  let window: UIWindow
  private(set) var bottom: CGFloat = 0
  private var rest: CGFloat = 0

  var lift: CGFloat { rest - bottom }

  init() async throws {
    window = try testWindow(CGSize(width: 393, height: 852))
    let view = VStack(spacing: 0) {
      Spacer(minLength: 0)
      Color.clear.frame(height: 100)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: {
          self.bottom = $0
        }
        .aboveKeyboard()
    }
    .ignoresSafeArea(.keyboard)
    window.rootViewController = UIHostingController(rootView: view)
    window.isHidden = false
    while bottom == 0 { try await Task.sleep(for: .milliseconds(10)) }
    try await Task.sleep(for: .milliseconds(100))
    rest = bottom
  }

  /// What the keyboard says, and time for the view to follow. Without a duration nothing
  /// is animated.
  func post(_ name: Notification.Name, top: CGFloat) async throws {
    let end = CGRect(x: 0, y: top, width: 393, height: 336)
    NotificationCenter.default.post(
      name: name, object: nil,
      userInfo: [
        UIResponder.keyboardFrameEndUserInfoKey: NSValue(cgRect: end),
        UIResponder.keyboardAnimationDurationUserInfoKey: 0.0,
        UIResponder.keyboardAnimationCurveUserInfoKey: 7,
      ])
    try await Task.sleep(for: .milliseconds(100))
  }
}

@MainActor @Suite(.serialized) struct KeyboardLiftTests {
  @Test func itRisesWhenTheKeyboardShowsAndGoesDownWhenItHides() async throws {
    let view = try await Lifted()
    defer { view.window.isHidden = true }
    try await view.post(UIResponder.keyboardWillShowNotification, top: 516)
    #expect(view.bottom == 516)
    // Whatever frame it names.
    try await view.post(UIResponder.keyboardWillHideNotification, top: 516)
    #expect(view.lift == 0)
  }

  // With "Prefer Cross-Fade Transitions" iOS can name 0 as the top of the keyboard.
  @Test func aTopOfZeroLiftsNothing() async throws {
    let view = try await Lifted()
    defer { view.window.isHidden = true }
    try await view.post(UIResponder.keyboardWillShowNotification, top: 0)
    #expect(view.lift == 0)
  }

  // A keyboard of an iPad that floats says it hides, and only that its frame changes.
  @Test func aFrameThatOnlyChangesLiftsNothing() async throws {
    let view = try await Lifted()
    defer { view.window.isHidden = true }
    try await view.post(UIResponder.keyboardWillChangeFrameNotification, top: 516)
    #expect(view.lift == 0)
  }
}

// UIKit's spring for curve 7 has more damping than it can swing with. Core Animation
// then moves as if critically damped, and SwiftUI's spring must do the same.
@Test func theKeyboardsOwnCurveIsItsSpring() {
  #expect(
    keyboardAnimation(duration: 0.25, curve: 7)
      == .interpolatingSpring(mass: 3, stiffness: 1000, damping: 500))
  let spring = Spring(mass: 3, stiffness: 1000, damping: 500)
  let rate = (1000.0 / 3).squareRoot()
  let critical = 1 - (1 + rate * 0.25) * exp(-rate * 0.25)
  #expect(abs(spring.value(target: 1.0, time: 0.25) - critical) < 0.01)
}

// MARK: - Distances

@Test(arguments: [
  (2.4, "2.4 km"), (12, "12.0 km"), (0.04, "0.0 km"), (0.25, "0.3 km"), (2.75, "2.8 km"),
  (1.45, "1.4 km"), (0.35, "0.3 km"),
])
func distancesAreWrittenAsToFixedDoes(km: Double, text: String) {
  #expect(distanceText(km) == text)
}

// MARK: - The address field

@MainActor @Test func anAddressThatIsNotFoundSaysSoUntilYouType() async {
  let entry = AddressEntry()
  entry.text = "  Qzxvq 999 "
  var asked: [Address] = []
  await entry.submit {
    asked.append($0)
    return .notFound
  }
  #expect(asked == [.typed("Qzxvq 999")])
  #expect(entry.error == .addressNotFound && !entry.searching)
  #expect(entry.text == "  Qzxvq 999 ")
  // Setting the same text again is not typing.
  entry.text = "  Qzxvq 999 "
  #expect(entry.error == .addressNotFound)
  entry.text = "Q"
  #expect(entry.error == nil)
}

@MainActor @Test func withoutAConnectionTheFieldSaysSoAndKeepsTheText() async {
  let entry = AddressEntry()
  entry.text = "Domplein"
  await entry.submit { _ in .noConnection }
  #expect(entry.error == .noConnection && !entry.searching)
  #expect(entry.text == "Domplein")
  await entry.submit { _ in .notFound }
  #expect(entry.error == .addressNotFound)
}

@MainActor @Test func aFoundAddressEmptiesTheField() async {
  let entry = AddressEntry()
  entry.text = "Domplein"
  await entry.submit { _ in .found }
  #expect(entry.text.isEmpty && entry.error == nil && !entry.searching)
}

@MainActor @Test func nothingTypedIsNotSearched() async {
  let entry = AddressEntry()
  entry.text = " \n"
  var asked = 0
  await entry.submit { _ in
    asked += 1
    return .notFound
  }
  #expect(asked == 0 && entry.error == nil)
}

@MainActor @Test(.timeLimit(.minutes(1))) func oneAddressSearchAtATime() async throws {
  let held = Held<Address, AddressSearch>()
  let entry = AddressEntry()
  entry.text = "Domplein"
  let first = Task { await entry.submit { (try? await held.hold($0)) ?? .notFound } }
  try await held.reach(1)
  #expect(entry.searching)
  var again = false
  await entry.submit { _ in
    again = true
    return .found
  }
  #expect(!again)
  await held.release(0, .success(.found))
  await first.value
  #expect(!entry.searching)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aCancelledAddressSearchShowsNoError() async throws {
  let held = Held<Address, AddressSearch>()
  let entry = AddressEntry()
  entry.text = "Domplein"
  let search = Task { await entry.submit { (try? await held.hold($0)) ?? .notFound } }
  try await held.reach(1)
  search.cancel()
  await search.value
  #expect(entry.error == nil && !entry.searching)
}

// MARK: - Start route

@MainActor @Test func aFailedRouteSaysSoUntilTheNextTry() async {
  let route = StartRoute()
  await route.start { false }
  #expect(route.failed && !route.busy)
  await route.start {
    #expect(route.busy && !route.failed)
    return true
  }
  #expect(!route.failed && !route.busy)
}

@MainActor @Test(.timeLimit(.minutes(1))) func startingTwiceAsksOnceAndCancellingShowsNoError()
  async throws
{
  let held = Held<Int, Bool>()
  let route = StartRoute()
  let first = Task { await route.start { (try? await held.hold(1)) ?? false } }
  try await held.reach(1)
  var again = false
  await route.start {
    again = true
    return true
  }
  #expect(!again)
  first.cancel()
  await first.value
  #expect(!route.failed && !route.busy)
}

// MARK: - Truck stops

private let home = Coordinate(latitude: 52.0894, longitude: 5.11)

private func stops(_ http: some HTTP) -> TruckStops {
  TruckStops(http: http, server: OwnServer(url: URL(string: "http://server.invalid")!), pause: { _ in })
}

private func answer(_ names: [String]) -> Data {
  let places = names.map { #"{"id":"\#($0)","name":"\#($0)","lat":52.1,"lon":5.11}"# }
  return json(#"{"places":[\#(places.joined(separator: ","))],"elements":[]}"#)
}

@MainActor @Test func theListShowsWhatTheSearchFinds() async {
  let search = TruckStopSearch()
  #expect(search.state == .searching)
  await search.run(near: home, in: stops(FakeHTTP { _ in answer(["De Haan"]) }))
  guard case .found(let places) = search.state else {
    Issue.record("nothing found: \(search.state)")
    return
  }
  #expect(places.map(\.name) == ["De Haan"])
  await search.run(near: home, in: stops(FakeHTTP { _ in answer([]) }))
  #expect(search.state == .found([]))
}

@MainActor @Test(.timeLimit(.minutes(1))) func aFailedSearchSaysSoAndTriesAgain() async {
  let search = TruckStopSearch()
  await search.run(near: home, in: stops(FakeHTTP { _ in throw Down() }))
  #expect(search.state == .failed)
  let held = HeldHTTP()
  let again = Task { await search.run(near: home, in: stops(held)) }
  try? await held.held.reach(1)
  #expect(search.state == .searching)
  again.cancel()
  await again.value
}

@MainActor @Test(.timeLimit(.minutes(1))) func leavingTheListCancelsTheSearchWithoutAnError()
  async throws
{
  let held = HeldHTTP()
  let search = TruckStopSearch()
  let running = Task { await search.run(near: home, in: stops(held)) }
  try await held.held.reach(1)
  running.cancel()
  try await held.held.reachCancelled(0)
  await running.value
  #expect(search.state == .searching)
}

@MainActor @Test func withoutALocationThereIsNothingToSearch() async {
  let http = FakeHTTP { _ in answer(["De Haan"]) }
  let search = TruckStopSearch()
  await search.run(near: nil, in: stops(http))
  #expect(search.state == .searching)
  #expect(await http.requests.isEmpty)
}

// MARK: - The height of the panel

@MainActor private func height(rows: Int, cap: CGFloat) -> CGFloat {
  let column = CappedColumn(maxHeight: cap) {
    Color.clear.frame(height: 100)
    ScrollView {
      VStack(spacing: 0) {
        ForEach(0..<rows, id: \.self) { _ in Color.clear.frame(height: 50) }
      }
    }
    .scrolls()
  }
  return UIHostingController(rootView: column).sizeThatFits(in: CGSize(width: 300, height: 800))
    .height
}

@MainActor @Test func thePanelIsAsTallAsItsContentUpToItsLimit() {
  #expect(height(rows: 2, cap: 400) == 200)
  #expect(height(rows: 20, cap: 400) == 400)
}

// A finger that only slides sideways never takes the card: it is still a tap on it.
@MainActor @Test(arguments: [(true, 140.0), (false, 0.0)])
func aSidewaysSlideOnTheCardIsATap(inside: Bool, offset: Double) {
  let (fold, animator) = foldedCard()
  drag(fold, [CGSize(width: 14, height: 2), CGSize(width: -40, height: 8)])
  fold.release(onCard: inside)
  #expect(fold.cardOffset == CGFloat(offset))
  #expect(animator.animations.count == (inside ? 1 : 0))
}

// Let go on the card after a swipe that was too short: it springs back and stays folded.
@MainActor @Test func aShortSwipeThatEndsOnTheCardDoesNotOpenIt() {
  let (fold, animator) = foldedCard()
  drag(fold, [y(-10), y(-30), y(-30)])
  fold.release(onCard: true)
  #expect(fold.cardOffset == 0)
  #expect(animator.animations == [PanelFold.spring])
}

// MARK: - The rows

@MainActor private func rowHeight(_ name: String, width: CGFloat) -> CGFloat {
  let row = PillRow(text: name) {
    Color.clear.frame(width: 36, height: 36)
  } trailing: {
    LinkText(key: .change)
  }
  return UIHostingController(rootView: row.dynamicTypeSize(.accessibility5))
    .sizeThatFits(in: CGSize(width: width, height: 2000)).height
}

// "Change" stays on one line, as in the original: the name beside it gives way.
@MainActor @Test(arguments: ["en", "nl", "de", "fr"])
func whatTrailsARowKeepsItsWidth(language: String) throws {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  let bundle = try #require(Bundle(path: path))
  Texts.$bundle.withValue(bundle) {
    // The width inside the panel on a phone of 393 points.
    #expect(
      rowHeight("TotalEnergies Truck A2 Lage Weide", width: 351) == rowHeight("A", width: 1000))
  }
}

// Measured and drawn with the same room: "Choose your end point" takes four lines in the
// original at the largest text, and must not be drawn in three, past the panel's edge.
@MainActor @Test func aLongTitleIsDrawnWithTheRoomItWasMeasuredWith() throws {
  let renderer = ImageRenderer(
    content: PanelTitle(text: "Choose your end point")
      .dynamicTypeSize(.accessibility5)
      .frame(width: 351, alignment: .leading)
      .background(Color.black))
  renderer.scale = 1
  let image = try #require(renderer.cgImage)
  var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
  let context = CGContext(
    data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
    bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
  context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  // The white of the letters reaches the last of the lines there is room for.
  let lowest = (0..<image.height).last { y in
    (0..<image.width).contains { x in data[(y * image.width + x) * 4] > 200 }
  }
  #expect(image.height - (lowest ?? 0) < 50, "\(lowest ?? 0) of \(image.height)")
}
