import GameController
import MapKit
import SwiftUI
import Synchronization
import Testing
import UIKit
@testable import Trucky

// What src/screens/MapScreen.tsx shows on the map, and how react-native-maps puts it on
// MKMapView.

private let home = Coordinate(latitude: 52.0894, longitude: 5.11)

private func place(_ id: String, latitude: Double, kind: Place.Kind = .stop) -> Place {
  Place(
    id: id, name: "name \(id)", coordinate: Coordinate(latitude: latitude, longitude: 5.3),
    kind: kind)
}

private struct Finder: LocationFinder {
  func find() async throws -> Coordinate { home }
}

@MainActor private func model() -> MapModel {
  let http = FakeHTTP { _ in
    json(
      #"{"routes":[{"distance":1,"duration":60,"geometry":{"coordinates":[[5.11,52.0894],[5.11,52.2]]}}]}"#
    )
  }
  return MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: nil), locationFinder: Finder())
}

/// Remembers the moves instead of only making them.
private final class RecordingMapView: TruckMapView {
  var regions: [(MKCoordinateRegion, Bool)] = []
  var rects: [(MKMapRect, UIEdgeInsets, Bool)] = []
  var cameras: [MKMapCamera] = []
  /// Stands for the view MapKit would make of the truck.
  var truckView: MarkerView?

  override func view(for annotation: any MKAnnotation) -> MKAnnotationView? {
    annotation is TruckAnnotation ? truckView : super.view(for: annotation)
  }

  override func setRegion(_ region: MKCoordinateRegion, animated: Bool) {
    regions.append((region, animated))
    super.setRegion(region, animated: animated)
  }

  override func setCamera(_ camera: MKMapCamera, animated: Bool) {
    if !animated { cameras.append(camera) }
    super.setCamera(camera, animated: animated)
  }

  override func setVisibleMapRect(_ rect: MKMapRect, edgePadding: UIEdgeInsets, animated: Bool) {
    rects.append((rect, edgePadding, animated))
    super.setVisibleMapRect(rect, edgePadding: edgePadding, animated: animated)
  }
}

@MainActor private func mapView() -> RecordingMapView {
  let view = RecordingMapView(frame: CGRect(x: 0, y: 0, width: 393, height: 756))
  view.layoutIfNeeded()
  view.regions = []
  view.rects = []
  view.cameras = []
  return view
}

@MainActor private func show(_ content: MapLayers, on view: TruckMapView) {
  view.show(content, truck: nil, cabColor: .blue, textSize: .large, displayScale: 3)
}

private func content(
  stops: [Place] = [], destination: Place? = nil, route: [Coordinate]? = nil,
  truck: Coordinate? = home, heading: Double? = nil
) -> MapLayers {
  let points = (truck.map { [$0] } ?? []) + (stops + [destination].compactMap { $0 }).map(\.coordinate)
  return MapLayers(
    stops: stops, destination: destination, route: route, routePoints: points, truck: truck,
    truckHeading: heading)
}

@MainActor private func pins(_ view: MKMapView) -> [PinAnnotation] {
  view.annotations.compactMap { $0 as? PinAnnotation }.sorted { $0.pin.id < $1.pin.id }
}

// MARK: - What is on the map

@Test func stopsGetTheirNumberBreaksAPauseAndTheEndACup() {
  let stops = [
    place("a", latitude: 52.2), place("b", latitude: 52.3, kind: .rest),
    place("c", latitude: 52.4),
  ]
  let shown = content(stops: stops, destination: place("d", latitude: 52.5))
  #expect(shown.pins.map(\.look) == [.stop(1), .rest, .stop(2), .destination])
  #expect(shown.pins.map(\.name) == ["name a", "name b", "name c", "name d"])
  // The same place as a stop and as the end is two pins.
  let twice = content(stops: [stops[0]], destination: stops[0])
  #expect(Set(twice.pins.map(\.id)).count == 2)
}

@Test func aDashedLineBeforeTheStartAndTheRouteWhileDriving() {
  #expect(content().line == nil)
  #expect(content(truck: nil).line == nil)
  let a = place("a", latitude: 52.2)
  #expect(content(stops: [a]).line == .planned([home, a.coordinate]))
  let path = [home, a.coordinate, home]
  #expect(content(stops: [a], route: path).line == .driving(path))
}

@MainActor @Test func theLinesLookAsInTheOriginal() throws {
  let view = mapView()
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  let dashed = try #require(view.overlays.first as? RouteLine)
  #expect(view.overlays.count == 1)
  let renderer = try #require(
    view.mapView(view, rendererFor: dashed) as? MKPolylineRenderer)
  #expect(renderer.lineWidth == 4)
  #expect(renderer.lineDashPattern == [10, 8])
  #expect(renderer.lineCap == .round && renderer.lineJoin == .round)

  show(content(route: [home, place("a", latitude: 52.2).coordinate]), on: view)
  // The wide soft line lies under the sharp one.
  let lines = view.overlays.compactMap { $0 as? RouteLine }
  #expect(lines.map(\.style) == [.glow, .sharp])
  let renderers = lines.compactMap { view.mapView(view, rendererFor: $0) as? MKPolylineRenderer }
  #expect(renderers.map(\.lineWidth) == [14, 5])
  #expect(renderers.allSatisfy { $0.lineDashPattern == nil })
  #expect(renderers.map { $0.strokeColor?.cgColor.alpha } == [0.3, 1])
}

@MainActor @Test func onlyTheTruckMovesWhenOnlyTheTruckMoved() throws {
  let view = mapView()
  let route = [home, place("a", latitude: 52.2).coordinate]
  let stops = [place("a", latitude: 52.2)]
  show(content(stops: stops, route: route), on: view)
  let annotations = view.annotations.map { ObjectIdentifier($0) }
  let overlays = view.overlays.map { ObjectIdentifier($0) }

  let further = Coordinate(latitude: 52.1, longitude: 5.11)
  show(content(stops: stops, route: route, truck: further), on: view)
  #expect(Set(view.annotations.map { ObjectIdentifier($0) }) == Set(annotations))
  #expect(view.overlays.map { ObjectIdentifier($0) } == overlays)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  #expect(truck.coordinate.latitude == 52.1)
}

@MainActor @Test func pinsFollowTheStops() {
  let view = mapView()
  let a = place("a", latitude: 52.2)
  let b = place("b", latitude: 52.3)
  show(content(stops: [a, b]), on: view)
  let second = pins(view)[1]
  show(content(stops: [b]), on: view)
  // The same pin, with another number.
  #expect(pins(view).count == 1)
  #expect(pins(view).first === second)
  #expect(second.pin.look == .stop(1))
}

// MARK: - Pins and truck

/// The point of the picture that lies on the place: MapKit puts the middle of a view there,
/// moved by its `centerOffset`.
@MainActor private func spotOnThePlace(_ marker: MarkerView) -> CGPoint {
  CGPoint(
    x: marker.bounds.midX - marker.centerOffset.x - marker.picture.frame.minX,
    y: marker.bounds.midY - marker.centerOffset.y - marker.picture.frame.minY)
}

/// What is really drawn of a picture, in points: all that is at least half opaque.
private func drawn(_ picture: UIImage?) throws -> CGRect {
  let image = try #require(picture?.cgImage)
  let (width, height) = (image.width, image.height)
  var alpha = [UInt8](repeating: 0, count: width * height)
  let context = try #require(
    CGContext(
      data: &alpha, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
  context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
  let inked = alpha.indices.filter { alpha[$0] > 127 }
  let columns = inked.map { $0 % width }, rows = inked.map { $0 / width }
  let left = try #require(columns.min()), right = try #require(columns.max())
  let top = try #require(rows.min()), bottom = try #require(rows.max())
  return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
    .applying(CGAffineTransform(scaleX: 1 / 3, y: 1 / 3))
}

// The original has the circle of a pin on the place, and its point below it.
@MainActor @Test func thePointOfAPinIsOnItsPlace() throws {
  let view = mapView()
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  let pin = try #require(pins(view).first)
  let marker = try #require(view.mapView(view, viewFor: pin) as? MarkerView)
  let ink = try drawn(marker.picture.image)
  let spot = spotOnThePlace(marker)
  #expect(abs(spot.x - ink.midX) < 0.5)
  #expect(abs(spot.y - ink.maxY) < 1)
  // The whole pin can be touched, and the names on the map make room for all of it.
  #expect(marker.bounds.size == CGSize(width: 34, height: 43))
  #expect(marker.picture.frame == marker.bounds)
  #expect(marker.picture.image?.size == CGSize(width: 34, height: 43))
  #expect(marker.picture.image?.scale == 3)
  #expect(marker.canShowCallout)
  #expect(marker.accessibilityLabel == "name a")
  #expect(pin.title == "name a")
  #expect(marker.displayPriority == .required)
}

// The original has a flat ring under the truck, which it puts beside the line of the route.
@MainActor @Test func theTruckIsInTheMiddleOfARoundRingOnItsPlace() throws {
  let view = mapView()
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  let marker = try #require(view.mapView(view, viewFor: truck) as? MarkerView)
  // The truck is inside the ring, so what is drawn is as large as the ring.
  let ink = try drawn(marker.picture.image)
  let spot = spotOnThePlace(marker)
  #expect(abs(ink.width - 84) < 1.5 && abs(ink.width - ink.height) < 0.5, "\(ink)")
  #expect(abs(spot.x - ink.midX) < 0.5 && abs(spot.y - ink.midY) < 0.5, "\(spot)")
  #expect(marker.bounds.size == CGSize(width: 84, height: 84))
  #expect(!marker.canShowCallout)
}

@MainActor @Test func theTruckLiesUnderThePins() throws {
  let view = mapView()
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  let marker = try #require(view.mapView(view, viewFor: truck) as? MarkerView)
  let pin = try #require(view.mapView(view, viewFor: pins(view)[0]) as? MarkerView)
  #expect(marker.zPriority.rawValue < pin.zPriority.rawValue)
}

@MainActor @Test func theMapMakesRoomForPinsAndTruck() throws {
  let view = mapView()
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  for annotation in [truck, try #require(pins(view).first)] as [any MKAnnotation] {
    let marker = try #require(view.mapView(view, viewFor: annotation) as? MarkerView)
    #expect(marker.value(forKey: "isProvidingCustomFeature") as? Bool == true)
  }
}

@MainActor @Test func theCabGetsItsColor() throws {
  let red = try #require(
    markerPicture(TruckMarker(picture: nil, cabColor: .red), textSize: .large, displayScale: 3))
  let green = try #require(
    markerPicture(TruckMarker(picture: nil, cabColor: .green), textSize: .large, displayScale: 3))
  #expect(red.pngData() != green.pngData())
}

/// The picture of the truck that is on the map now.
@MainActor private func shownTruck(in window: UIWindow) -> Data? {
  var queue: [UIView] = [window]
  while let view = queue.popLast() {
    if let map = view as? TruckMapView,
      let truck = map.annotations.first(where: { $0 is TruckAnnotation }),
      let marker = map.view(for: truck) as? MarkerView
    {
      return marker.picture.image?.pngData()
    }
    queue += view.subviews
  }
  return nil
}

// The marker takes the cab color that was saved in the garage.
@MainActor @Test(.timeLimit(.minutes(1))) func theTruckIsDrawnAgainWhenAnotherColorIsSaved()
  async throws
{
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let garage = GarageStore(defaults: defaults)
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let truckStops = TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil)
  window.rootViewController = UIHostingController(
    rootView: MapScreen(model: model(), truckStops: truckStops, garage: garage))
  window.makeKeyAndVisible()
  defer { window.isHidden = true }

  func shown() -> Data? { shownTruck(in: window) }
  while shown() == nil { try await Task.sleep(for: .milliseconds(20)) }
  let blue = try #require(shown())

  var red = GarageChoices.standard
  red.paint = "racing-red"
  garage.save(red)
  while shown() == blue { try await Task.sleep(for: .milliseconds(20)) }
  let expected = markerPicture(
    TruckMarker(picture: nil, cabColor: Color(hex: 0xd6334a)),
    textSize: DynamicTypeSize(window.traitCollection.preferredContentSizeCategory) ?? .large,
    displayScale: window.traitCollection.displayScale)
  #expect(shown() == expected?.pngData())
}

@MainActor @Test(.timeLimit(.minutes(1))) func theDrawnPictureOfTheScreenIsOnTheMarker()
  async throws
{
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let drawn = UIGraphicsImageRenderer(size: CGSize(width: 72, height: 72)).image { context in
    UIColor.orange.setFill()
    context.fill(CGRect(x: 0, y: 0, width: 36, height: 36))
  }
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let truckStops = TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil)
  window.rootViewController = UIHostingController(
    rootView: MapScreen(
      model: model(), truckStops: truckStops, garage: GarageStore(defaults: defaults),
      truckPictures: TruckPictures(parked: drawn, driving: drawn)))
  window.makeKeyAndVisible()
  defer { window.isHidden = true }
  let expected = markerPicture(
    TruckMarker(picture: drawn, cabColor: .clear),
    textSize: DynamicTypeSize(window.traitCollection.preferredContentSizeCategory) ?? .large,
    displayScale: window.traitCollection.displayScale)?.pngData()
  while shownTruck(in: window) != expected { try await Task.sleep(for: .milliseconds(20)) }
}

// The picture of the truck was drawn before the new scale was stored.
@MainActor @Test func theTruckIsDrawnAgainForAnotherScale() throws {
  let view = mapView()
  show(content(), on: view)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  view.truckView = view.mapView(view, viewFor: truck) as? MarkerView
  #expect(view.truckView?.picture.image?.scale == 3)
  view.show(content(), truck: nil, cabColor: .blue, textSize: .large, displayScale: 2)
  #expect(view.truckView?.picture.image?.scale == 2)
}

// MARK: - Camera

@MainActor @Test func aMapStartsOverTheNetherlandsAndIsDark() throws {
  let view = RecordingMapView(frame: CGRect(x: 0, y: 0, width: 393, height: 756))
  // MapKit makes moves of its own while it is created.
  view.regions = []
  view.setNeedsLayout()
  view.layoutIfNeeded()
  #expect(view.overrideUserInterfaceStyle == .dark)
  let start = try #require(view.regions.first)
  #expect(start.0.center.latitude == 52.1)
  #expect(start.0.center.longitude == 5.3)
  #expect(start.0.span.latitudeDelta == 3 && start.0.span.longitudeDelta == 3)
  #expect(!start.1)
}

@MainActor @Test func eachNewMoveIsMadeOnce() throws {
  let view = mapView()
  view.move(.zoom(home, span: 0.02), number: 1)
  view.move(.zoom(home, span: 0.02), number: 1)
  #expect(view.regions.count == 1)
  #expect(view.regions[0].0.span.longitudeDelta == 0.02)
  #expect(view.regions[0].1)
  // The same move again is a new one.
  view.move(.zoom(home, span: 0.02), number: 2)
  #expect(view.regions.count == 2)

  let far = Coordinate(latitude: 52.3, longitude: 5.3)
  view.move(.fit([home, far]), number: 3)
  let fit = try #require(view.rects.last)
  #expect(fit.1 == UIEdgeInsets(top: 100, left: 50, bottom: 40, right: 50))
  #expect(fit.0.contains(MKMapPoint(far.location)) || fit.0.maxX == MKMapPoint(far.location).x)
  #expect(abs(fit.0.minX - MKMapPoint(home.location).x) < 1)
  #expect(fit.2)
}

// MapKit's own animations would break each other off, sixty times a second.
@MainActor @Test func theMapGlidesToTheTruckAndThenGoesAlong() throws {
  let view = mapView()
  view.move(.follow(home, heading: 0), number: 1)
  #expect(view.regions.isEmpty)
  #expect(view.glide(at: 100))
  #expect(view.glide(at: 100.5))
  // The truck drives on meanwhile, and the glide ends where it is then.
  let further = Coordinate(latitude: 52.1, longitude: 5.12)
  view.move(.follow(further, heading: 0), number: 2)
  #expect(view.regions.count == 2)
  #expect(!view.glide(at: 101))
  let spans = view.regions.map(\.0.span.longitudeDelta)
  try #require(spans.count == 3)
  #expect(spans[0] > spans[1] && spans[1] > spans[2] && spans[2] == 0.012)
  func middleAcross() -> Double {
    view.convert(CGPoint(x: view.bounds.midX, y: 0), toCoordinateFrom: view).longitude
  }
  #expect(abs(middleAcross() - 5.12) < 1e-5)

  // From here on with every step, at once.
  view.move(.follow(home, heading: 0), number: 3)
  #expect(view.regions.count == 3)
  #expect(abs(middleAcross() - home.longitude) < 1e-5)
  #expect(abs(view.region.span.longitudeDelta - 0.012) < 0.0002)
  #expect(view.regions.allSatisfy { !$0.1 })
  #expect(!view.glide(at: 102))
}

// The tab bar goes just after the start, and the map grows below. The driver may have turned
// and tilted the map.
@MainActor @Test(arguments: [(0, 0), (40, 0), (320, 0), (0, 30)] as [(Double, CGFloat)])
func theGlideBeginsWithWhatIsOnTheScreen(heading: Double, pitch: CGFloat) throws {
  let view = mapView()
  // The status bar, and later the home bar.
  view.insetsLayoutMarginsFromSafeArea = false
  view.layoutMargins = UIEdgeInsets(top: 59, left: 0, bottom: 0, right: 0)
  view.layoutIfNeeded()
  view.setRegion(
    MKCoordinateRegion(
      center: home.location, span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)),
    animated: false)
  let camera = try #require(view.camera.copy() as? MKMapCamera)
  camera.heading = heading
  camera.pitch = pitch
  view.setCamera(camera, animated: false)
  let spots = [CGPoint(x: 100, y: 378), CGPoint(x: 300, y: 378)]
  let ground = spots.map { view.convert($0, toCoordinateFrom: view) }
  /// How far the ground has moved over the screen. In a tilted map what is farther away is
  /// smaller, and that changes a little with the height of the map.
  func moved() -> CGFloat {
    let now = ground.map { view.convert($0, toPointTo: view) }
    return zip(spots, now).map { hypot($0.x - $1.x, $0.y - $1.y) }.max()!
  }
  let atMost: CGFloat = pitch == 0 ? 1 : 25

  view.move(.follow(home, heading: 0), number: 1)
  view.layoutMargins.bottom = 34
  view.frame.size.height += 100
  view.layoutIfNeeded()
  // Already before the first refresh of the screen.
  #expect(moved() < atMost)
  #expect(view.glide(at: 100))
  #expect(moved() < atMost)
  #expect(abs(view.camera.heading - heading) < 0.1 && abs(view.camera.pitch - pitch) < 0.1)

  // It ends with the heading of the truck at the top and without a tilt.
  #expect(view.glide(at: 100.9))
  let left = min(view.camera.heading, 360 - view.camera.heading)
  #expect(left < 5 && view.camera.pitch < 5)
  #expect(!view.glide(at: 101))
  #expect(abs(view.camera.heading) < 0.1 && view.camera.pitch < 0.1)
}

@MainActor @Test func aStopEndsTheGlideAndTheNextDriveGlidesAgain() {
  let view = mapView()
  view.move(.follow(home, heading: 0), number: 1)
  #expect(view.glide(at: 100))
  view.move(.fit([home, place("a", latitude: 52.2).coordinate]), number: 2)
  view.regions = []
  #expect(!view.glide(at: 100.5))
  #expect(view.regions.isEmpty)
  view.move(.follow(home, heading: 0), number: 3)
  #expect(view.regions.isEmpty)
  #expect(view.glide(at: 200))
}

// MARK: - The map turns with the road

/// Where the truck stands on the screen, and where something is that lies ahead of it.
@MainActor private func spots(
  _ view: TruckMapView, truck: Coordinate, heading: Double
) -> (truck: CGPoint, ahead: CGPoint) {
  let turned = heading * .pi / 180
  let ahead = Coordinate(
    latitude: truck.latitude + 0.002 * cos(turned),
    longitude: truck.longitude + 0.002 * sin(turned) / cos(truck.latitude * .pi / 180))
  return (
    view.convert(truck.location, toPointTo: view), view.convert(ahead.location, toPointTo: view)
  )
}

@MainActor private func following(_ heading: Double, covered: CGFloat = 0) -> RecordingMapView {
  let view = mapView()
  view.insetsLayoutMarginsFromSafeArea = false
  view.layoutMargins = UIEdgeInsets(top: 59, left: 0, bottom: 34 + covered, right: 0)
  view.covered = covered
  show(content(route: [home, place("a", latitude: 52.2).coordinate], heading: heading), on: view)
  view.move(.follow(home, heading: heading), number: 1)
  while view.glide(at: Double(view.regions.count)) {}
  return view
}

@MainActor @Test(arguments: [0, 37, 90, 200, 359] as [Double], [0, 86] as [CGFloat])
func whatLiesAheadIsUpAndTheTruckStaysOnItsPlace(heading: Double, covered: CGFloat) {
  let view = following(heading, covered: covered)
  let (truck, ahead) = spots(view, truck: home, heading: heading)
  #expect(abs(truck.x - ahead.x) < 1 && ahead.y < truck.y - 50, "\(truck) \(ahead)")
  // Below the middle, on the same place for every heading and with or without the drive bar.
  let room = CGRect(x: 0, y: 59, width: 393, height: 756 - 59 - 34)
  #expect(abs(truck.x - 196.5) < 1, "\(truck)")
  #expect(abs(truck.y - (room.midY + 0.17 * room.height)) < 1.5, "\(truck)")

  // And with every step after it, also far away.
  let further = Coordinate(latitude: 52.6, longitude: 5.3)
  view.move(.follow(further, heading: heading + 10), number: 2)
  let then = spots(view, truck: further, heading: heading + 10)
  #expect(abs(then.truck.x - truck.x) < 1 && abs(then.truck.y - truck.y) < 2, "\(then)")
  #expect(abs(then.truck.x - then.ahead.x) < 1 && then.ahead.y < then.truck.y)
}

@MainActor @Test func theTruckPointsAlongTheRoadAlsoWhenTheMapIsNotThereYet() throws {
  let view = mapView()
  let route = [home, place("a", latitude: 52.2).coordinate]
  show(content(), on: view)
  let truck = try #require(view.annotations.compactMap { $0 as? TruckAnnotation }.first)
  let marker = try #require(view.mapView(view, viewFor: truck) as? MarkerView)
  view.truckView = marker
  func points() -> Double { atan2(marker.picture.transform.b, marker.picture.transform.a) * 180 / .pi }
  let parked = marker.picture.image
  #expect(points() == 0)

  // The north is still up.
  show(content(route: route, heading: 90), on: view)
  view.move(.follow(home, heading: 90), number: 1)
  #expect(marker.picture.image !== parked)
  #expect(view.glide(at: 0))
  #expect(abs(points() - 90) < 0.1)
  #expect(view.glide(at: 0.5))
  #expect(points() > 5 && points() < 85)
  while view.glide(at: 1) {}
  #expect(abs(points()) < 0.1)
  // In a corner the truck turns before the map does.
  show(content(route: route, heading: 60), on: view)
  view.move(.follow(home, heading: 80), number: 2)
  #expect(abs(points() + 20) < 0.1)
  #expect(marker.picture.bounds.size == CGSize(width: 116, height: 116))

  show(content(), on: view)
  #expect(points() == 0 && marker.picture.image === parked)
}

@MainActor @Test func afterADriveTheNorthIsUpAgain() {
  let view = following(120)
  #expect(!view.showsCompass)
  show(content(stops: [place("a", latitude: 52.2)]), on: view)
  view.move(.fit([home, place("a", latitude: 52.2).coordinate]), number: 2)
  view.layoutIfNeeded()
  #expect(view.showsCompass)
  #expect(view.rects.count == 1)
  #expect(abs(shortestTurn(from: 0, to: view.camera.heading)) < 0.1)
}

// The edge is only there to be drawn in time: on the screen everything is where it would be on
// a map without it.
@MainActor @Test(arguments: [
  .zoom(home, span: 0.02), .follow(home, heading: 0),
  .fit([home, Coordinate(latitude: 52.3, longitude: 5.3)]),
  .fit([home, Coordinate(latitude: 52.1, longitude: 6.9)]),
] as [CameraMove])
func theEdgeOfTheMapChangesNothingOnTheScreen(move: CameraMove) throws {
  // In a window, for the margins of a real screen.
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let host = UIViewController()
  window.rootViewController = host
  window.isHidden = false
  defer { window.isHidden = true }
  let plain = TruckMapView()
  let whole = MapWithEdge(TruckMapView())
  for view in [plain, whole] as [UIView] {
    view.frame = host.view.bounds
    host.view.addSubview(view)
  }
  host.view.layoutIfNeeded()
  #expect(plain.layoutMargins.top > 0 && plain.layoutMargins.left == 0)
  #expect(whole.map.frame == whole.bounds.insetBy(dx: -100, dy: -100))
  #expect(whole.clipsToBounds)

  let route = [home, place("a", latitude: 52.2).coordinate]
  for map in [plain, whole.map] {
    UIView.performWithoutAnimation {
      if case .follow = move { show(content(route: route), on: map) }
      map.move(move, number: 1)
    }
    if case .follow = move {
      #expect(map.glide(at: 0))
      #expect(map.glide(at: 0.5))
    }
  }
  func spots(_ map: TruckMapView, in view: UIView) -> [CGPoint] {
    [home, Coordinate(latitude: 52.091, longitude: 5.115), Coordinate(latitude: 52.3, longitude: 5.3)]
      .map { view.convert(map.convert($0.location, toPointTo: map), from: map) }
  }
  func compare() {
    for (one, other) in zip(spots(plain, in: plain), spots(whole.map, in: whole)) {
      #expect(hypot(one.x - other.x, one.y - other.y) < 1, "\(one) \(other)")
    }
  }
  // Both have really moved from the start over the Netherlands, 3 degrees wide.
  #expect(plain.region.span.longitudeDelta < 2.5)
  compare()
  if case .follow = move {
    #expect(!plain.glide(at: 1))
    #expect(!whole.map.glide(at: 1))
    compare()
  }
}

/// Apple's logo on the map, in a view.
@MainActor private func logo(in view: UIView) throws -> CGRect {
  var queue = [view]
  while let next = queue.popLast() {
    if String(describing: type(of: next)).contains("AppleLogo") {
      return view.convert(next.bounds, from: next)
    }
    queue += next.subviews
  }
  throw Down()
}

// Apple wants its logo in sight. In the original it lies under the card and the drive bar.
@MainActor @Test(arguments: [
  (.follow(home, heading: 0), 0), (.follow(home, heading: 0), 40),
  (.fit([home, Coordinate(latitude: 52.3, longitude: 5.3)]), 0),
] as [(CameraMove, Double)])
func theLogoStandsAboveWhatLiesOverTheMap(move: CameraMove, turned: Double) throws {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let host = UIViewController()
  window.rootViewController = host
  window.isHidden = false
  defer { window.isHidden = true }
  let (free, partly) = (MapWithEdge(TruckMapView()), MapWithEdge(TruckMapView()))
  for view in [free, partly] {
    view.frame = host.view.bounds
    host.view.addSubview(view)
  }
  host.view.layoutIfNeeded()
  partly.covered = 204
  let bottom = host.view.bounds.height
  #expect(try logo(in: free).maxY > bottom - 60)

  let route = [home, place("a", latitude: 52.2).coordinate]
  func spots(_ view: MapWithEdge) -> [CGPoint] {
    [home, Coordinate(latitude: 52.3, longitude: 5.3)]
      .map { view.convert(view.map.convert($0.location, toPointTo: view.map), from: view.map) }
  }
  for view in [free, partly] {
    if turned != 0 {
      // By the driver, before the start.
      let camera = try #require(view.map.camera.copy() as? MKMapCamera)
      camera.centerCoordinateDistance = 40_000
      camera.centerCoordinate = home.location
      (camera.heading, camera.pitch) = (turned, 20)
      let margins = view.map.layoutMargins
      view.map.layoutMargins = free.map.layoutMargins
      view.map.setCamera(camera, animated: false)
      view.map.layoutMargins = margins
    }
    UIView.performWithoutAnimation {
      if case .follow = move { show(content(route: route), on: view.map) }
      view.map.move(move, number: 1)
    }
  }
  if case .follow = move {
    // The truck is where it would be without the bar, all the way.
    for time in [0, 0.5, 1] {
      _ = free.map.glide(at: time)
      _ = partly.map.glide(at: time)
      let (one, other) = (spots(free)[0], spots(partly)[0])
      #expect(hypot(one.x - other.x, one.y - other.y) < 1, "\(time) \(one) \(other)")
    }
    #expect(abs(partly.map.region.span.longitudeDelta - 0.012) < 0.0004)
  } else {
    #expect(spots(partly).allSatisfy { $0.y <= bottom - 204 - 39 }, "\(spots(partly))")
  }
  host.view.layoutIfNeeded()
  let place = try logo(in: partly)
  // Its view has 3 empty points below that hang over the margin.
  #expect(place.maxY <= bottom - 200 && place.maxY > bottom - 210, "\(place)")

  // Without the panel it goes back.
  partly.covered = 0
  host.view.layoutIfNeeded()
  #expect(try logo(in: partly) == logo(in: free))
}

// The driver may take all stops off the plan while the route is still being made.
@MainActor @Test func aDriveWithoutAPlanAlsoEndsForTheMap() {
  let view = mapView()
  let route = [home, place("a", latitude: 52.2).coordinate]
  show(content(route: route), on: view)
  view.move(.follow(home, heading: 0), number: 1)
  while view.glide(at: Double(view.regions.count)) {}
  show(content(), on: view)
  view.regions = []

  show(content(route: route), on: view)
  view.move(.follow(home, heading: 0), number: 2)
  #expect(view.regions.isEmpty)
  #expect(view.glide(at: 200))
}

@Test func theGlideComesCloserEvenlyWithTheTruckInView() {
  func point(_ latitude: Double, _ longitude: Double) -> MKMapPoint {
    MKMapPoint(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
  }
  // A map 400 points wide with its middle at 300.
  let degree = MKMapSize.world.width / 360
  func step(_ glide: Glide, after seconds: Double) -> MKCoordinateRegion {
    glide.step(to: end, turned: 0, after: seconds, width: 400, middle: 300).region
  }
  let end = MKCoordinateRegion(
    center: CLLocationCoordinate2D(latitude: 52, longitude: 5),
    span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012))
  let glide = Glide(place: point(52.4, 5.4), y: 300, scale: 1.2 * degree / 400)
  let start = step(glide, after: 0)
  #expect(abs(start.center.latitude - 52.4) < 1e-6 && abs(start.span.longitudeDelta - 1.2) < 1e-6)
  let last = step(glide, after: Glide.seconds)
  #expect(abs(last.center.longitude - 5) < 1e-6)
  #expect(abs(last.span.longitudeDelta - 0.012) < 1e-6)
  #expect(abs(last.span.latitudeDelta - 0.012) < 1e-6)
  // Halfway ten times closer of the hundred times.
  let half = step(glide, after: Glide.seconds / 2)
  #expect(abs(half.span.longitudeDelta - 0.12) < 1e-6)
  // On the screen the truck only comes nearer to the middle.
  let offsets = (0...20).map { part in
    let region = step(glide, after: Glide.seconds * Double(part) / 20)
    return (region.center.longitude - 5) / region.span.longitudeDelta
  }
  #expect(zip(offsets, offsets.dropFirst()).allSatisfy { $0 >= $1 - 1e-9 })

  // As close as the end already: it only moves over.
  let level = step(
    Glide(place: point(52, 5.01), y: 300, scale: 0.012 * degree / 400), after: Glide.seconds / 2)
  #expect(abs(level.center.longitude - 5.005) < 1e-6)
  #expect(abs(level.span.longitudeDelta - 0.012) < 1e-6)
}

// A move that is there before the map has a size is made when it gets one.
@MainActor @Test func aMoveWaitsForTheMapToHaveASize() {
  let view = RecordingMapView(frame: .zero)
  view.regions = []
  view.move(.zoom(home, span: 0.02), number: 1)
  #expect(view.regions.isEmpty)
  view.frame = CGRect(x: 0, y: 0, width: 393, height: 756)
  view.layoutIfNeeded()
  // Without the moves MapKit makes itself: the start first, then the waiting move.
  let spans = view.regions.map { $0.0.span.latitudeDelta }.filter { [3, 0.02].contains($0) }
  #expect(spans == [3, 0.02])
}

@MainActor @Test func theSameMoveTwiceCountsTwice() async {
  let map = model()
  await map.findLocation()
  map.addBreak(place("a", latitude: 52.2))
  map.addBreak(place("a", latitude: 52.2))
  let move = map.camera
  let moves = map.cameraMoves
  map.moveStopUp(id: map.stops[1].id)
  #expect(map.camera == move)
  #expect(map.cameraMoves == moves + 1)
}

// The map changes size when the tab bar goes or comes back.
@MainActor @Test func aNewSizeMakesAMoveThatStillHoldsAgain() {
  func resize(_ view: RecordingMapView) {
    view.regions = []
    view.rects = []
    view.frame.size.height += 100
    view.layoutIfNeeded()
  }
  func follows(_ view: RecordingMapView) -> Int {
    view.regions.filter { $0.0.span.longitudeDelta == 0.012 }.count
  }
  let view = mapView()
  show(content(route: [home, place("a", latitude: 52.2).coordinate]), on: view)
  view.move(.follow(home, heading: 0), number: 1)
  while view.glide(at: Double(view.regions.count)) {}
  resize(view)
  #expect(follows(view) == 1)

  // Stopped without anything to keep in view: the map stays where it is.
  show(content(), on: view)
  resize(view)
  #expect(follows(view) == 0)

  view.move(.fit([home, place("a", latitude: 52.2).coordinate]), number: 2)
  resize(view)
  #expect(view.rects.count == 1)

  // The driver may have moved the map since a zoom.
  view.move(.zoom(home, span: 0.02), number: 3)
  resize(view)
  #expect(view.regions.allSatisfy { $0.0.span.latitudeDelta != 0.02 })
  #expect(view.rects.isEmpty)
}

// MARK: - The location

/// Refuses until it is allowed in Settings.
private final class LaterFinder: LocationFinder {
  let allowed = Mutex(false)

  func find() async throws -> Coordinate {
    guard allowed.withLock({ $0 }) else { throw LocationRefused() }
    return home
  }
}

@Observable @MainActor private final class Phase { var now = ScenePhase.active }

// In the original the app has to be started again.
@MainActor @Test(.timeLimit(.minutes(1))) func backFromSettingsTheAppAsksForTheLocationAgain()
  async throws
{
  struct App<Screen: View>: View {
    let phase: Phase
    let screen: Screen
    var body: some View { screen.environment(\.scenePhase, phase.now) }
  }
  let finder = LaterFinder()
  let http = FakeHTTP { _ in json("{}") }
  let map = MapModel(
    search: PlaceSearch(http: http, geocoder: FakeGeocoder()),
    router: Router(http: http, server: nil), locationFinder: finder)
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let phase = Phase()
  let window = try testWindow(CGSize(width: 393, height: 756))
  window.rootViewController = UIHostingController(
    rootView: App(
      phase: phase,
      screen: MapScreen(
        model: map, truckStops: TruckStops(http: http, server: nil),
        garage: GarageStore(defaults: defaults))))
  window.isHidden = false
  defer { window.isHidden = true }
  while map.status != .refused { try await Task.sleep(for: .milliseconds(20)) }

  phase.now = .background
  finder.allowed.withLock { $0 = true }
  try await Task.sleep(for: .milliseconds(200))
  #expect(map.status == .refused)
  phase.now = .active
  let start = ContinuousClock.now
  while map.status != .ready, start.duration(to: .now) < .seconds(5) {
    try await Task.sleep(for: .milliseconds(20))
  }
  #expect(map.status == .ready && map.myLocation == home)
}

// MARK: - The blur while typing

@MainActor @Test(.timeLimit(.minutes(1))) func theBlurIsThereOnlyWhileTyping() async throws {
  let view = TypingBlurView(frame: CGRect(x: 0, y: 0, width: 393, height: 756))
  let middle = CGPoint(x: 100, y: 100)
  #expect(view.blur == nil)
  #expect(view.alpha == 0)
  #expect(view.hitTest(middle, with: nil) == nil)

  NotificationCenter.default.post(name: UIResponder.keyboardWillShowNotification, object: nil)
  #expect(view.blur?.intensity == 30)
  #expect(view.blur?.frame == view.bounds)
  #expect(view.alpha == 1)
  #expect(view.hitTest(middle, with: nil) === view)
  let fade = try #require(view.layer.animation(forKey: "fade"))
  #expect(fade.duration == 0.25)

  NotificationCenter.default.post(name: UIResponder.keyboardWillHideNotification, object: nil)
  // No taps from the start of the fade.
  #expect(view.hitTest(middle, with: nil) == nil)
  while view.blur != nil { try await Task.sleep(for: .milliseconds(20)) }
  #expect(view.alpha == 0)
}

// Without the keyboard a tap anywhere reaches the map.
@MainActor @Test(.timeLimit(.minutes(1))) func tapsReachTheMap() async throws {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let truckStops = TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil)
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  window.rootViewController = UIHostingController(
    rootView: MapScreen(
      model: model(), truckStops: truckStops, garage: GarageStore(defaults: defaults)))
  window.isHidden = false
  defer { window.isHidden = true }
  try await Task.sleep(for: .milliseconds(200))
  window.layoutIfNeeded()
  var hit = window.hitTest(CGPoint(x: window.bounds.midX, y: 150), with: nil)
  while let view = hit, !(view is TruckMapView) { hit = view.superview }
  #expect(hit is TruckMapView)
}

// MARK: - In SwiftUI

/// As the app lays it out: what lies under the map goes while driving.
private struct Frame: View {
  let model: MapModel

  var body: some View {
    VStack(spacing: 0) {
      MapCanvas(model: model, truck: nil, cabColor: .blue)
      if !model.isDriving { Color.clear.frame(height: 100) }
    }
  }
}

/// Waits until `holds` has been true without a break for this long. The end is far off, so
/// that a busy Mac does not fail a test; the caller's expectations say what was not met.
@MainActor private func waitUntilItStays(for steady: Duration, _ holds: () -> Bool) async throws {
  let clock = ContinuousClock(), end = clock.now + .seconds(40)
  var since: ContinuousClock.Instant?
  while clock.now < end {
    if holds() {
      let from = since ?? clock.now
      since = from
      if clock.now - from >= steady { return }
    } else {
      since = nil
    }
    try await Task.sleep(for: .milliseconds(20))
  }
}

// The tab bar goes in the same update as the move to the truck. A region set on the old
// size comes out closer by as much as the map grows.
@MainActor @Test(.timeLimit(.minutes(1))) func theFirstFollowFitsTheNewSizeOfTheMap() async throws {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let map = model()
  await map.findLocation()
  window.rootViewController = UIHostingController(rootView: Frame(model: map))
  window.isHidden = false
  defer { window.isHidden = true }
  var canvas: TruckMapView?
  // The map is there, on screen with a size, and no longer changes.
  var seen: [Double] = []
  try await waitUntilItStays(for: .milliseconds(500)) {
    var queue: [UIView] = [window]
    while canvas == nil, let view = queue.popLast() {
      canvas = view as? TruckMapView
      queue += view.subviews
    }
    guard let view = canvas, view.window != nil, !view.bounds.isEmpty else { return false }
    let now = [view.bounds.height, view.region.span.longitudeDelta, view.region.center.latitude]
    defer { seen = now }
    return now == seen
  }
  let view = try #require(canvas)
  let before = view.bounds.height

  #expect(await map.startRoute())
  try await waitUntilItStays(for: .seconds(1)) {
    view.bounds.height == before + 100 && abs(view.region.span.longitudeDelta - 0.012) < 0.0004
  }
  #expect(view.bounds.height == before + 100)
  // 0.012 degrees across the width, which is the narrow side.
  #expect(abs(view.region.span.longitudeDelta - 0.012) < 0.0004)
}

@MainActor @Test func theTextOnAPinGrowsWithTheTextSizeButNotTheCircle() throws {
  let normal = try #require(
    markerPicture(MapPin(look: .stop(1)), textSize: .large, displayScale: 3))
  let large = try #require(
    markerPicture(MapPin(look: .stop(1)), textSize: .accessibility1, displayScale: 3))
  #expect(normal.size == large.size)
  #expect(normal.pngData() != large.pngData())
}

// The tab bar stays where it is when the keyboard opens, and so must the map: a map that
// grows and shrinks again ends up zoomed out.
@MainActor @Test(.timeLimit(.minutes(1))) func theKeyboardDoesNotResizeTheMap() async throws {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  let truckStops = TruckStops(http: FakeHTTP { _ in throw Down() }, server: nil)
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  // As the app lays it out: the tab bar below, and nothing moves for the keyboard.
  window.rootViewController = UIHostingController(
    rootView: VStack(spacing: 0) {
      MapScreen(model: model(), truckStops: truckStops, garage: GarageStore(defaults: defaults))
      Color.clear.frame(height: 100)
    }
    .ignoresSafeArea(edges: .bottom)
    .ignoresSafeArea(.keyboard))
  window.makeKeyAndVisible()
  defer { window.isHidden = true }
  var canvas: TruckMapView?
  while canvas?.bounds.isEmpty ?? true {
    try await Task.sleep(for: .milliseconds(20))
    var queue: [UIView] = [window]
    while let view = queue.popLast() {
      canvas = canvas ?? view as? TruckMapView
      queue += view.subviews
    }
  }
  let view = try #require(canvas)
  let before = view.bounds.height

  // GameController only starts looking for a keyboard when it is first asked.
  _ = GCKeyboard.coalesced
  let keyboard = KeyboardWatch()
  let field = UITextField(frame: CGRect(x: 0, y: 100, width: 100, height: 40))
  window.addSubview(field)
  #expect(field.becomeFirstResponder())
  defer { field.resignFirstResponder() }
  // Far off, so that a busy Mac does not fail the test. It goes on as soon as there is one.
  let deadline = ContinuousClock.now + .seconds(45)
  while !keyboard.shown && ContinuousClock.now < deadline {
    try await Task.sleep(for: .milliseconds(20))
  }
  // With a hardware keyboard connected, as Xcode's Device Hub does, some simulators bring up
  // none, and there is nothing to test. One reports the hardware keyboard either way.
  if !keyboard.shown && GCKeyboard.coalesced != nil {
    try Test.cancel("no keyboard comes up: a hardware keyboard is connected")
  }
  let frame = try #require(keyboard.frame, "no keyboard came up")
  try #require(frame.height > 0 && frame.minY < window.bounds.maxY, "no keyboard on screen")
  try #require(keyboard.shown)
  window.layoutIfNeeded()
  #expect(view.bounds.height == before)
}

/// What the keyboard says when it comes up.
@MainActor private final class KeyboardWatch: NSObject {
  private(set) var frame: CGRect?
  private(set) var shown = false

  override init() {
    super.init()
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(willShow), name: UIResponder.keyboardWillShowNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(didShow), name: UIResponder.keyboardDidShowNotification,
      object: nil)
  }

  @objc private func willShow(_ note: Notification) {
    frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
  }

  @objc private func didShow() { shown = true }
}

// While driving no callout from before may be left open.
@MainActor @Test func theStartOfADriveClosesAnOpenCallout() throws {
  let view = mapView()
  let a = place("a", latitude: 52.2)
  show(content(stops: [a]), on: view)
  view.selectAnnotation(try #require(pins(view).first), animated: false)
  #expect(view.selectedAnnotations.count == 1)
  show(content(stops: [a], route: [home, a.coordinate]), on: view)
  #expect(view.selectedAnnotations.isEmpty)
  // One opened while driving stays, as in the original.
  view.selectAnnotation(try #require(pins(view).first), animated: false)
  show(content(stops: [a], route: [home, a.coordinate], truck: a.coordinate), on: view)
  #expect(view.selectedAnnotations.count == 1)
}
