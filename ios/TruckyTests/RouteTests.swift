import Testing
@testable import Trucky

// The expected values come from the original (src/route), run with Node.

private func point(_ latitude: Double, _ longitude: Double) -> Coordinate {
  Coordinate(latitude: latitude, longitude: longitude)
}

private func isClose(_ a: Coordinate, _ b: Coordinate) -> Bool {
  abs(a.latitude - b.latitude) < 1e-9 && abs(a.longitude - b.longitude) < 1e-9
}

@Test func distanceAsTheOriginal() {
  let amsterdam = point(52.3676, 4.9041)
  let utrecht = point(52.0907, 5.1214)
  #expect(abs(distanceKm(amsterdam, utrecht) - 34.16205836227199) < 0.001)
  #expect(distanceKm(amsterdam, amsterdam) == 0)
}

@Test func breaksGetNoStopNumber() {
  let places = [Place.Kind.stop, .rest, .stop].enumerated().map { index, kind in
    Place(id: "\(index)", name: "", coordinate: point(52, 5), kind: kind)
  }
  #expect(stopNumbers(places) == [1, nil, 2])
  #expect(stopNumbers([]).isEmpty)
}

@Test(arguments: [
  ("amaliastraat 5, bolsward", "Amaliastraat 5, Bolsward"),
  ("LAAN VAN MEERDERVOORT", "Laan van Meerdervoort"),
  // A small word keeps its capital at the start.
  ("van dam", "Van Dam"),
  // And right after a comma.
  ("straat 1, den haag", "Straat 1, Den Haag"),
  ("a, ésta", "A, Ésta"),
  // Spaces stay as typed.
  (" van  dam ", " van  Dam "),
  ("", ""),
]) func capitalsAsTheOriginal(typed: String, fixed: String) {
  #expect(fixCapitals(typed) == fixed)
}

@Test(arguments: [
  (75, "1 h 15 min"),
  (20, "20 min"),
  (60, "1 h 0 min"),
  (59.5, "1 h 0 min"),
  (0.4, "0 min"),
  (-3, "0 min"),
] as [(Double, String)]) func minutesAsTheOriginal(minutes: Double, text: String) {
  #expect(formatMinutes(minutes) == text)
}

// North, a stop at the same spot twice, then east.
private let corner = [point(52, 5), point(52.1, 5), point(52.1, 5), point(52.1, 5.2)]
private let firstPiece = 11.11949266445603
private let wholeCorner = 24.780567898701108

@Test func pathLength() {
  let path = DrivePath(corner)
  #expect(path.path == corner)
  #expect(abs(path.totalKm - wholeCorner) < 1e-9)
}

@Test(arguments: [
  (-1, point(52, 5)),
  (0, point(52, 5)),
  (firstPiece / 2, point(52.05, 5)),
  (firstPiece, point(52.1, 5)),
  ((firstPiece + wholeCorner) / 2, point(52.1, 5.1)),
  (wholeCorner, point(52.1, 5.2)),
  (wholeCorner + 5, point(52.1, 5.2)),
] as [(Double, Coordinate)]) func positionOnThePath(km: Double, expected: Coordinate) {
  #expect(isClose(DrivePath(corner).position(atKm: km), expected))
}

// A piece of no length at the start must not divide by zero.
@Test func twoEqualPoints() {
  let path = DrivePath([point(52, 5), point(52, 5), point(52.1, 5)])
  #expect(isClose(path.position(atKm: 1e-9), point(52, 5)))
  #expect(abs(path.totalKm - firstPiece) < 1e-9)
  let still = DrivePath([point(52, 5), point(52, 5)])
  #expect(still.totalKm == 0)
  #expect(still.position(atKm: 1) == point(52, 5))
}

@Test(arguments: [-1, 0, 1] as [Double]) func pathOfOnePoint(km: Double) {
  let path = DrivePath([point(52, 5)])
  #expect(path.totalKm == 0)
  #expect(path.position(atKm: km) == point(52, 5))
}

// The original would crash here. A route always has points, so any place will do.
@Test func pathWithoutPoints() {
  let path = DrivePath([])
  #expect(path.totalKm == 0)
  #expect(path.position(atKm: 1) == point(0, 0))
}

// 80 km/h, played 30 times as fast, a step every 0.2 seconds.
@Test func simulatedDrive() {
  #expect(Simulation.speedKmh == 80)
  #expect(Simulation.speedUp == 30)
  #expect(Simulation.tick == 0.2)
  #expect(abs(Simulation.kmPerTick - 0.1333) < 0.0001)
}
