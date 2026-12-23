import Foundation

private let earthRadiusKm = 6371.0

private func radians(_ degrees: Double) -> Double {
  degrees * .pi / 180
}

/// The distance in km as the crow flies (haversine: the earth is round).
func distanceKm(_ a: Coordinate, _ b: Coordinate) -> Double {
  let dLat = radians(b.latitude - a.latitude)
  let dLon = radians(b.longitude - a.longitude)
  let h =
    pow(sin(dLat / 2), 2)
    + cos(radians(a.latitude)) * cos(radians(b.latitude)) * pow(sin(dLon / 2), 2)
  return 2 * earthRadiusKm * asin(sqrt(h))
}
