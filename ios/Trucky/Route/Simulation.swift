import Foundation

/// For testing without actually driving: the truck drives along the route by itself.
struct Simulation: Sendable {
  /// The truck drives as fast as it may, but not faster than this.
  static let speedKmh = 80.0
  /// 30 times real life: a real minute is 30 minutes of driving.
  static let speedUp = 30.0
  /// Around a bend: there the map turns, and the directions change.
  static let speedUpInBends = 5.0
  /// The longest step in seconds. After a hitch or a pause of the app the truck goes on from
  /// where it was and does not jump ahead.
  static let longestStep = 0.1

  /// How far it drives in this time where nothing slows it down.
  static func km(in seconds: Double) -> Double { speedKmh * speedUp * seconds / 3600 }

  private let path: DrivePath
  /// How many times faster than real life it goes at each stretch of the road.
  private let speedUps: [Double]
  /// The length of a stretch, in km.
  private static let stretch = 0.025
  /// What the truck's own speedometer says.
  private(set) var speed: Double

  init(_ path: DrivePath) {
    self.path = path
    var fast = (0...Int(path.totalKm / Self.stretch)).map { index in
      // How sharp the road bends decides how fast the map would turn: at most 60 degrees a second.
      let km = Double(index) * Self.stretch
      let bend = abs(
        shortestTurn(from: path.heading(atKm: km - 0.03), to: path.heading(atKm: km + 0.03)))
      let turning = bend / 60 * Self.speedKmh / 3.6
      return min(max(60 / max(turning, 0.1), Self.speedUpInBends), Self.speedUp)
    }
    // Every turn takes a while to read, from well before it to just after it.
    for turn in path.route.maneuvers where turn.kind != .turn(0) {
      let from = Int((path.kmAt[turn.at] - 0.15) / Self.stretch)
      let to = Int((path.kmAt[turn.end] + 0.05) / Self.stretch)
      for index in max(from, 0)...max(min(to, fast.count - 1), 0) { fast[index] = Self.speedUpInBends }
    }
    // It slows down in 1.35 km, and is fast again after 750 m.
    let range = Self.speedUp - Self.speedUpInBends
    for index in fast.indices.dropLast().reversed() {
      fast[index] = min(fast[index], fast[index + 1] + range * Self.stretch / 1.35)
    }
    for index in fast.indices.dropFirst() {
      fast[index] = min(fast[index], fast[index - 1] + range * Self.stretch / 0.75)
    }
    speedUps = fast
    speed = min(path.limit(atKm: 0) ?? Self.speedKmh, Self.speedKmh)
  }

  /// How many times faster than real life it goes.
  func speedUp(atKm km: Double) -> Double {
    let at = min(max(km / Self.stretch, 0), Double(speedUps.count - 1))
    let (one, share) = (Int(at), at - at.rounded(.down))
    return speedUps[one] + (speedUps[min(one + 1, speedUps.count - 1)] - speedUps[one]) * share
  }

  /// Where the truck is after so many seconds more.
  mutating func drive(from km: Double, for seconds: Double) -> Double {
    func allowed(_ km: Double) -> Double { min(path.limit(atKm: km) ?? Self.speedKmh, Self.speedKmh) }
    // It slows down before a lower limit, and is never too fast.
    let wanted = min(allowed(km), allowed(km + 0.1))
    speed += (wanted - speed) * (1 - exp(-seconds / 0.3))
    speed = min(speed, allowed(km))
    return km + speed * speedUp(atKm: km) * seconds / 3600
  }
}
