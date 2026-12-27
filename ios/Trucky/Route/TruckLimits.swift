/// How fast a truck of 40 tonnes with a trailer may drive. The route server only knows the signs
/// along the road, which are for cars.
enum TruckLimits {
  /// On a motorway and on other roads outside towns, in km/h, by the two letters of the country.
  /// From DHL Freight ("Truck speed limits in Europe", 2024) and the list of legal limits of
  /// OpenStreetMap (westnordost/osm-legal-default-speeds); where they differ the lowest, but for
  /// Belgian motorways the 90 of the law. The limiter in European trucks stops at 90 too.
  private static let countries: [String: (motorway: Double, other: Double)] = [
    "AL": (80, 60), "AT": (80, 70), "BA": (70, 70), "BE": (90, 60), "BG": (90, 70),
    "CH": (80, 80), "CY": (80, 64), "CZ": (80, 80), "DE": (80, 60), "DK": (80, 80),
    "EE": (90, 70), "ES": (90, 70), "FI": (80, 60), "FR": (90, 80), "GB": (80, 64),
    "GR": (70, 70), "HR": (80, 70), "HU": (80, 70), "IE": (80, 80), "IT": (80, 70),
    "LI": (80, 80), "LT": (90, 70), "LU": (75, 75), "LV": (80, 70), "MD": (70, 70),
    "ME": (80, 60), "MK": (70, 70), "MT": (50, 50), "NL": (80, 80), "NO": (80, 80),
    "PL": (80, 70), "PT": (70, 70), "RO": (80, 60), "RS": (80, 70), "SE": (80, 80),
    "SI": (70, 70), "SK": (80, 80), "TR": (75, 70), "UA": (80, 80),
  ]
  private static let unknown = (motorway: 80.0, other: 80.0)

  /// Our map has no country for the Netherlands, Norway, Slovakia, Spain and the United Kingdom. The
  /// unknown limit is right for the first three; the others are far enough from them to tell.
  private static func country(at place: Coordinate) -> String? {
    if place.latitude < 43.9, place.longitude < 4.4 { return "ES" }
    if place.latitude > 49.8, place.longitude < 1.8 { return "GB" }
    return nil
  }

  /// What a truck may drive where the sign says this. `sign` is infinite where cars have no limit.
  static func limit(
    sign: Double, country: String?, motorway: Bool, at place: Coordinate? = nil
  ) -> Double {
    let truck = (country ?? place.flatMap(Self.country)).flatMap { countries[$0] } ?? unknown
    return min(sign, motorway ? truck.motorway : truck.other)
  }
}
