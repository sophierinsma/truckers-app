import Foundation

/// The road of a drive: what there is after some kilometers.
struct DrivePath: Sendable {
  let route: Route
  var path: [Coordinate] { route.path }
  /// For each point of the path: how far from the start it is.
  let kmAt: [Double]

  var totalKm: Double { kmAt.last ?? 0 }
  /// How far from the start each planned place is, if that is known.
  let stopKms: [Double]

  init(_ route: Route) {
    self.route = route
    var total = 0.0
    let path = route.path
    let kms = path.indices.map { i in
      if i > 0 { total += distanceKm(path[i - 1], path[i]) }
      return total
    }
    kmAt = kms
    stopKms = route.legEnds.filter(kms.indices.contains).map { kms[$0] }
  }

  init(_ path: [Coordinate]) {
    self.init(Route(path: path, distanceKm: 0, durationMin: 0, forTrucks: false))
  }

  /// The number of the piece of road that is this far from the start; piece 0 is between the points
  /// 0 and 1. Nil for a path without pieces.
  private func piece(atKm km: Double) -> Int? {
    guard kmAt.count > 1 else { return nil }
    // The first point that is at least this far.
    var (low, high) = (1, kmAt.count - 1)
    while low < high {
      let middle = (low + high) / 2
      if kmAt[middle] < km { low = middle + 1 } else { high = middle }
    }
    return low - 1
  }

  /// Before the start this is the first point, past the end the last one.
  func position(atKm km: Double) -> Coordinate {
    // A route always has points: this only keeps an empty one from crashing.
    guard let first = path.first, let last = path.last else {
      return Coordinate(latitude: 0, longitude: 0)
    }
    if km <= 0 { return first }
    guard km < totalKm, let i = piece(atKm: km) else { return last }

    let length = kmAt[i + 1] - kmAt[i]
    return path[i].toward(path[i + 1], length == 0 ? 0 : (km - kmAt[i]) / length)
  }

  /// How far before and past the truck the road decides which way it points.
  private static let reach = 0.015

  /// Which way the road goes, in degrees from the north. In a corner it turns along bit by bit.
  func heading(atKm km: Double) -> Double {
    let at = min(max(km, 0), totalKm)
    // Turning back on the same road puts both ends on one spot: then the way it goes on.
    return position(atKm: at - Self.reach).heading(to: position(atKm: at + Self.reach))
      ?? position(atKm: at).heading(to: position(atKm: at + Self.reach))
      ?? position(atKm: at - Self.reach).heading(to: position(atKm: at)) ?? 0
  }

  /// How fast a truck may drive here, or nil when that is not known.
  func limit(atKm km: Double) -> Double? {
    guard let i = piece(atKm: km), route.limits.indices.contains(i) else { return nil }
    return route.limits[i]
  }

  /// What the driver has to do next, and how far it is. A roundabout stays until you have left it,
  /// and arriving at the end stays.
  func next(atKm km: Double) -> (maneuver: Maneuver, km: Double)? {
    guard
      let next = route.maneuvers.first(where: { kmAt[$0.end] > km }) ?? route.maneuvers.last
    else { return nil }
    return (next, max(0, kmAt[next.at] - km))
  }

  /// Which way a maneuver goes, in degrees to the right. That of a roundabout is measured on the
  /// road: from the way in to the way out.
  func turn(of maneuver: Maneuver) -> Double {
    switch maneuver.kind {
    case .turn(let degrees): return degrees
    case .arrive: return 0
    case .roundabout:
      let before = kmAt[maneuver.at], after = kmAt[maneuver.end]
      let way = position(atKm: before - 0.03).heading(to: position(atKm: before))
      let out = position(atKm: after).heading(to: position(atKm: after + 0.03))
      guard let way, let out else { return 0 }
      return shortestTurn(from: way, to: out)
    }
  }

  /// The place on the road nearest to a spot, between two distances from the start. `heading`: only
  /// pieces that do not go the opposite way. `near`: when more pieces are about as near, as on a
  /// road that is driven twice, the one closest to this distance from the start.
  func nearest(
    to spot: Coordinate, from: Double = 0, to: Double = .infinity, heading: Double? = nil,
    near: Double? = nil
  ) -> (km: Double, meters: Double)? {
    guard let first = piece(atKm: from), let last = piece(atKm: to) else { return nil }
    let wide = cos(spot.latitude * .pi / 180)
    var best: (km: Double, meters: Double)?
    var lowest = Double.infinity
    for i in first...last {
      let (a, b) = (path[i], path[i + 1])
      // On a flat map around the spot, in degrees of latitude.
      let (ax, ay) = ((a.longitude - spot.longitude) * wide, a.latitude - spot.latitude)
      let (dx, dy) = ((b.longitude - a.longitude) * wide, b.latitude - a.latitude)
      let length = dx * dx + dy * dy
      let share = length == 0 ? 0 : min(max(-(ax * dx + ay * dy) / length, 0), 1)
      let meters = hypot(ax + share * dx, ay + share * dy) * 111_195
      let km = kmAt[i] + share * (kmAt[i + 1] - kmAt[i])
      // A kilometer further along the road weighs as much as 5 meters beside it.
      let cost = meters + (near.map { abs(km - $0) * 5 } ?? 0)
      guard cost < lowest else { continue }
      if let heading, let way = a.heading(to: b), abs(shortestTurn(from: way, to: heading)) > 100 {
        continue
      }
      lowest = cost
      best = (km, meters)
    }
    return best
  }
}

extension Coordinate {
  /// The spot at this share of the way to another one.
  func toward(_ other: Coordinate, _ share: Double) -> Coordinate {
    Coordinate(
      latitude: latitude + (other.latitude - latitude) * share,
      longitude: longitude + (other.longitude - longitude) * share)
  }

  /// Which way another spot is, in degrees from the north; nil when it is this one.
  func heading(to other: Coordinate) -> Double? {
    let north = other.latitude - latitude
    let east = (other.longitude - longitude) * cos((latitude + other.latitude) / 2 * .pi / 180)
    // Less than a centimeter says nothing about the way.
    guard hypot(north, east) > 1e-7 else { return nil }
    let degrees = atan2(east, north) * 180 / .pi
    return degrees < 0 ? degrees + 360 : degrees
  }
}

/// How far to turn from one heading to another the short way, in degrees to the right: from -180
/// to 180.
func shortestTurn(from: Double, to: Double) -> Double {
  let turn = (to - from).truncatingRemainder(dividingBy: 360)
  return turn > 180 ? turn - 360 : turn <= -180 ? turn + 360 : turn
}
