import Foundation

/// One position the phone found.
struct Fix: Equatable, Sendable {
  var coordinate: Coordinate
  /// In meters: the real place is about this near.
  var accuracy: Double
  /// Nil when the phone does not know it.
  var speedKmh: Double?
  /// Which way it moves, in degrees from the north; nil when it does not know, as when it stands.
  var course: Double?
  /// In seconds, on the clock of the refreshes of the screen.
  var time: Double
}

/// Follows the real phone along the route: how far the truck is, whether it left the route, and
/// where to draw it between two positions of the phone, which come once a second.
struct RouteTracker {
  /// What a position of the phone means for the drive.
  enum Event: Equatable { case onRoute, unsure, offRoute, arrived }

  /// Positions less sure than this say nothing.
  static let worstAccuracy = 50.0
  /// How far beside the route still counts as on it, in meters, besides the accuracy.
  private static let beside = 40.0
  /// So many positions in a row beside the route mean that the truck left it.
  private static let misses = 3
  /// This near to a stop, in a straight line, it counts as visited: parking is often beside the road.
  static let stopReach = 150.0
  /// Without a position for so long the truck stands still on the map.
  static let longestBlind = 3.0
  /// Faster than this the phone knows for sure that it moves, and which way.
  static let moving = 10.0

  private let path: DrivePath
  /// Where the stops and the end are, and how many of them the truck has visited.
  private let places: [Coordinate]
  private(set) var visited = 0
  /// How far along the route the last position was.
  private(set) var km = 0.0
  private(set) var lastFix: Fix?
  /// The last one on the route: from there the truck is drawn further.
  private var onRoad: Fix?
  private var missed = 0


  init(_ path: DrivePath, places: [Coordinate]) {
    self.path = path
    self.places = places
  }

  mutating func take(_ fix: Fix) -> Event {
    guard fix.accuracy >= 0, fix.accuracy <= Self.worstAccuracy else { return .unsure }
    lastFix = fix
    visit(fix)
    let moves = (fix.speedKmh ?? 0) >= Self.moving
    let reach = Self.beside + fix.accuracy
    guard let found = find(fix, heading: moves ? fix.course : nil, reach: reach) else {
      // The end can lie away from the road: on a parking lot, or behind a gate.
      if let end = places.last, visited >= places.count - 1, near(fix, end) { return .arrived }
      missed += 1
      return missed >= Self.misses ? .offRoute : .unsure
    }
    missed = 0
    km = found
    onRoad = fix
    // Past a stop is visited too, also without having been near it.
    while visited < min(path.stopKms.count, places.count) - 1, km > path.stopKms[visited] + 0.05 {
      visited += 1
    }
    return path.totalKm - km < 0.05 ? .arrived : .onRoute
  }

  /// How far along the route to draw the truck, a refresh of the screen after it was drawn at
  /// `shown`. It drives on at its speed and drifts softly to what the phone says, never backwards.
  func shownKm(after shown: Double, now: Double, for seconds: Double) -> Double {
    guard let onRoad else { return shown }
    let speed = (onRoad.speedKmh ?? 0) / 3600
    let age = max(0, now - onRoad.time)
    let target = km + speed * min(age, Self.longestBlind)
    // Far off, as after a tunnel: there at once.
    guard abs(target - shown) < 0.15 else { return target }
    let ahead = shown + (age < Self.longestBlind ? speed * seconds : 0)
    let next = ahead + (target - ahead) * (1 - exp(-seconds / 0.7))
    // Only a position near the end means that the truck is there.
    return max(shown, min(next, path.totalKm - 0.01))
  }

  /// First close to where the truck was: two parts of a route can lie on the same road.
  private func find(_ fix: Fix, heading: Double?, reach: Double) -> Double? {
    let close = path.nearest(
      to: fix.coordinate, from: max(0, km - 0.1), to: km + 1, heading: heading, near: km)
    if let close, close.meters <= reach { return close.km }
    let any = path.nearest(to: fix.coordinate, from: max(0, km - 0.1), heading: heading, near: km)
    if let any, any.meters <= reach { return any.km }
    return nil
  }

  private mutating func visit(_ fix: Fix) {
    while visited < places.count - 1, near(fix, places[visited]) { visited += 1 }
  }

  private func near(_ fix: Fix, _ place: Coordinate) -> Bool {
    distanceKm(fix.coordinate, place) * 1000 <= Self.stopReach
  }
}
