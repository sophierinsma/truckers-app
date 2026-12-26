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
  /// How far from the start each bend is.
  private let bends: [Double]
  /// What the truck's own speedometer says.
  private(set) var speed: Double

  init(_ path: DrivePath) {
    self.path = path
    // Every turn, and every corner of the road that is sharp enough to swing the map around.
    let turns = path.route.maneuvers.filter { $0.kind != .turn(0) }
      .flatMap { [path.kmAt[$0.at], path.kmAt[$0.end]] }
    let corners = path.kmAt.filter { km in
      let before = path.heading(atKm: km - 0.03), after = path.heading(atKm: km + 0.03)
      return abs(shortestTurn(from: before, to: after)) > 30
    }
    bends = (turns + corners).sorted()
    speed = min(path.limit(atKm: 0) ?? Self.speedKmh, Self.speedKmh)
  }

  /// How many times faster than real life it goes: slower from well before a bend to just after it.
  func speedUp(atKm km: Double) -> Double {
    let next = bends.first { $0 >= km }.map { ($0 - km - 0.15) / 1.35 } ?? 1
    let last = bends.last { $0 <= km }.map { (km - $0 - 0.05) / 0.75 } ?? 1
    let share = min(max(min(next, last), 0), 1)
    return Self.speedUpInBends + (Self.speedUp - Self.speedUpInBends) * share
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
