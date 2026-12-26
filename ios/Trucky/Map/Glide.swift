import MapKit

/// The zoom from the overview to the truck at the start of a drive. The truck is on its way
/// already, so where it ends and which way it points may change.
struct Glide {
  static let seconds = 1.0

  /// What is on the screen when it begins: this place at this height, how much map lies under
  /// one point, and how the driver has turned and tilted it.
  let place: MKMapPoint
  let y: CGFloat
  let scale: Double
  let heading: Double
  let pitch: Double

  init(place: MKMapPoint, y: CGFloat, scale: Double, heading: Double = 0, pitch: Double = 0) {
    self.place = place
    self.y = y
    self.scale = scale
    self.heading = heading
    self.pitch = pitch
  }

  /// The place that is at another height on the screen when it begins.
  private func place(at other: CGFloat) -> MKMapPoint {
    let down = (other - y) * scale
    let turned = heading * .pi / 180
    return MKMapPoint(x: place.x - down * sin(turned), y: place.y + down * cos(turned))
  }

  struct Step {
    var region: MKCoordinateRegion
    var heading: Double
    var pitch: Double
  }

  /// The map gives a region `width` and puts its middle at the height `middle`. Both are
  /// those of now: the map grows when the tab bar goes, just after the start. `turned`: the
  /// heading it ends with.
  func step(
    to end: MKCoordinateRegion, turned: Double, after seconds: Double, width: CGFloat,
    middle: CGFloat
  ) -> Step {
    let t = min(max(seconds / Self.seconds, 0), 1)
    let eased = t * t * (3 - 2 * t)
    let from = place(at: middle).coordinate
    let start = scale * width / MKMapSize.world.width * 360
    // The same share closer in every moment: that looks like one steady movement.
    let across = start * pow(end.span.longitudeDelta / start, eased)
    // What is ahead moves to the middle as fast as the map comes closer.
    let zoom = start - end.span.longitudeDelta
    let left =
      abs(zoom) < end.span.longitudeDelta * 0.01
      ? 1 - eased : (across - end.span.longitudeDelta) / zoom
    // Less high than it could be, so that at the start only the width decides how far away
    // the map is.
    let high = across * end.span.latitudeDelta / end.span.longitudeDelta * pow(0.5, 1 - eased)
    return Step(
      region: MKCoordinateRegion(
        center: CLLocationCoordinate2D(
          latitude: end.center.latitude + (from.latitude - end.center.latitude) * left,
          longitude: end.center.longitude + (from.longitude - end.center.longitude) * left),
        span: MKCoordinateSpan(latitudeDelta: high, longitudeDelta: across)),
      heading: heading + shortestTurn(from: heading, to: turned) * eased,
      pitch: pitch * (1 - eased))
  }
}
