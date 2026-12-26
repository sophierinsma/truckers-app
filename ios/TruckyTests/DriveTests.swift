import SwiftUI
import Testing
@testable import Trucky

// The drive bar of src/components/DriveBar.tsx, and the simulated drive. The original moves the
// truck in steps of 0.2 s, which jerks; here it moves at every refresh of the screen.

@Test(arguments: [
  (75, "1 h 15 min"),
  (20, "20 min"),
  (60, "1 h 0 min"),
  (59.5, "1 h 0 min"),
  (0.4, "0 min"),
  (-3, "0 min"),
  (.nan, "0 min"),
  (-.infinity, "0 min"),
  (.infinity, "– min"),
  (1e300, "– min"),
] as [(Double, String)]) func minutesAsTheOriginal(minutes: Double, text: String) {
  #expect(formatMinutes(minutes) == text)
}

// MARK: - The simulated drive

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { Coordinate(latitude: 52.0894, longitude: 5.11) }
}

/// A model that drives 12.3 km due north.
@MainActor private func driving() async -> MapModel {
  let http = FakeHTTP { _ in
    json(
      #"{"routes":[{"distance":1,"duration":60,"geometry":{"coordinates":[[5.11,52.0894],[5.11,52.2]]}}]}"#
    )
  }
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: nil), locationFinder: Finder())
  await map.findLocation()
  _ = await map.startRoute()
  return map
}

/// Refreshes of the screen at these times, and then no more. Only when it `ends` does the
/// stream end a drive that does not end by itself.
private func refreshes(_ times: [Double], ends: Bool = true) -> AsyncStream<Double> {
  let (stream, refresh) = AsyncStream<Double>.makeStream()
  for time in times { refresh.yield(time) }
  if ends { refresh.finish() }
  return stream
}

@MainActor @Test(.timeLimit(.minutes(1))) func theTruckDrivesAsLongAsTheRefreshesAreApart() async {
  let map = await driving()
  await map.runDrive(refreshes([100, 100.02, 100.03, 100.07]))
  #expect(abs(map.drivenKm - Simulation.km(in: 0.07)) < 1e-9)
  #expect(map.camera == map.truckPosition.map { .follow($0, heading: 0) })
}

// A locked phone or a hitch: the truck goes on from where it was.
@MainActor @Test(.timeLimit(.minutes(1))) func timeWithoutRefreshesIsNotCaughtUp() async {
  let map = await driving()
  await map.runDrive(refreshes([100, 100.02, 160]))
  #expect(abs(map.drivenKm - Simulation.km(in: 0.02 + Simulation.longestStep)) < 1e-9)
}

@MainActor @Test(.timeLimit(.minutes(1))) func theDriveEndsByItselfAtTheEnd() async throws {
  let map = await driving()
  let total = try #require(map.route).totalKm
  let steps = Int((total / Simulation.km(in: 0.1)).rounded(.up))
  await map.runDrive(refreshes((0...steps + 5).map { Double($0) * 0.1 }, ends: false))
  #expect(map.hasArrived)
  #expect(map.drivenKm < total + Simulation.km(in: 0.1) + 1e-9)
}

@MainActor @Test(.timeLimit(.minutes(1)))
func aStoppedDriveMovesNothingMoreAndANewOneStartsAtZero() async {
  let map = await driving()
  let (times, refresh) = AsyncStream<Double>.makeStream()
  let drive = Task { await map.runDrive(times) }
  refresh.yield(0)
  refresh.yield(0.1)
  while map.drivenKm == 0 { await Task.yield() }
  map.stopRoute()
  refresh.yield(0.2)
  await drive.value
  _ = await map.startRoute()
  #expect(map.isDriving && map.drivenKm == 0)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aCancelledDriveMovesNothingMore() async {
  let map = await driving()
  let (times, refresh) = AsyncStream<Double>.makeStream()
  let drive = Task { await map.runDrive(times) }
  refresh.yield(0)
  refresh.yield(0.1)
  while map.drivenKm == 0 { await Task.yield() }
  refresh.yield(0.2)
  drive.cancel()
  await drive.value
  #expect(abs(map.drivenKm - Simulation.km(in: 0.1)) < 1e-9)
}

@MainActor @Test(.timeLimit(.minutes(1))) func aSecondCallTakesOverFromTheFirst() async {
  let map = await driving()
  let (times, refresh) = AsyncStream<Double>.makeStream()
  let first = Task { await map.runDrive(times) }
  refresh.yield(0)
  refresh.yield(0.1)
  while map.drivenKm == 0 { await Task.yield() }

  await map.runDrive(refreshes([0.1, 0.2, 0.3]))
  refresh.yield(0.2)
  refresh.yield(0.3)
  // Ends by itself: one step of the first and two of the second.
  await first.value
  #expect(abs(map.drivenKm - 3 * Simulation.km(in: 0.1)) < 1e-9)
}

@MainActor @Test(.timeLimit(.minutes(1))) func theScreenTellsEachRefresh() async {
  var seen: [Double] = []
  for await time in ScreenClock.times() {
    seen.append(time)
    if seen.count == 10 { break }
  }
  #expect(zip(seen, seen.dropFirst()).allSatisfy { $0 < $1 })
}

// In the screen: that it drives at all. How long it takes does not matter.
@MainActor @Test(.timeLimit(.minutes(1))) func theMapScreenDrivesTheTruck() async throws {
  let map = await driving()
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let http = FakeHTTP { _ in json("{}") }
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  window.rootViewController = UIHostingController(
    rootView: MapScreen(
      model: map, truckStops: TruckStops(http: http, server: nil),
      garage: GarageStore(defaults: defaults)))
  window.isHidden = false
  defer { window.isHidden = true }
  while map.drivenKm == 0 || map.driveBarHeight == 0 { try await Task.sleep(for: .milliseconds(50)) }
  let view = try #require(mapView(in: window))
  // Apple's logo has to stay above the bar.
  #expect(map.driveBarHeight >= 86 && view.covered == map.driveBarHeight)
  map.stopRoute()
  // And above the folded card.
  while map.panelHeight == 0 || view.covered != map.panelHeight {
    try await Task.sleep(for: .milliseconds(50))
  }
}

@MainActor private func mapView(in window: UIView) -> MapWithEdge? {
  var queue = [window]
  while let view = queue.popLast() {
    if let map = view as? MapWithEdge { return map }
    queue += view.subviews
  }
  return nil
}

// MARK: - The bar

/// The pixels of a picture of the bar, at three pixels to a point.
private struct Picture {
  let width: Int
  let height: Int
  private var data: [UInt8]

  @MainActor init(
    remainingKm: Double = 5.8, remainingMin: Double = 14, arrived: Bool = false,
    width: CGFloat = 393, bottomInset: CGFloat = 34, textSize: DynamicTypeSize = .large
  ) throws {
    let renderer = ImageRenderer(
      content: DriveBar(
        remainingKm: remainingKm, remainingMin: remainingMin, arrived: arrived, onStop: {}
      )
      .environment(\.bottomSafeArea, bottomInset)
      .dynamicTypeSize(textSize)
      .frame(width: width))
    renderer.scale = 3
    let image = try #require(renderer.cgImage)
    self.width = image.width
    height = image.height
    data = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let context = CGContext(
      data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
      bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  }

  func isRed(_ x: Int, _ y: Int) -> Bool {
    let i = (y * width + x) * 4
    return data[i] > 200 && data[i + 1] < 140
  }

  /// Left, top, right and bottom of the pixels of a kind, between two columns.
  func ink(_ columns: Range<Int>, _ test: (Int, Int, Int) -> Bool) -> [Int] {
    var box = [Int.max, Int.max, 0, 0]
    // Not the edge of the bar.
    // Through a pointer and without ranges, which are slow in a debug build.
    data.withUnsafeBufferPointer { bytes in
      var y = 6
      while y < height - 6 {
        var x = columns.lowerBound
        while x < min(columns.upperBound, width) {
          let i = (y * width + x) * 4
          if test(Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2])) {
            box = [min(box[0], x), min(box[1], y), max(box[2], x + 1), max(box[3], y + 1)]
          }
          x += 1
        }
        y += 1
      }
    }
    return box
  }
}

/// The same height to the pixel; a pixel beside it may be.
private func near(_ found: [Int], _ expected: [Int]) -> Bool {
  found[1] == expected[1] && found[3] == expected[3] && abs(found[0] - expected[0]) <= 1
    && abs(found[2] - expected[2]) <= 1
}

// The numbers are measured in the captures of the original, from the top of the bar.

@MainActor @Test func theBarStandsAsInTheOriginal() throws {
  let bar = try Picture()
  #expect(bar.height == 312)
  let minutes = bar.ink(60..<375) { r, g, _ in g > 190 && r < 120 }
  #expect(near(minutes, [79, 99, 357, 167]), "\(minutes)")
  // Its baseline lies 6 points above that of the minutes.
  let distance = bar.ink(385..<600) { r, _, b in r > 110 && b > 130 }
  #expect(near(distance, [403, 110, 559, 150]), "\(distance)")
  let stop = bar.ink(700..<1140) { r, g, b in r > 200 && g < 140 && b < 170 }
  #expect(near(stop, [865, 63, 1104, 207]), "\(stop)")
  // Its edge of 1.5 points is drawn 5 pixels thick.
  let edge = bar.ink(985..<986) { r, g, b in r > 200 && g < 140 && b < 170 }
  let inside = (edge[1]..<edge[1] + 8).filter { bar.isRed(985, $0) }
  #expect(inside.count == 5, "\(inside)")
}

@MainActor @Test func theArrivalStandsAsInTheOriginal() throws {
  let bar = try Picture(arrived: true)
  #expect(bar.height == 312)
  let flag = bar.ink(60..<180) { r, _, b in r > 200 && b < 120 }
  #expect(near(flag, [93, 105, 145, 164]), "\(flag)")
  let text = bar.ink(180..<820) { r, g, b in r > 190 && g > 190 && b > 190 }
  #expect(near(text, [204, 112, 755, 164]), "\(text)")
  let done = bar.ink(840..<1140) { r, _, b in r > 200 && b < 120 }
  #expect(near(done, [863, 63, 1104, 207]), "\(done)")
}

/// The empty pixels between the text and the button.
@MainActor private func gap(
  arrived: Bool, width: CGFloat, textSize: DynamicTypeSize = .large
) throws -> Int {
  let bar = try Picture(
    remainingKm: 1083.4, remainingMin: 752, arrived: arrived, width: width, textSize: textSize)
  // From where the flag has ended.
  let button = bar.ink(300..<Int(width * 3) - 30) { r, g, b in
    arrived ? r > 200 && b < 120 : r > 200 && g < 140 && b < 170
  }
  let text = bar.ink(180..<button[0]) { r, g, b in
    arrived ? r > 190 && g > 190 && b > 190 : r > 110 && b > 130
  }
  try #require(text[2] > 0 && button[2] > button[0] + 100)
  return button[0] - text[2]
}

// In the original "Du bist angekommen!" and the numbers of a long route run on under the button.
// The narrow bars stand for a longer text.
@MainActor @Test(arguments: [330, 350, 393] as [CGFloat])
func theTextStaysClearOfTheButton(width: CGFloat) throws {
  #expect(try gap(arrived: true, width: width) >= 36)
  #expect(try gap(arrived: false, width: width) >= 36)
  // On one line.
  #expect(try Picture(arrived: true, width: width).height == 312)
}

// Languages and text sizes of the phone. The very largest, for people with poor sight, make the
// button as wide as the bar.
@MainActor @Test(arguments: ["en", "nl", "de", "fr"], [DynamicTypeSize.large, .xxLarge, .xxxLarge])
func theTextStaysClearInEachLanguage(language: String, textSize: DynamicTypeSize) throws {
  let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
  try Texts.$bundle.withValue(try #require(Bundle(path: path))) {
    for arrived in [true, false] {
      let gap = try gap(arrived: arrived, width: 375, textSize: textSize)
      #expect(gap >= 36, "\(arrived)")
    }
  }
}

// A digit is not as wide as another, and the text must not change its size all the time.
@MainActor @Test func theNumbersKeepTheirSizeWhileTheyCountDown() throws {
  for width in stride(from: 340.0, through: 400, by: 6) {
    let heights = try [(1111.1, 671), (1088.8, 688), (1040.4, 640)].map { km, minutes in
      let ink = try Picture(remainingKm: km, remainingMin: Double(minutes), width: width)
        .ink(60..<300) { r, g, _ in g > 190 && r < 120 }
      return ink[3] - ink[1]
    }
    // A round digit is a pixel higher than a straight one, on both sides.
    #expect(heights.max()! - heights.min()! <= 2, "\(width): \(heights)")
  }
}

@MainActor @Test(arguments: [(34, 104), (20, 90), (16, 86), (0, 86)] as [(CGFloat, Int)])
func atLeastSixteenPointsStayFreeBelow(inset: CGFloat, height: Int) throws {
  #expect(try Picture(bottomInset: inset).height == height * 3)
}

// As in the original the text gets all the room beside the button, also with the flag in
// front of it: it runs on under the button before it wraps.
@MainActor @Test func theArrivalDoesNotWrapForTheFlag() throws {
  #expect(try Picture(arrived: true, width: 340).height == 312)
}

@MainActor @Test func anOutlineButtonIsItsEdgeWider() {
  func width(_ gradient: [Color]?) -> CGFloat {
    let button = GradientButton(label: "Stop", gradient: gradient) {}
      .fixedSize(horizontal: true, vertical: false)
    return UIHostingController(rootView: button).sizeThatFits(in: CGSize(width: 400, height: 100))
      .width
  }
  #expect(abs(width(nil) - width(Theme.gradients.amber) - 3) < 0.01)
}

// At the largest text sizes a label is higher than its button: the original then starts it
// at the top of the button and cuts off what hangs out below.
@MainActor @Test func aLabelHigherThanItsButtonStartsAtTheTopAndIsCut() throws {
  let renderer = ImageRenderer(
    content: GradientButton(label: "Done", gradient: [.white, .white]) {}
      .environment(\.dynamicTypeSize, .accessibility5)
      .frame(width: 300)
      .padding(.vertical, 30)
      .background(Color.red))
  renderer.scale = 3
  let image = try #require(renderer.cgImage)
  var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
  let context = CGContext(
    data: &data, width: image.width, height: image.height, bitsPerComponent: 8,
    bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
  context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  // The label is dark, on a white button, on red.
  let rows = (0..<image.height).filter { y in
    (120..<image.width - 120).contains { x in
      let i = (y * image.width + x) * 4
      return data[i] < 60 && data[i + 1] < 60
    }
  }
  let button = 30 * 3
  #expect(abs((rows.first ?? 0) - (button + 43)) <= 1, "\(rows.first ?? 0)")
  #expect(rows.last == button + 48 * 3 - 1, "\(rows.last ?? 0)")
}
