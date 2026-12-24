// The colors you can pick in the garage (previewData.ts). Choices are saved by name.

/// A paint for the cab. Its name stays English in every language.
struct Paint: Identifiable {
  let id: String
  let name: String
  let color: UInt32
  let metallic: Bool

  static let all: [Paint] = [
    Paint(id: "azure-stripe", name: "Azure Stripe", color: 0x2f6bff, metallic: true),
    Paint(id: "arctic-white", name: "Arctic White", color: 0xe6e8f0, metallic: false),
    Paint(id: "racing-red", name: "Racing Red", color: 0xd6334a, metallic: false),
    Paint(id: "sunset-orange", name: "Sunset Orange", color: 0xfb8c35, metallic: false),
    Paint(id: "neon-violet", name: "Neon Violet", color: 0x9a61fd, metallic: true),
    Paint(id: "midnight-black", name: "Midnight Black", color: 0x1f2430, metallic: false),
    Paint(id: "forest-green", name: "Forest Green", color: 0x2e8b57, metallic: false),
    Paint(id: "sunflower", name: "Sunflower", color: 0xf5c518, metallic: false),
    Paint(id: "sky-blue", name: "Sky Blue", color: 0x5ab8ff, metallic: false),
    Paint(id: "lagoon-teal", name: "Lagoon Teal", color: 0x14b8a6, metallic: false),
    Paint(id: "chrome-silver", name: "Chrome Silver", color: 0xaeb6c2, metallic: true),
    Paint(id: "gold-rush", name: "Gold Rush", color: 0xd4a84a, metallic: true),
    Paint(id: "ruby-red", name: "Ruby Red", color: 0xc4102e, metallic: true),
    Paint(id: "emerald", name: "Emerald", color: 0x12a05c, metallic: true),
    Paint(id: "copper", name: "Copper", color: 0xc46a3a, metallic: true),
    Paint(id: "midnight-blue", name: "Midnight Blue", color: 0x23389a, metallic: true),
    Paint(id: "gunmetal", name: "Gunmetal", color: 0x5a6372, metallic: true),
    Paint(id: "rose-gold", name: "Rose Gold", color: 0xe3a08e, metallic: true),
    Paint(id: "lime-flash", name: "Lime Flash", color: 0x8fd400, metallic: true),
    Paint(id: "pearl-white", name: "Pearl White", color: 0xf2efe6, metallic: true),
  ]

  /// The paint with this name, or the first one.
  static func named(_ id: String) -> Paint {
    all.first { $0.id == id } ?? all[0]
  }
}

/// The color of the livery pattern.
enum PatternColor: String, Codable, CaseIterable {
  case pink, cyan, amber, white, black

  var color: UInt32 {
    switch self {
    case .pink: 0xff2a6d
    case .cyan: 0x33e3fc
    case .amber: 0xf5b54a
    case .white: 0xffffff
    case .black: 0x111827
    }
  }
}

/// The color of the headlights.
enum LightColor: String, Codable, CaseIterable {
  case warm, cold, white, blue

  var color: UInt32 {
    switch self {
    case .warm: 0xffc985
    case .cold: 0xcfe6ff
    case .white: 0xffffff
    case .blue: 0x5f9bff
    }
  }
}
