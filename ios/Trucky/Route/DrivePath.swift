import Foundation

/// For testing without actually driving: the truck drives along the route by itself.
enum Simulation {
  static let speedKmh = 80.0
  /// 30 times real life: a real minute is 30 minutes of driving.
  static let speedUp = 30.0
  /// The longest step in seconds. After a hitch or a pause of the app the truck goes on from
  /// where it was and does not jump ahead.
  static let longestStep = 0.1

  static func km(in seconds: Double) -> Double { speedKmh * speedUp * seconds / 3600 }
}

/// The line of a route, to find where the truck is after some kilometers.
struct DrivePath: Sendable {
  let path: [Coordinate]
  /// For each point of the path: how far from the start it is.
  private let kmAt: [Double]

  var totalKm: Double { kmAt.last ?? 0 }

  init(_ path: [Coordinate]) {
    self.path = path
    var total = 0.0
    kmAt = path.indices.map { i in
      if i > 0 { total += distanceKm(path[i - 1], path[i]) }
      return total
    }
  }

  /// Before the start this is the first point, past the end the last one.
  func position(atKm km: Double) -> Coordinate {
    // A route always has points: this only keeps an empty one from crashing.
    guard let first = path.first, let last = path.last else {
      return Coordinate(latitude: 0, longitude: 0)
    }
    if km <= 0 { return first }
    if km >= totalKm { return last }

    // The piece of road we are on, then the spot between its two ends.
    var i = 1
    while kmAt[i] < km { i += 1 }
    let length = kmAt[i] - kmAt[i - 1]
    let fraction = length == 0 ? 0 : (km - kmAt[i - 1]) / length
    let a = path[i - 1]
    let b = path[i]
    return Coordinate(
      latitude: a.latitude + (b.latitude - a.latitude) * fraction,
      longitude: a.longitude + (b.longitude - a.longitude) * fraction)
  }
}
