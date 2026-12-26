import MapKit
import SwiftUI

extension Coordinate {
  var location: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
}

/// What lies on the map. Compared part by part, so only what changed is made again.
struct MapLayers: Equatable {
  struct Pin: Equatable {
    var id: String
    var name: String
    var coordinate: Coordinate
    var look: PinLook
  }

  /// The dashed line before the start, or the route over the roads.
  enum Line: Equatable { case planned([Coordinate]), driving([Coordinate]) }

  var pins: [Pin]
  var line: Line?
  var truck: Coordinate?
  /// Which way it drives, in degrees from the north, or nil when it does not.
  var truckHeading: Double?

  init(
    stops: [Place], destination: Place?, route: [Coordinate]?, routePoints: [Coordinate],
    truck: Coordinate?, truckHeading: Double? = nil
  ) {
    pins = zip(stops, stopNumbers(stops)).map { stop, number in
      Pin(
        id: "stop:\(stop.id)", name: stop.name, coordinate: stop.coordinate,
        look: number.map(PinLook.stop) ?? .rest)
    }
    if let destination {
      pins.append(
        Pin(
          id: "end:\(destination.id)", name: destination.name,
          coordinate: destination.coordinate, look: .destination))
    }
    if let route {
      line = .driving(route)
    } else if routePoints.count >= 2 {
      line = .planned(routePoints)
    }
    self.truck = truck
    self.truckHeading = truckHeading
  }
}

extension MapLayers {
  @MainActor init(_ map: MapModel) {
    self.init(
      stops: map.stops, destination: map.destination, route: map.route?.path,
      routePoints: map.routePoints, truck: map.truckPosition,
      truckHeading: map.isDriving ? map.truckHeading : nil)
  }
}

final class PinAnnotation: NSObject, MKAnnotation {
  var pin: MapLayers.Pin
  @objc dynamic var coordinate: CLLocationCoordinate2D
  @objc dynamic var title: String?

  init(_ pin: MapLayers.Pin) {
    self.pin = pin
    coordinate = pin.coordinate.location
    title = pin.name
  }
}

final class TruckAnnotation: NSObject, MKAnnotation {
  @objc dynamic var coordinate: CLLocationCoordinate2D

  init(_ coordinate: Coordinate) {
    self.coordinate = coordinate.location
  }
}

final class RouteLine: MKPolyline {
  /// The dashed line, and the wide soft and the sharp line of the route.
  enum Style { case planned, glow, sharp }
  var style = Style.planned

  static func make(_ points: [Coordinate], _ style: Style) -> RouteLine {
    let locations = points.map(\.location)
    let line = RouteLine(coordinates: locations, count: locations.count)
    line.style = style
    return line
  }
}

/// A picture on the map. MapKit makes room for the size of the view; the glow of the ring
/// around the truck hangs out of it.
final class MarkerView: MKAnnotationView {
  let picture = UIImageView()

  // MapKit hides its own names and icons only under a view that answers this with something
  // else than "hidden", and whose `displayPriority` is `.required`. MapKit does not publish
  // it for a view of one's own; the original's marker declares it, so its labels make room.
  @objc let titleVisibility = MKFeatureVisibility.adaptive

  override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
    super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
    addSubview(picture)
    displayPriority = .required
  }

  required init?(coder: NSCoder) { nil }
}

/// Apple's map with the pins, the lines and the truck. It is set up as react-native-maps
/// sets it up, which changes nothing of MapKit but the dark look.
class TruckMapView: MKMapView, MKMapViewDelegate {
  /// Where the map starts before we know your location: the Netherlands.
  private static let start = MKCoordinateRegion(
    center: CLLocationCoordinate2D(latitude: 52.1, longitude: 5.3),
    span: MKCoordinateSpan(latitudeDelta: 3, longitudeDelta: 3))

  private var line: MapLayers.Line?
  private var pins: [String: PinAnnotation] = [:]
  private var truck: TruckAnnotation?
  private var truckHeading: Double?

  private var cab: (pictures: TruckPictures?, color: Color) = (nil, .clear)
  private var textSize = DynamicTypeSize.large
  private var scale: CGFloat = 3
  /// Each look is drawn once.
  private var pinPictures: [PinLook: UIImage] = [:]
  /// The marker of the truck where it stands, and while it drives.
  private var truckPictures: [Bool: UIImage] = [:]

  private var movesSeen = 0
  private var waitingMove: CameraMove?
  private var lastMove: CameraMove?
  private var size = CGSize.zero
  private var started = false
  /// The part of the bottom margin that is there because something lies over the map.
  var covered: CGFloat = 0

  /// The truck the map stays on while driving, and which way is up then.
  private var followed: (truck: Coordinate, heading: Double)?
  /// How high the camera is over the truck, at the equator, for a map with this room.
  private var height: (size: CGSize, margins: UIEdgeInsets, meters: Double)?
  /// Which way is up on the map as it was last put.
  private var turned = 0.0
  /// Until the map is there.
  private var glide: (way: Glide, began: Double?, seconds: Double, clock: Task<Void, Never>)?

  override init(frame: CGRect) {
    super.init(frame: frame)
    delegate = self
    overrideUserInterfaceStyle = .dark
  }

  required init?(coder: NSCoder) { nil }

  // MARK: - What lies on the map

  func show(
    _ layers: MapLayers, truck pictures: TruckPictures?, cabColor: Color,
    textSize: DynamicTypeSize, displayScale: CGFloat
  ) {
    let resized = textSize != self.textSize || displayScale != scale
    let repainted = pictures !== cab.pictures || cabColor != cab.color
    // Stored first: what is drawn again must be drawn with the new values.
    self.textSize = textSize
    scale = displayScale
    cab = (pictures, cabColor)
    if resized {
      pinPictures = [:]
      for pin in pins.values {
        if let view = view(for: pin) as? MarkerView { dress(view, pin.pin.look) }
      }
    }
    let starts = (layers.truckHeading == nil) != (truckHeading == nil)
    truckHeading = layers.truckHeading
    if resized || repainted { truckPictures = [:] }
    if resized || repainted || starts {
      if let truck, let view = view(for: truck) as? MarkerView { dress(view) }
    }
    show(layers.line)
    // The truck comes first, as in the original: it lies under the pins.
    show(truck: layers.truck)
    pointTruck()
    show(layers.pins)
  }

  private func show(_ new: MapLayers.Line?) {
    guard new != line else { return }
    // A callout that was open before a drive started goes.
    if case .driving = new {
      if case .driving = line {} else { selectedAnnotations = [] }
    }
    if case .driving = new {} else {
      // The next drive begins with its own zoom, also when no move came in between.
      followed = nil
      endGlide()
    }
    line = new
    // It would come up in the corner while the map turns with the road.
    if case .driving = new { showsCompass = false } else { showsCompass = true }
    removeOverlays(overlays)
    switch new {
    case .planned(let points): addOverlay(RouteLine.make(points, .planned))
    case .driving(let points):
      addOverlay(RouteLine.make(points, .glow))
      addOverlay(RouteLine.make(points, .sharp))
    case nil: break
    }
  }

  private func show(truck position: Coordinate?) {
    guard let position else {
      if let truck { removeAnnotation(truck) }
      truck = nil
      return
    }
    if let truck {
      let new = position.location
      if truck.coordinate.latitude != new.latitude || truck.coordinate.longitude != new.longitude {
        truck.coordinate = new
      }
    } else {
      let new = TruckAnnotation(position)
      truck = new
      addAnnotation(new)
    }
  }

  private func show(_ new: [MapLayers.Pin]) {
    for (id, annotation) in pins where !new.contains(where: { $0.id == id }) {
      removeAnnotation(annotation)
      pins[id] = nil
    }
    for pin in new {
      guard let annotation = pins[pin.id] else {
        let annotation = PinAnnotation(pin)
        pins[pin.id] = annotation
        addAnnotation(annotation)
        continue
      }
      let old = annotation.pin
      guard old != pin else { continue }
      annotation.pin = pin
      if old.coordinate != pin.coordinate { annotation.coordinate = pin.coordinate.location }
      if old.name != pin.name { annotation.title = pin.name }
      if let view = view(for: annotation) as? MarkerView {
        view.accessibilityLabel = pin.name
        if old.look != pin.look { dress(view, pin.look) }
      }
    }
  }

  private func dress(_ view: MarkerView, _ look: PinLook) {
    let picture =
      pinPictures[look]
      ?? markerPicture(MapPin(look: look), textSize: textSize, displayScale: scale)
    pinPictures[look] = picture
    view.picture.image = picture
    view.bounds.size = CGSize(width: MapPin.size, height: MapPin.height)
    // The point is on the place, not the middle.
    view.centerOffset = CGPoint(x: 0, y: -MapPin.height / 2)
    view.picture.frame = CGRect(origin: .zero, size: picture?.size ?? .zero)
  }

  /// The truck.
  private func dress(_ view: MarkerView) {
    let drives = truckHeading != nil
    let picture =
      truckPictures[drives]
      ?? markerPicture(
        TruckMarker(
          picture: drives ? cab.pictures?.driving : cab.pictures?.parked, cabColor: cab.color),
        textSize: textSize, displayScale: scale)
    truckPictures[drives] = picture
    view.picture.image = picture
    view.bounds.size = CGSize(width: TruckMarker.ring, height: TruckMarker.ring)
    // A turned view has no frame of its own.
    view.picture.transform = .identity
    view.picture.frame = view.bounds.insetBy(
      dx: -TruckMarker.glowRoom, dy: -TruckMarker.glowRoom)
    point(view)
  }

  /// The truck points along the road, on a map that may be on its way to that still.
  private func pointTruck() {
    if let truck, let view = view(for: truck) as? MarkerView { point(view) }
  }

  private func point(_ view: MarkerView) {
    let degrees = truckHeading.map { shortestTurn(from: turned, to: $0) } ?? 0
    view.picture.transform = CGAffineTransform(rotationAngle: degrees * .pi / 180)
  }

  // MARK: - Camera

  /// Makes a move that was not made yet. `number` tells a new move from the one before,
  /// also when both are the same: any other update must leave a panned map alone.
  func move(_ camera: CameraMove?, number: Int) {
    guard number != movesSeen else { return }
    movesSeen = number
    waitingMove = camera
    lastMove = camera
    makeMoves()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    if bounds.size != size, !bounds.isEmpty {
      size = bounds.size
      // MapKit keeps the height of its camera when the map grows or shrinks, so a move made
      // for the old size is off. The tab bar goes and comes back in the same update as the
      // move of a start or stop, and the new size may come after it.
      if moveStillHolds { waitingMove = lastMove }
      // Before it is drawn: MapKit has moved what is on the screen to the new middle.
      showGlide()
    }
    makeMoves()
  }

  /// Following while driving, and keeping all in view. A zoom is not made again: the
  /// driver may have moved the map since.
  private var moveStillHolds: Bool {
    switch (lastMove, line) {
    case (.follow, .driving), (.fit, _): true
    default: false
    }
  }

  /// A region only comes out right once the map has a size.
  private func makeMoves() {
    guard !bounds.isEmpty else { return }
    if !started {
      started = true
      setRegion(Self.start, animated: false)
    }
    guard let move = waitingMove else { return }
    waitingMove = nil
    if case .follow(let truck, let heading) = move { return follow(truck, heading) }
    followed = nil
    endGlide()
    // Animated as MapKit does it: react-native-maps drops the duration it is given.
    switch move {
    case .follow: break
    case .zoom(let center, let span):
      setRegion(Self.region(around: center, span: span), animated: true)
    case .fit(let points):
      setVisibleMapRect(
        RouteLine.make(points, .planned).boundingMapRect,
        edgePadding: UIEdgeInsets(top: 100, left: 50, bottom: 40, right: 50), animated: true)
    }
  }

  private static func region(around center: Coordinate, span: Double) -> MKCoordinateRegion {
    MKCoordinateRegion(
      center: center.location,
      span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
  }

  /// The truck moves at every refresh of the screen and takes the map along. Not with an
  /// animation of MapKit: each one would break off the one before, and the map would jerk.
  private func follow(_ truck: Coordinate, _ heading: Double) {
    let begins = followed == nil
    followed = (truck, heading)
    if begins {
      let clock = Task { [weak self] in
        for await now in ScreenClock.times() {
          guard let self, self.glide(at: now) else { return }
        }
      }
      glide = (glideFromHere(), nil, 0, clock)
    }
    if glide == nil { goToTruck(truck, heading) }
  }

  private func goToTruck(_ truck: Coordinate, _ heading: Double) {
    asUncovered {
      // A turned map cannot be put with a region, and the height for one is only known afterwards.
      let round = cos(truck.latitude * .pi / 180)
      if height?.size != bounds.size || height?.margins != layoutMargins {
        setRegion(region(following: truck, heading), animated: false)
        height = (bounds.size, layoutMargins, camera.centerCoordinateDistance / round)
      }
      setCamera(
        MKMapCamera(
          lookingAtCenter: region(following: truck, heading).center,
          fromDistance: (height?.meters ?? 0) * round, pitch: 0, heading: heading),
        animated: false)
      turned = heading
    }
    pointTruck()
  }

  /// How far below the middle the truck stands, as a share of the height of the map: what lies
  /// ahead of it matters more than what lies behind.
  private static let lower = 0.17
  /// How much map is beside the truck, in degrees from left to right.
  private static let across = 0.012

  /// What the map shows of the road ahead. Only the width counts: a turned map is not as high as
  /// a region says.
  private func region(following truck: Coordinate, _ heading: Double) -> MKCoordinateRegion {
    let room = bounds.inset(by: layoutMargins)
    let perPoint = Self.across / 360 * MKMapSize.world.width / max(room.width, 1)
    let ahead = Self.lower * room.height * perPoint
    let place = MKMapPoint(truck.location)
    let turned = heading * .pi / 180
    return MKCoordinateRegion(
      center: MKMapPoint(x: place.x + ahead * sin(turned), y: place.y - ahead * cos(turned))
        .coordinate,
      span: MKCoordinateSpan(latitudeDelta: Self.across / 2, longitudeDelta: Self.across))
  }

  /// The truck stays on its place in the whole map, and not in what is left above the drive bar.
  /// An animated move cannot do this: it goes by the last margins.
  private func asUncovered(_ move: () -> Void) {
    if covered > 0 { layoutMargins.bottom -= covered }
    move()
    if covered > 0 { layoutMargins.bottom += covered }
  }

  private func glideFromHere() -> Glide {
    let y = bounds.midY
    let points = [-50, 0, 50].map { x in
      MKMapPoint(convert(CGPoint(x: bounds.midX + x, y: y), toCoordinateFrom: self))
    }
    let across = hypot(points[2].x - points[0].x, points[2].y - points[0].y)
    return Glide(
      place: points[1], y: y, scale: across / 100, heading: camera.heading, pitch: camera.pitch)
  }

  /// One step of the zoom to the truck. False when the map is there.
  func glide(at now: Double) -> Bool {
    guard let followed, let current = glide else { return false }
    let began = current.began ?? now
    glide?.began = began
    glide?.seconds = now - began
    if now - began >= Glide.seconds {
      endGlide()
      goToTruck(followed.truck, followed.heading)
      return false
    }
    showGlide()
    return true
  }

  private func showGlide() {
    guard let followed, let glide else { return }
    asUncovered {
      // MapKit puts a region between the margins, not the edges.
      let room = bounds.inset(by: layoutMargins)
      let step = glide.way.step(
        to: region(following: followed.truck, followed.heading), turned: followed.heading,
        after: glide.seconds, width: room.width, middle: room.midY)
      setRegion(step.region, animated: false)
      turned = step.heading
      // A region always comes with the north at the top.
      if step.heading != 0 || step.pitch != 0, let camera = camera.copy() as? MKMapCamera {
        camera.heading = step.heading.truncatingRemainder(dividingBy: 360)
        camera.pitch = step.pitch
        setCamera(camera, animated: false)
      }
    }
    pointTruck()
  }

  private func endGlide() {
    glide?.clock.cancel()
    glide = nil
  }

  // MARK: - MKMapViewDelegate

  func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
    guard let line = overlay as? RouteLine else { return MKOverlayRenderer(overlay: overlay) }
    let renderer = MKPolylineRenderer(polyline: line)
    let cyan = UIColor(Theme.colors.cyan)
    renderer.lineCap = .round
    renderer.lineJoin = .round
    switch line.style {
    case .planned:
      renderer.strokeColor = cyan
      renderer.lineWidth = 4
      renderer.lineDashPattern = [10, 8]
    case .glow:
      renderer.strokeColor = cyan.withAlphaComponent(0.3)
      renderer.lineWidth = 14
    case .sharp:
      renderer.strokeColor = cyan
      renderer.lineWidth = 5
    }
    return renderer
  }

  func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
    let view = MarkerView(annotation: annotation, reuseIdentifier: nil)
    // With equal priorities MapKit chooses the order itself; the original has the pins
    // over the truck.
    if let pin = annotation as? PinAnnotation {
      dress(view, pin.pin.look)
      view.canShowCallout = true
      view.accessibilityLabel = pin.pin.name
      view.zPriority = MKAnnotationViewZPriority(rawValue: 1)
    } else if annotation is TruckAnnotation {
      dress(view)
      view.isEnabled = false
      view.isAccessibilityElement = false
      view.zPriority = .min
    } else {
      return nil
    }
    return view
  }
}

/// Shows the map without its edge. MapKit only starts on a piece of the map when it comes into
/// the view, and until it is drawn it is dark: at the speed of a simulated drive that shows. So
/// the map is larger than what is seen of it.
final class MapWithEdge: UIView {
  /// On every side. A simulated drive takes a third of a second over it.
  static let edge: CGFloat = 100

  let map: TruckMapView
  /// How much of it lies under the panel or the drive bar, from below. Apple's logo, which
  /// must stay in sight, comes above that.
  var covered: CGFloat = 0 { didSet { if covered != oldValue { setMargins() } } }

  init(_ map: TruckMapView) {
    self.map = map
    super.init(frame: .zero)
    clipsToBounds = true
    map.insetsLayoutMarginsFromSafeArea = false
    addSubview(map)
  }

  required init?(coder: NSCoder) { nil }

  override func safeAreaInsetsDidChange() {
    super.safeAreaInsetsDidChange()
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    guard !bounds.isEmpty else { return }
    setMargins()
    map.frame = bounds.insetBy(dx: -Self.edge, dy: -Self.edge)
  }

  /// MapKit keeps to the margins with all it does: where it puts a region, its logo. What is
  /// on the screen stays where it is when they change. A map has the safe area as its margins,
  /// without the 8 points of other views.
  private func setMargins() {
    let room = safeAreaInsets
    map.covered = max(covered - room.bottom, 0)
    map.layoutMargins = UIEdgeInsets(
      top: room.top + Self.edge, left: room.left + Self.edge,
      bottom: room.bottom + map.covered + Self.edge, right: room.right + Self.edge)
  }
}

/// The map in SwiftUI.
struct MapCanvas: UIViewRepresentable {
  let model: MapModel
  /// The truck as drawn from the 3D model, or nil for the layered picture.
  let truck: TruckPictures?
  let cabColor: Color

  func makeUIView(context: Context) -> MapWithEdge {
    MapWithEdge(TruckMapView())
  }

  func updateUIView(_ view: MapWithEdge, context: Context) {
    // First: a move goes by what is covered.
    view.covered = model.covered
    view.map.show(
      MapLayers(model), truck: truck, cabColor: cabColor,
      textSize: context.environment.dynamicTypeSize,
      displayScale: context.environment.displayScale)
    view.map.move(model.camera, number: model.cameraMoves)
  }
}
