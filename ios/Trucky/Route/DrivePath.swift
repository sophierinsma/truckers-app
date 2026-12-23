import Foundation

/// For testing without actually driving: the truck drives along the route by itself.
enum Simulation {
  static let speedKmh = 80.0
  /// 30 times real life: a real minute is 30 minutes of driving.
  static let speedUp = 30.0
  /// Seconds between two steps.
  static let tick = 0.2
  static let kmPerTick = speedKmh * speedUp * tick / 3600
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

/// The time left as the drive bar shows it: "1 h 15 min", "20 min".
/// The original writes this the same in every language.
func formatMinutes(_ minutes: Double) -> String {
  // In this order a value that is no number gives 0 too.
  let rounded = Int(max(0, minutes.rounded()))
  let hours = rounded / 60
  let rest = rounded % 60
  return hours > 0 ? "\(hours) h \(rest) min" : "\(rest) min"
}
