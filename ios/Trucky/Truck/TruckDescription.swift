import Foundation
import RealityKit
import simd

/// Everything the code needs to know about one truck model. Another model means another
/// description, and no other changes. Positions are in truck space: y up, front at -z.
struct TruckDescription: Sendable {
  /// Where the model and accessory files are.
  var folder: URL?
  var file: String
  /// The accessories the truck has, each in a file of its name that hangs on "mount_<name>".
  var accessories: [TruckLook.Accessory] = []

  // Which parts of the model have which role. "*_Paint" means: every name ending in _Paint.
  var paint: [String]
  var fairing: [String] = []  // the cab's paint, without a pattern
  var rims: [String]
  var tires: [String]
  var lamps: [String]  // the headlights
  /// The color of headlights that are off. With it, those that are on take the color of the
  /// light. nil: they keep the color of the file, on and off.
  var headlightOffColor: UInt32?
  var auxiliary: [String] = []  // the lamps of the light bar
  var beacon: [String] = []
  var chrome: [String] = []

  // The size of the cab, for the patterns.
  var frontZ: Float
  var sideX: Float
  var roofY: Float

  var headlights: [SIMD3<Float>]
  /// Empty points in the model where the light bar and the beacon shine from.
  var barLamps: [String] = []
  var beaconLight: String?

  // The wheels, for the ring on the tires.
  var axleY: Float
  var axleZ: SIMD3<Float>
  /// Anything of the tires above this height is a spare wheel, without a ring.
  var spareAboveY: Float
  /// The inner and outer radius of the ring.
  var bands: [TruckLook.Tires: SIMD2<Float>]
  /// The ring is only on sides that face outward, further from the middle than this.
  /// nil: on every side.
  var ringOutsideFromX: Float?

  /// Where the stripes along the sides fade in, measured back from the front. The first
  /// number is where they start, the second where they are full.
  var sideStripeFromFront = SIMD2<Float>(-100, -100)
  /// The flames cover everything up to this far behind the front, also between two tongues.
  /// 0: they are the original's.
  var flamesFromFront: Float = 0

  static func has(_ names: [String], _ name: String) -> Bool {
    names.contains { $0.hasPrefix("*") ? name.hasSuffix($0.dropFirst()) : $0 == name }
  }

  /// The truck of the app. When its description can't be read, loading it fails.
  static let current: TruckDescription =
    Bundle.main.url(forResource: "kestrel", withExtension: "json")
    .flatMap { try? TruckDescription(json: $0) }
    ?? TruckDescription(
      file: "", paint: [], rims: [], tires: [], lamps: [], frontZ: 0, sideX: 0, roofY: 0,
      headlights: [], axleY: 0, axleZ: .zero, spareAboveY: 0, bands: [:])
}

extension TruckDescription {
  /// Kestrel: the numbers from its file, and next to it what the file does not say.
  init(json url: URL) throws {
    struct File: Decodable {
      var file: String
      var frontZ, sideX, roofY, axleY: Float
      var headlights: [SIMD3<Float>]
      var axleZ: SIMD3<Float>
      var bands: [String: SIMD2<Float>]
      var accessories: [TruckLook.Accessory]
    }
    let f = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
    var bands: [TruckLook.Tires: SIMD2<Float>] = [:]
    for tires in TruckLook.Tires.allCases {
      guard let band = f.bands[tires.rawValue] else {
        throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "no band for \(tires)"))
      }
      bands[tires] = band
    }
    self.init(
      folder: url.deletingLastPathComponent(), file: f.file, accessories: f.accessories,
      paint: ["*_Paint"], fairing: ["*_Fairing"], rims: ["*_Rim"], tires: ["*_Tyre"], lamps: ["*_Headlight"],
      headlightOffColor: 0x6b7787,
      auxiliary: ["*_Auxiliary"], beacon: ["*_Beacon"], chrome: ["*_Chrome"],
      frontZ: f.frontZ, sideX: f.sideX, roofY: f.roofY, headlights: f.headlights,
      barLamps: (0..<6).map { "bar_lamp_\($0)" }, beaconLight: "beacon_light",
      axleY: f.axleY, axleZ: f.axleZ, spareAboveY: 100, bands: bands,
      // The hubs: further in is the inner twin of a rear tire.
      ringOutsideFromX: 1.07,
      // The front corners of this cab end about 0.2 behind the front.
      sideStripeFromFront: [0.20, 0.40],
      // As far as the front corners, which end about here.
      flamesFromFront: 0.2)
  }
}

enum TruckError: Error, Equatable {
  case noGraphics
  /// RealityKit gave a drawing up.
  case notDrawn
  case noDescription
  case noFile(String)
  case noNode(String)
  case noShader(String)
}

/// Every model file that was read, kept while the app runs: RealityKit crashes now and then
/// when it drops the meshes of a renderer that goes, and the map makes one for every picture.
@MainActor private var modelFiles: [URL: Task<Entity, any Error>] = [:]

/// A copy of what is in the file, sharing its meshes. `read` is for the tests.
@MainActor func modelFile(
  _ url: URL, read: @escaping @MainActor (URL) async throws -> Entity = { try await Entity(contentsOf: $0) }
) async throws -> Entity {
  let file = modelFiles[url] ?? Task { try await read(url) }
  modelFiles[url] = file
  do {
    return try await file.value.clone(recursive: true)
  } catch {
    // Read again the next time. Another caller may have started that already: keep it.
    if modelFiles[url] == file { modelFiles[url] = nil }
    throw error
  }
}

/// The model with every accessory on its mount point.
@MainActor
func loadTruck(_ d: TruckDescription) async throws -> (base: Entity, accessories: [TruckLook.Accessory: Entity]) {
  func load(_ name: String) async throws -> Entity {
    guard let url = d.folder?.appendingPathComponent(name), FileManager.default.fileExists(atPath: url.path) else {
      throw TruckError.noFile(name)
    }
    return try await modelFile(url)
  }
  if d.file.isEmpty { throw TruckError.noDescription }
  let base = try await load(d.file + ".usdz")
  var accessories: [TruckLook.Accessory: Entity] = [:]
  for accessory in d.accessories {
    let part = try await load(accessory.rawValue + ".usdz")
    guard let mount = base.findEntity(named: "mount_" + accessory.rawValue) else {
      throw TruckError.noNode("mount_" + accessory.rawValue)
    }
    mount.addChild(part)
    accessories[accessory] = part
  }
  return (base, accessories)
}
