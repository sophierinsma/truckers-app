import CoreGraphics
import Foundation
import RealityKit
import Testing
import UIKit
import simd

@testable import Trucky

private final class Here {}
let testBundle = Bundle(for: Here.self)

extension TruckDescription {
  /// The truck of the original. It only lives in the tests: with it they prove that the
  /// drawing is the original's.
  static let old = TruckDescription(
    folder: testBundle.resourceURL, file: "old-truck",
    paint: ["head_paint"], rims: ["wheels"], tires: ["tyres"], lamps: ["light_emit"],
    frontZ: -3.75, sideX: 1.31, roofY: 3.5,
    headlights: [[1.0, 0.82, -3.72], [-1.0, 0.82, -3.72]],
    axleY: 0.64, axleZ: [-1.83, 1.38, 2.92], spareAboveY: 1.3,
    bands: [.standard: [0, 0], .whitewall: [0.46, 0.55], .redLine: [0.53, 0.57], .neon: [0.52, 0.57]])
}

let kestrelParts = TruckLook.Accessory.allCases
let size = CGSize(width: 393, height: 350)

func look(
  _ cab: UInt32 = 0x2f6bff, metallic: Bool = false, livery: TruckLook.Livery = .none,
  liveryColor: UInt32 = 0xf5b54a, accessories: Set<TruckLook.Accessory> = [], lights: UInt32? = nil,
  rims: TruckLook.Rims = .steel, tires: TruckLook.Tires = .standard
) -> TruckLook {
  TruckLook(
    cab: cab, metallic: metallic, livery: livery, liveryColor: liveryColor, accessories: accessories,
    lights: lights, rims: rims, tires: tires)
}

/// Every part with a mesh, with its place in the truck.
@MainActor func meshes(of e: Entity) -> [Entity] {
  (e.components.has(ModelComponent.self) ? [e] : []) + e.children.flatMap { meshes(of: $0) }
}

/// One after another: each makes renderers, and many at once would keep the main thread from
/// the other tests.
@Suite(.serialized) struct TruckSuites {}

// MARK: - The camera and the turning

@Suite struct CameraTests {
  // From the original, printed by camera_values.mjs. The third row is left out: Metal and
  // WebGL store depth differently.
  @Test(arguments: [(393.0, Float(2.74463)), (440.0, Float(2.451454))])
  func matchesTheOriginal(width: Double, x: Float) {
    let m = garageProjection(viewSize: .init(width: width, height: 350))
    #expect(abs(m[0][0] - x) < 0.0001)
    #expect(abs(m[1][1] - 3.081828) < 0.0001)
    #expect(m[2][0] == 0 && m[2][1] == 0 && m[2][3] == -1)
  }

  @Test func depthRunsFromOneToZero() {
    let m = garageProjection(viewSize: .init(width: 393, height: 350))
    let near = m * SIMD4<Float>(0, 0, -0.5, 1), far = m * SIMD4<Float>(0, 0, -60, 1)
    #expect(abs(near.z / near.w - 1) < 0.0001)
    #expect(abs(far.z / far.w) < 0.0001)
  }

  // The original turns 0.004 per picture at 60 pictures per second.
  @Test(arguments: [60, 120])
  func oneSecondOfTurningIsTheSameAtEveryFrameRate(rate: Int) {
    var angle: Float = 0.6
    for _ in 0..<rate { angle = turntableAngle(from: angle, seconds: 1 / Double(rate)) }
    #expect(abs(angle - 0.84) < 0.0001)
  }
}

// MARK: - The models

extension TruckSuites {
@MainActor
@Suite struct ModelTests {
  // Measured in the space of the part itself, because that is what the shader sees.
  @Test(arguments: [
    ("head_paint", SIMD3<Float>(-1.31, 0.34, -3.75), SIMD3<Float>(1.31, 3.54, -1.03)),
    ("tyres", SIMD3<Float>(-1.38, 0.00, -2.47), SIMD3<Float>(1.38, 1.98, 3.56)),
    ("wheels", SIMD3<Float>(-1.39, 0.26, -2.22), SIMD3<Float>(1.39, 1.79, 3.30)),
  ])
  func partKeepsItsMeasurements(name: String, min: SIMD3<Float>, max: SIMD3<Float>) async throws {
    let part = try #require(try await loadTruck(.old).base.findEntity(named: name))
    let b = part.visualBounds(recursive: true, relativeTo: part)
    #expect(simd_distance(b.min, min) < 0.02)
    #expect(simd_distance(b.max, max) < 0.02)
  }

  @Test func everyRoleOfTheOldTruckHasAPart() async throws {
    let truck = try await loadTruck(.old).base
    let d = TruckDescription.old
    for name in d.paint + d.rims + d.tires + d.lamps {
      #expect(truck.findEntity(named: name) != nil, "\(name)")
    }
  }

  @Test func everyPartOfKestrelHasTheRoleOfItsName() async throws {
    let renderer = try await TruckRenderer(size: size)
    let suffixes: [String: TruckRenderer.Role] = [
      "Paint": .paint, "Fairing": .fairing, "Rim": .rims, "Tyre": .tires, "Headlight": .lamps,
      "Auxiliary": .auxiliary, "Beacon": .beacon, "Chrome": .chrome,
    ]
    var seen: Set<TruckRenderer.Role> = []
    for part in renderer.parts {
      let suffix = String(part.entity.name.split(separator: "_").last ?? "")
      #expect(part.role == suffixes[suffix] ?? .plain, "\(part.entity.name)")
      seen.insert(part.role)
    }
    #expect(seen == Set(suffixes.values).union([.plain]))
    // 55 meshes in the base and 19 in the accessories, each with one material.
    #expect(renderer.parts.count == 74)
  }

  // The shader takes a part's place in the truck from where it stands, so no part of
  // either truck may be turned or scaled.
  @Test(arguments: [TruckDescription.current, .old])
  func partsAreOnlyMoved(truck: TruckDescription) async throws {
    let renderer = try await TruckRenderer(size: size, truck: truck)
    for part in renderer.parts {
      let m = part.entity.transformMatrix(relativeTo: renderer.truck)
      #expect(
        simd_distance(m.columns.0, [1, 0, 0, 0]) + simd_distance(m.columns.1, [0, 1, 0, 0])
          + simd_distance(m.columns.2, [0, 0, 1, 0]) < 0.0001, "\(part.entity.name)")
    }
  }

  @Test func theDescriptionMatchesTheModel() async throws {
    let url = try #require(Bundle.main.url(forResource: "kestrel", withExtension: "json"))
    let d = try TruckDescription(json: url)
    let (base, _) = try await loadTruck(d)
    let paint = meshes(of: base).filter { $0.name.hasSuffix("_Paint") }
    let low = paint.map { $0.visualBounds(relativeTo: base).min }.reduce(SIMD3<Float>(repeating: 99), simd_min)
    let high = paint.map { $0.visualBounds(relativeTo: base).max }.reduce(SIMD3<Float>(repeating: -99), simd_max)
    #expect(abs(d.frontZ - low.z) < 0.01)
    #expect(abs(d.sideX - high.x) < 0.01)
    func place(_ name: String) throws -> SIMD3<Float> {
      try #require(base.findEntity(named: name), "\(name)").position(relativeTo: base)
    }
    // The roof is where the accessories stand.
    #expect(abs(d.roofY - (try place("mount_spoiler")).y) < 0.01)
    for (axle, z) in [d.axleZ.x, d.axleZ.y, d.axleZ.z].enumerated() {
      for side in ["L", "R"] {
        let wheel = try place("wheel_\(axle)_\(side)")
        #expect(abs(wheel.y - d.axleY) < 0.01 && abs(wheel.z - z) < 0.01)
      }
    }
    #expect(d.headlights.count == 2)
    for (lamp, name) in zip(d.headlights, ["lamp_L", "lamp_R"]) {
      #expect(simd_distance(lamp, try place(name)) < 0.01)
    }
    #expect(d.accessories == kestrelParts)
    #expect(TruckDescription.current.file == "kestrel")
  }

  @Test(arguments: kestrelParts)
  func anAccessorySitsOnItsMountAndShowsOnItsOwn(accessory: TruckLook.Accessory) async throws {
    let renderer = try await TruckRenderer(size: size)
    let part = try #require(renderer.truck.findEntity(named: "part_\(accessory.rawValue)"))
    let mount = try #require(renderer.truck.findEntity(named: "mount_\(accessory.rawValue)"))
    #expect(sequence(first: part, next: { $0.parent }).contains { $0 === mount })
    #expect(simd_length(part.position(relativeTo: mount)) < 0.0001)

    try renderer.apply(look())
    let bare = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .map)
    try renderer.apply(look(accessories: [accessory]))
    let shown = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .map)
    for other in kestrelParts {
      let entity = try #require(renderer.truck.findEntity(named: "part_\(other.rawValue)"))
      #expect(entity.isEnabledInHierarchy == (other == accessory), "\(other)")
    }
    #expect(bare != shown)
    try renderer.apply(look())
    #expect(try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .map) == bare)
  }
}
}

// MARK: - The renderer

extension TruckSuites {
@MainActor
@Suite struct RendererTests {
  @Test func aMissingModelFileIsAnError() async throws {
    var truck = TruckDescription.current
    truck.file = "nothing"
    await #expect(throws: TruckError.noFile("nothing.usdz")) {
      try await TruckRenderer(size: size, truck: truck)
    }
  }

  @Test func aMissingAccessoryFileIsAnError() async throws {
    var truck = TruckDescription.old
    truck.accessories = [.horns]  // the test bundle has no horns.usdz
    await #expect(throws: TruckError.noFile("horns.usdz")) {
      try await TruckRenderer(size: size, truck: truck)
    }
  }

  @Test func anUnreadableDescriptionIsAnError() throws {
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("broken.json")
    try Data(#"{"file": "kestrel"}"#.utf8).write(to: file)
    #expect(throws: (any Error).self) { try TruckDescription(json: file) }
  }

  @Test func theMapPictureHasNoBackgroundAndLeavesTheLookAlone() async throws {
    let renderer = try await TruckRenderer(size: size)
    let red = look(0xd6334a, lights: 0xffffff)
    try renderer.apply(red)
    let before = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage)
    let picture = try await renderer.mapPicture(look(0x2f6bff, lights: 0xffffff), pixels: 432)
    let pixels = try Pixels(picture)
    #expect(pixels.width == 432 && pixels.height == 432)
    #expect(pixels[2, 2] == [0, 0, 0, 0])
    var (blue, reddish) = (0, 0)
    for i in stride(from: 0, to: pixels.data.count, by: 4) where pixels.data[i + 3] == 255 {
      let (r, b) = (Int(pixels.data[i]), Int(pixels.data[i + 2]))
      if b > r + 80 { blue += 1 }
      if r > b + 80 { reddish += 1 }
    }
    #expect(blue > 3000 && blue > reddish * 5, "blue \(blue), red \(reddish)")
    #expect(renderer.look == red)
    #expect(try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage) == before)
  }

  // As the map does: a renderer for one picture, dropped afterwards, while another one draws.
  @Test func renderersComeAndGo() async throws {
    let shown = try await TruckRenderer(size: size)
    try shown.apply(look(0xd6334a, metallic: true))
    func onePicture(_ i: Int) async throws {
      let once = try await TruckRenderer(size: size)
      _ = try await once.mapPicture(look(metallic: i % 2 == 0, rims: .chrome), pixels: 144)
      _ = try await shown.picture(width: 64, height: 64, angle: 0.6, time: 0, camera: .garage)
    }
    for i in 0..<3 { try await onePicture(i) }
    let before = footprint()
    for i in 0..<8 { try await onePicture(i) }
    let grown = footprint() - before
    print("8 map pictures, each with a renderer of its own: \(grown) bytes more")
    #expect(grown < 40_000_000, "grew \(grown) bytes")
  }

  @Test func warmingUpChangesNothing() async throws {
    let renderer = try await TruckRenderer(size: size)
    let shown = look(0xd6334a, livery: .flames)
    try renderer.apply(shown)
    let before = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage)
    try await renderer.warmUp()
    #expect(renderer.look == shown)
    #expect(try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage) == before)
  }

  @Test func manyLooksInARowLeaveTheLastOneAndKeepNoMemory() async throws {
    let renderer = try await TruckRenderer(size: size)
    let looks = (0..<24).map { i in
      look(
        [0x2f6bff, 0xd6334a, 0x2e8b57][i % 3], metallic: i % 2 == 0,
        livery: [.none, .stripes, .flames, .blotches][i % 4], accessories: i % 5 == 0 ? Set(kestrelParts) : [],
        lights: i % 3 == 0 ? nil : [0xffc985, 0x5f9bff][i % 2],
        rims: [.steel, .chrome, .gold, .paint][i % 4], tires: [.standard, .neon, .whitewall][i % 3])
    }
    let texture = renderer.makeTexture(width: 393, height: 350)
    func round() async throws {
      for one in looks {
        try renderer.apply(one)
        try renderer.render(angle: 0.6, time: 1, camera: .garage, to: texture)
      }
      _ = try await renderer.picture(width: 64, height: 64, angle: 0.6, time: 0, camera: .garage)
    }
    for _ in 0..<3 { try await round() }
    let before = footprint()
    for _ in 0..<10 { try await round() }
    let grown = footprint() - before
    #expect(grown < 20_000_000, "grew \(grown) bytes")

    let last = try await renderer.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage)
    let fresh = try await TruckRenderer(size: size)
    try fresh.apply(looks.last!)
    #expect(try await fresh.picture(width: 393, height: 350, angle: 0.6, time: 0, camera: .garage) == last)
  }
}
}

private func footprint() -> Int {
  var info = task_vm_info_data_t()
  var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
  let result = withUnsafeMutablePointer(to: &info) {
    $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
      task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
    }
  }
  return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
}
