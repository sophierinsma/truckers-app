/// A position on the map without a name.
struct Coordinate: Equatable, Sendable {
  var latitude: Double
  var longitude: Double
}

/// A point of the route, such as a customer or a truck stop café.
struct Place: Identifiable, Equatable, Sendable {
  /// A rest is a planned break between customers (`kind: 'break'` in the original).
  enum Kind { case stop, rest }

  var id: String
  var name: String
  var coordinate: Coordinate
  var kind: Kind
  /// The driver knows that there is room to turn at the end of this dead end.
  var intoDeadEnd = false
}

/// The number each customer stop gets in the route (1, 2, 3…), in the order of `stops`.
/// Breaks get none.
func stopNumbers(_ stops: [Place]) -> [Int?] {
  var count = 0
  return stops.map { stop in
    if stop.kind == .rest { return nil }
    count += 1
    return count
  }
}
