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
  /// Standing this near to a place, in a straight line, the truck has reached it: parking is often
  /// beside the road.
  private static let parkingReach = 150.0
  /// But only when it is not further than this by road, in km.
  private static let nearByRoad = 0.5
  /// On the road itself a place is reached this far before it, in km.
  private static let there = 0.05
  /// Without a position for so long the truck stands still on the map.
  static let longestBlind = 3.0
  /// From this speed the phone knows for sure that it moves, and which way. In km/h.
  static let moving = 10.0

  private let path: DrivePath
  /// The stops and the end, where they are along the route, and how many the truck has reached.
  private let places: [Coordinate]
  private let placeKms: [Double]
  private(set) var visited = 0
  /// How far along the route the last position was.
  private(set) var km = 0.0
  private(set) var lastFix: Fix?
  /// The last way it moved for sure: at a standstill the phone does not know it.
  private(set) var course: Double?
  /// The last one on the route: from there the truck is drawn further.
  private var onRoad: Fix?
  /// When the drive along this route began.
  private var begin: Double?
  private var missed = 0

  /// `since`: when the truck was at the start of the route, if that is a while ago.
  init(_ path: DrivePath, places: [Coordinate], since: Double? = nil) {
    self.path = path
    self.places = places
    begin = since
    if path.stopKms.count == places.count {
      placeKms = path.stopKms
    } else {
      // Without directions: where the route comes nearest, one after the other.
      var from = 0.0
      placeKms = places.indices.map { index in
        guard index < places.count - 1 else { return path.totalKm }
        from = path.nearest(to: places[index], from: from)?.km ?? from
        return from
      }
    }
  }

  mutating func take(_ fix: Fix) -> Event {
    guard fix.accuracy >= 0, fix.accuracy <= Self.worstAccuracy else { return .unsure }
    // The phone can give the same position twice, or an older one again.
    if let lastFix, fix.time <= lastFix.time { return .unsure }
    if Self.moves(fix), let way = fix.course { course = way }
    let found = find(fix)
    lastFix = fix
    if let found {
      missed = 0
      km = found
      onRoad = fix
    } else {
      missed += 1
    }
    while visited < places.count - 1, hasReached(visited, fix, onRoute: found != nil) {
      visited += 1
    }
    if visited == places.count - 1, hasReached(visited, fix, onRoute: found != nil) {
      return .arrived
    }
    if found != nil { return .onRoute }
    return missed >= Self.misses ? .offRoute : .unsure
  }

  static func moves(_ fix: Fix) -> Bool { (fix.speedKmh ?? 0) >= moving }

  private func hasReached(_ index: Int, _ fix: Fix, onRoute: Bool) -> Bool {
    let left = placeKms[index] - km
    if onRoute, left < Self.there { return true }
    // Passing by is not a visit. And the end only counts when it is sure that the truck is
    // parked beside the route: nothing follows it any more after that.
    guard !Self.moves(fix), left < Self.nearByRoad else { return false }
    guard index < places.count - 1 || missed >= Self.misses else { return false }
    return distanceKm(fix.coordinate, places[index]) * 1000 <= Self.parkingReach
  }

  /// Where on the route the truck is. Only as far as it can have driven since it was on the route
  /// last, because a route can cross itself or come back over the same road. And not past a stop
  /// it still has to go to.
  private mutating func find(_ fix: Fix) -> Double? {
    let begin = begin ?? fix.time
    self.begin = begin
    let speed = max(fix.speedKmh ?? 100, lastFix?.speedKmh ?? 0) + 20
    let driven = speed * max(0, fix.time - (onRoad?.time ?? begin)) / 3600
    let far = km + (onRoad == nil ? 0.3 : 0.1) + driven
    let next = visited < placeKms.count ? placeKms[visited] : path.totalKm
    let found = path.nearest(
      to: fix.coordinate, from: max(0, km - 0.1), to: max(km, min(far, next)), heading: course,
      near: km)
    guard let found, found.meters <= Self.beside + fix.accuracy else { return nil }
    return found.km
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
    // Only a position near the end means that the truck is there.
    let next = min(ahead + (target - ahead) * (1 - exp(-seconds / 0.7)), path.totalKm - 0.01)
    // Less than a millimeter: it stands, and nothing has to be drawn again.
    return next - shown < 1e-6 ? shown : next
  }
}
