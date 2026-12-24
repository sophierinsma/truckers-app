/// What you chose in the garage, as it is saved.
struct GarageChoices: Codable, Equatable {
  /// The name of a paint in `Paint.all`.
  var paint: String
  var livery: TruckLook.Livery
  var patternColor: PatternColor
  var accessories: Set<TruckLook.Accessory>
  /// nil: the lights are off.
  var light: LightColor?
  var rims: TruckLook.Rims
  var tires: TruckLook.Tires

  static let standard = GarageChoices(
    paint: Paint.all[0].id, livery: .none, patternColor: .pink, accessories: [], light: .warm,
    rims: .steel, tires: .standard)

  /// The choices with every name turned into a color.
  var look: TruckLook {
    let paint = Paint.named(paint)
    return TruckLook(
      cab: paint.color, metallic: paint.metallic, livery: livery, liveryColor: patternColor.color,
      accessories: accessories, lights: light?.color, rims: rims, tires: tires)
  }
}

extension GarageChoices {
  private enum CodingKeys: String, CodingKey {
    case paint, livery, patternColor, accessories, light, rims, tires
  }

  /// A field that is missing or can't be read gets its standard, the others stay.
  init(from decoder: any Decoder) throws {
    let stored = try decoder.container(keyedBy: CodingKeys.self)
    func read<Value: Decodable>(_ key: CodingKeys) -> Value? {
      try? stored.decode(Value.self, forKey: key)
    }
    self = .standard
    if let name: String = read(.paint), Paint.all.contains(where: { $0.id == name }) {
      paint = name
    }
    livery = read(.livery) ?? livery
    patternColor = read(.patternColor) ?? patternColor
    if let names: [String] = read(.accessories) {
      accessories = Set(names.compactMap(TruckLook.Accessory.init))
    }
    // Lights off is stored as null, which is not the same as nothing stored.
    let off = stored.contains(.light) && (try? stored.decodeNil(forKey: .light)) == true
    light = off ? nil : read(.light) ?? light
    rims = read(.rims) ?? rims
    tires = read(.tires) ?? tires
  }

  func encode(to encoder: any Encoder) throws {
    var stored = encoder.container(keyedBy: CodingKeys.self)
    try stored.encode(paint, forKey: .paint)
    try stored.encode(livery, forKey: .livery)
    try stored.encode(patternColor, forKey: .patternColor)
    try stored.encode(
      TruckLook.Accessory.allCases.filter(accessories.contains), forKey: .accessories)
    // Also when it is nil: written as null.
    try stored.encode(light, forKey: .light)
    try stored.encode(rims, forKey: .rims)
    try stored.encode(tires, forKey: .tires)
  }
}
