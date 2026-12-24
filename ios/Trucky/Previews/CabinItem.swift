/// The things in your cabin you will be able to change.
enum CabinItem: CaseIterable {
  case seat, dashboard, bedding, lights, plushies, flags

  var icon: Icon.Name {
    switch self {
    case .seat: .seatOutline
    case .dashboard: .speedometer
    case .bedding: .bedOutline
    case .lights: .lightbulbOnOutline
    case .plushies: .teddyBear
    case .flags: .flagVariantOutline
    }
  }

  var text: TextKey {
    switch self {
    case .seat: .seat
    case .dashboard: .dashboard
    case .bedding: .bedding
    case .lights: .lights
    case .plushies: .plushies
    case .flags: .flags
    }
  }
}

/// The item that is chosen. Nothing is at first, and a second tap keeps it.
struct CabinChoice {
  private(set) var item: CabinItem?

  mutating func tap(_ tapped: CabinItem) {
    item = tapped
  }
}
