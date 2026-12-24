import CoreGraphics
import Foundation
import RealityKit
import Testing
import UIKit
import simd

@testable import Trucky

// MARK: - Comparing pictures, as spike/compare.mjs does

/// Premultiplied sRGB bytes, top row first. The beams have color without opacity.
struct Pixels: Sendable {
  var width: Int
  var height: Int
  var data: [UInt8]

  init(width: Int, height: Int, data: [UInt8]) {
    (self.width, self.height, self.data) = (width, height, data)
  }

  init(_ image: UIImage) throws {
    let image = try #require(image.cgImage)
    let bytes = try #require(image.dataProvider?.data) as Data
    (width, height) = (image.width, image.height)
    data = Array(bytes)
    #expect(data.count == width * height * 4)
  }

  subscript(x: Int, y: Int) -> [UInt8] {
    let i = (y * width + x) * 4
    return Array(data[i..<i + 4])
  }

  /// Half as large: the average of every 2 x 2.
  func halved() -> Pixels {
    let (w, h) = (width / 2, height / 2)
    var out = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h {
      for x in 0..<w {
        for c in 0..<4 {
          let a = (y * 2 * width + x * 2) * 4 + c, b = a + width * 4
          out[(y * w + x) * 4 + c] = UInt8((Int(data[a]) + Int(data[a + 4]) + Int(data[b]) + Int(data[b + 4]) + 2) / 4)
        }
      }
    }
    return Pixels(width: w, height: h, data: out)
  }

  /// A reference is an opaque picture twice as high: the colors, and below them the
  /// opacity in gray. So nothing changes the numbers on the way.
  init(reference name: String) throws {
    let url = try #require(testBundle.url(forResource: name, withExtension: "png"), "\(name)")
    let image = try #require(UIImage(contentsOfFile: url.path)?.cgImage)
    let (w, h) = (image.width, image.height)
    var both = [UInt8](repeating: 0, count: w * h * 4)
    both.withUnsafeMutableBytes { p in
      let context = CGContext(
        data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
      context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    (width, height) = (w, h / 2)
    data = Array(both[0..<w * h * 2])
    // Through pointers: the opacity is filled in on the main thread.
    let count = width * height
    data.withUnsafeMutableBufferPointer { out in
      both.withUnsafeBufferPointer { all in
        var i = 0
        while i < count {
          out[i * 4 + 3] = all[w * h * 2 + i * 4]
          i += 1
        }
      }
    }
  }

  /// Over the garage's dark blue, as the app shows it.
  fileprivate func color(_ i: Int, _ c: Int) -> Double {
    min(255, Double(data[i + c]) + [40.0, 48, 72][c] * (1 - Double(data[i + 3]) / 255))
  }
}

/// Counting pixels in a debug build takes seconds, and other tests wait for the main thread.
func offTheMainThread<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
  await Task.detached(operation: work).value
}

struct Difference: CustomStringConvertible, Sendable {
  var mean = 0.0
  var block = 0.0
  var dots = 0
  var description: String { String(format: "mean %.2f%%, worst block %.1f%%, dots %d", mean, block, dots) }
}

/// `skip`: an area to leave out of the blocks.
func difference(_ a: Pixels, _ b: Pixels, skip: CGRect? = nil) -> Difference {
  #expect(a.width == b.width && a.height == b.height)
  var result = Difference()
  var (sum, count) = (0.0, 0)
  for i in stride(from: 0, to: a.data.count, by: 4) where a.data[i + 3] > 0 || b.data[i + 3] > 0 {
    sum += (0..<3).reduce(0) { $0 + abs(a.color(i, $1) - b.color(i, $1)) } / 765
    count += 1
  }
  result.mean = count > 0 ? 100 * sum / Double(count) : 0

  let side = 12
  for y in stride(from: 0, through: a.height - side, by: side / 2) {
    for x in stride(from: 0, through: a.width - side, by: side / 2) {
      if let skip, skip.intersects(CGRect(x: x, y: y, width: side, height: side)) { continue }
      var total = [0.0, 0, 0]
      for j in 0..<side {
        for i in 0..<side {
          let o = ((y + j) * a.width + x + i) * 4
          for c in 0..<3 { total[c] += b.color(o, c) - a.color(o, c) }
        }
      }
      result.block = max(result.block, 100 * total.map(abs).max()! / Double(side * side * 255))
    }
  }

  // Points in see-through areas that stick out from their surroundings, but not in `a`.
  func sticksOut(_ p: Pixels, _ i: Int) -> Int {
    func v(_ k: Int) -> Int { Int(p.data[k * 4]) + Int(p.data[k * 4 + 1]) + Int(p.data[k * 4 + 2]) }
    var around: [Int] = []
    for dy in [-p.width, 0, p.width] {
      for dx in [-1, 0, 1] where dx != 0 || dy != 0 { around.append(v(i + dy + dx)) }
    }
    return v(i) - around.sorted()[5]
  }
  for i in (a.width + 1)..<(a.width * a.height - a.width - 1) where a.data[i * 4 + 3] <= 120 && b.data[i * 4 + 3] <= 120 {
    if sticksOut(b, i) > 15 && sticksOut(a, i) < 6 { result.dots += 1 }
  }
  return result
}

// MARK: - The references

/// The looks of spike/scenes.json that have a reference.
let scenes: [String: TruckLook] = [
  "blue-stripes": look(
    0x2f6bff, metallic: true, livery: .stripes, lights: 0xcfe6ff, rims: .chrome),
  "red-flames": look(0xd6334a, livery: .flames, lights: 0xffffff, rims: .paint),
  "green-blotches": look(0x2e8b57, livery: .blotches, liveryColor: 0xffffff, tires: .neon),
  "everything": look(
    0x2f6bff, metallic: true, livery: .flames, liveryColor: 0xff2a6d, accessories: Set(kestrelParts),
    lights: 0x5f9bff, rims: .chrome, tires: .neon),
]

@MainActor
private func garagePicture(_ truck: TruckDescription, _ scene: String, angle: Float) async throws -> Pixels {
  let renderer = try await TruckRenderer(size: size, truck: truck)
  try renderer.apply(try #require(scenes[scene]))
  let data = try await renderer.picture(width: 1179, height: 1050, angle: angle, time: 0, camera: .garage)
  return await offTheMainThread { Pixels(width: 1179, height: 1050, data: Array(data)).halved() }
}

extension TruckSuites {
@MainActor
@Suite struct PictureTests {
  @Test(arguments: [("blue-stripes", "3.9"), ("red-flames", "0.6"), ("green-blotches", "0.6")])
  func theOldTruckLooksAsInTheOriginal(scene: String, angle: String) async throws {
    let new = try await garagePicture(.old, scene, angle: Float(angle)!)
    let original = try Pixels(reference: "old-\(scene)-\(angle)")
    // Seen from behind, the original misses a wedge of light in the headlight beams (a
    // mistake of the simulator it was captured on, see spike/out/notes.md).
    let wedge = angle == "3.9" ? CGRect(x: 0, y: 300, width: 145, height: 70) : nil
    let d = await offTheMainThread { difference(original, new, skip: wedge) }
    print("old-\(scene)-\(angle): \(d)")
    #expect(d.mean <= 3, "\(d)")
    #expect(d.block <= 5, "\(d)")
    #expect(d.dots <= 40, "\(d)")
  }

  // Kestrel has no original. These pictures were looked at, so that a later change shows.
  @Test(arguments: [("blue-stripes", "0.6"), ("green-blotches", "3.9"), ("everything", "0.6"), ("everything", "3.9")])
  func kestrelStillLooksTheSame(scene: String, angle: String) async throws {
    let new = try await garagePicture(.current, scene, angle: Float(angle)!)
    let reference = try Pixels(reference: "kestrel-\(scene)-\(angle)")
    let d = await offTheMainThread { difference(reference, new) }
    print("kestrel-\(scene)-\(angle): \(d)")
    #expect(d.mean <= 1, "\(d)")
    #expect(d.block <= 5, "\(d)")
    #expect(d.dots <= 40, "\(d)")
  }
}
}

// MARK: - What is painted where on Kestrel

private typealias Triangle = (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, part: String)
private typealias Hit = (distance: Float, normal: SIMD3<Float>, part: String)

/// The triangles sorted by where they appear to one viewer, so that a line of sight only
/// has to try a few of them.
private struct Grid: Sendable {
  private var cells: [SIMD2<Int32>: [Triangle]] = [:]
  private var cell: Float = 1

  init() {}
  init(_ triangles: [Triangle], cell: Float, _ view: (SIMD3<Float>) -> SIMD2<Float>) {
    self.cell = cell
    for t in triangles {
      let a = view(t.0), b = view(t.1), c = view(t.2)
      let low = simd_min(a, simd_min(b, c)) / cell, high = simd_max(a, simd_max(b, c)) / cell
      for x in Int32(low.x.rounded(.down))...Int32(high.x.rounded(.down)) {
        for y in Int32(low.y.rounded(.down))...Int32(high.y.rounded(.down)) { cells[[x, y], default: []].append(t) }
      }
    }
  }

  func hit(from: SIMD3<Float>, direction: SIMD3<Float>, through place: SIMD2<Float>) -> Hit? {
    var best: Hit?
    let key = SIMD2(Int32((place.x / cell).rounded(.down)), Int32((place.y / cell).rounded(.down)))
    for t in cells[key] ?? [] {
      let e1 = t.1 - t.0, e2 = t.2 - t.0, p = simd_cross(direction, e2), det = simd_dot(e1, p)
      if abs(det) < 1e-9 { continue }
      let s = from - t.0, u = simd_dot(s, p) / det, q = simd_cross(s, e1), v = simd_dot(direction, q) / det
      if u < 0 || v < 0 || u + v > 1 { continue }
      let distance = simd_dot(e2, q) / det
      if distance > 0, distance < best?.distance ?? .infinity {
        best = (distance, simd_normalize(simd_cross(e1, e2)), t.part)
      }
    }
    return best
  }
}

/// Looks at single points of the truck, through the camera of the map picture: high up,
/// front left, so it sees the roof, the front and the left side.
@MainActor private struct View {
  nonisolated static let side = 864
  let renderer: TruckRenderer
  private var triangles: [Triangle] = []
  private var fromCamera = Grid(), fromAbove = Grid()

  /// `only`: the other parts are taken out of the truck.
  init(accessories: Set<TruckLook.Accessory> = [], only: ((String) -> Bool)? = nil) async throws {
    renderer = try await TruckRenderer(size: size)
    for part in renderer.parts {
      let name = part.entity.name
      let accessory = kestrelParts.first { name.hasPrefix("part_\($0.rawValue)_") }
      if let only, !only(name) {
        part.entity.components.remove(ModelComponent.self)
        continue
      }
      if let accessory, !accessories.contains(accessory) { continue }
      let mesh = try #require(part.entity.components[ModelComponent.self]).mesh
      let m = part.entity.transformMatrix(relativeTo: renderer.truck)
      for model in mesh.contents.models {
        for piece in model.parts {
          let points = piece.positions.elements.map { p -> SIMD3<Float> in
            let q = m * SIMD4(p, 1)
            return [q.x, q.y, q.z]
          }
          let corners = piece.triangleIndices?.elements ?? []
          for i in stride(from: 0, to: corners.count, by: 3) {
            triangles.append(
              (points[Int(corners[i])], points[Int(corners[i + 1])], points[Int(corners[i + 2])], name))
          }
        }
      }
    }
    #expect(!triangles.isEmpty)
    (fromCamera, fromAbove) = await offTheMainThread { [triangles] in
      (Grid(triangles, cell: 16) { Self.onScreen($0) }, Grid(triangles, cell: 0.25) { [$0.x, $0.z] })
    }
  }

  /// The first part that the line of the camera towards `point` meets.
  func seen(towards point: SIMD3<Float>) -> Hit? {
    fromCamera.hit(from: MapView.eye, direction: simd_normalize(point - MapView.eye), through: Self.onScreen(point))
  }

  /// The highest part above or below this place.
  func top(x: Float, z: Float) -> Hit? {
    fromAbove.hit(from: [x, 8, z], direction: [0, -1, 0], through: [x, z])
  }

  func sees(_ point: SIMD3<Float>) -> Bool {
    seen(towards: point).map { $0.distance > simd_length(point - MapView.eye) - 0.02 } ?? false
  }

  /// Visible points of the parts, spread over their surface.
  /// `spacing`: how far the points that are tried lie from each other.
  func points(
    of part: (String) -> Bool, where wanted: (SIMD3<Float>) -> Bool, limit: Int = 150, spacing: Float = 0.08
  ) -> [SIMD3<Float>] {
    var all: [SIMD3<Float>] = []
    for t in triangles where part(t.part) {
      let area = simd_length(simd_cross(t.1 - t.0, t.2 - t.0)) / 2
      let n = max(1, Int((area / (spacing * spacing)).squareRoot().rounded(.up)))
      for i in 0..<n {
        for j in 0..<n - i {
          let u = (Float(i) + 1 / 3) / Float(n), v = (Float(j) + 1 / 3) / Float(n)
          let point = t.0 + (t.1 - t.0) * u + (t.2 - t.0) * v
          if wanted(point) { all.append(point) }
        }
      }
    }
    // Every so many, but no more than can be checked in a short time.
    let step = max(1, all.count / (limit * 3))
    return Array(stride(from: 0, to: all.count, by: step).map { all[$0] }.filter(sees).prefix(limit))
  }

  func picture(_ look: TruckLook) async throws -> Pixels {
    try renderer.apply(look)
    let data = try await renderer.picture(width: Self.side, height: Self.side, angle: 0, time: nil, camera: .map)
    return Pixels(width: Self.side, height: Self.side, data: Array(data))
  }

  /// Where a point lands in the map picture.
  nonisolated static func onScreen(_ point: SIMD3<Float>) -> SIMD2<Float> {
    let forward = simd_normalize(MapView.center - MapView.eye)
    let right = simd_normalize(simd_cross(forward, [0, 1, 0])), up = simd_cross(right, forward)
    let to = point - MapView.eye
    let scale = Float(side) / 2 / tan(MapView.halfAngle) / simd_dot(to, forward)
    return [Float(side) / 2 + simd_dot(to, right) * scale, Float(side) / 2 - simd_dot(to, up) * scale]
  }

  func pixel(of point: SIMD3<Float>, in picture: Pixels) -> [Int] {
    let at = Self.onScreen(point)
    return picture[Int(at.x), Int(at.y)].map(Int.init)
  }
}

private func apart(_ a: [Int], _ b: [Int]) -> Int { zip(a, b).map { abs($0 - $1) }.max()! }

extension TruckSuites {
@MainActor
@Suite struct KestrelPaintTests {
  @Test func theRoofStripesRunOnOverTheSpoilerInOneLine() async throws {
    let view = try await View(accessories: [.spoiler])
    let picture = try await view.picture(look(0x2f6bff, livery: .stripes, accessories: [.spoiler]))
    var (cab, spoiler) = (0, 0)
    for z in stride(from: Float(-3.0), through: 0, by: 0.1) {
      for (x, striped) in [(Float(0), false), (0.28, true), (-0.28, true), (0.6, false), (-0.6, false)] {
        guard let top = view.top(x: x, z: z), top.part.hasSuffix("_Paint"),
          abs(top.normal.y) > 0.8
        else { continue }
        let point = SIMD3<Float>(x, 8 - top.distance, z)
        guard view.sees(point) else { continue }
        let c = view.pixel(of: point, in: picture)
        #expect((c[0] > c[2]) == striped, "x \(x), z \(z), \(top.part): \(c)")
        if x != 0 && striped { if top.part.hasPrefix("part_spoiler") { spoiler += 1 } else { cab += 1 } }
      }
    }
    #expect(cab >= 8 && spoiler >= 8, "cab \(cab), spoiler \(spoiler)")
  }

  // The spoiler hangs under a mount. Its pattern may not differ from that of the same
  // shape drawn where it is without the mount.
  @Test func thePatternOfTheSpoilerCountsFromTheMiddleOfTheTruck() async throws {
    let only: (String) -> Bool = { $0.hasPrefix("part_spoiler_") }
    let hung = try await View(accessories: [.spoiler], only: only)
    let moved = try await View(accessories: [.spoiler], only: only)
    let part = try #require(moved.renderer.parts.first { only($0.entity.name) }).entity
    let place = part.position(relativeTo: moved.renderer.truck)
    var contents = try #require(part.components[ModelComponent.self]).mesh.contents
    contents.models = MeshModelCollection(contents.models.map { model in
      var model = model
      model.parts = MeshPartCollection(model.parts.map { piece in
        var piece = piece
        piece.positions = .init(piece.positions.elements.map { $0 + place })
        return piece
      })
      return model
    })
    part.components[ModelComponent.self]?.mesh = try MeshResource.generate(from: contents)
    // Still on the spoiler, so it shows with it, but standing at the middle of the truck.
    part.setPosition(.zero, relativeTo: moved.renderer.truck)
    let painted = look(0x2e8b57, livery: .blotches, liveryColor: 0xffffff, accessories: [.spoiler])
    let one = try await hung.picture(painted), other = try await moved.picture(painted)
    let d = await offTheMainThread { difference(one, other) }
    #expect(d.mean < 0.5 && d.block < 3, "\(d)")
  }

  @Test(arguments: [TruckLook.Livery.stripes, .flames, .blotches], [false, true])
  func theMudguardsHaveTheCabColorWithoutAPattern(livery: TruckLook.Livery, metallic: Bool) async throws {
    let view = try await View()
    let points = view.points(of: { $0.hasSuffix("_Fairing") }, where: { _ in true })
    #expect(points.count > 20)
    let plain = try await view.picture(look(0x2f6bff, metallic: metallic))
    let painted = try await view.picture(look(0x2f6bff, metallic: metallic, livery: livery, liveryColor: 0xffffff))
    let red = try await view.picture(look(0xd6334a, metallic: metallic))
    var colored = 0
    for point in points {
      #expect(apart(view.pixel(of: point, in: painted), view.pixel(of: point, in: plain)) <= 2, "\(point)")
      if apart(view.pixel(of: point, in: red), view.pixel(of: point, in: plain)) > 30 { colored += 1 }
    }
    // They do follow the color of the cab.
    #expect(colored > points.count / 2)
  }

  // The file gives the headlights a warm color, which looks switched on.
  @Test func headlightsThatAreOffAreGreyAndOtherwiseHaveTheColorOfTheLight() async throws {
    // Alone, so that their thin strips do not mix with what is around them.
    let view = try await View(only: { $0.hasSuffix("_Headlight") })
    let points = view.points(of: { _ in true }, where: { _ in true })
    #expect(points.count > 10)
    let off = try await view.picture(look())
    let blue = try await view.picture(look(lights: 0x5f9bff))
    var checked = 0
    for point in points {
      let grey = view.pixel(of: point, in: off), lit = view.pixel(of: point, in: blue)
      guard grey[3] == 255 else { continue }
      checked += 1
      #expect(grey[2] >= grey[0], "off \(point): \(grey)")
      #expect(lit[2] > lit[0] + 60, "blue \(point): \(lit)")
    }
    #expect(checked >= 40, "checked \(checked)")
  }

  // The light bar is always on.
  @Test func theLampsOfTheLightBarAreWhiteWithoutHeadlightsAndOtherwiseHaveTheirColor() async throws {
    let view = try await View(accessories: [.lightBar], only: { $0.hasSuffix("_Auxiliary") })
    let points = view.points(of: { _ in true }, where: { _ in true })
    #expect(points.count > 5)
    let off = try await view.picture(look(accessories: [.lightBar]))
    let blue = try await view.picture(look(accessories: [.lightBar], lights: 0x5f9bff))
    var checked = 0
    for point in points {
      let white = view.pixel(of: point, in: off), lit = view.pixel(of: point, in: blue)
      guard white[3] == 255 else { continue }
      checked += 1
      #expect(white.prefix(3).allSatisfy { $0 > 240 }, "off \(point): \(white)")
      #expect(lit[2] > lit[0] + 60, "blue \(point): \(lit)")
    }
    #expect(checked >= 20, "checked \(checked)")
  }

  // Between two rows of tongues the flames are as short as nothing: on the flat front
  // that would be a line.
  @Test func theFlamesHaveNoGapOnTheFront() async throws {
    let view = try await View()
    let front = TruckDescription.current.frontZ
    // Where a row ends and the next one begins, as in Truck.metal.
    let between: (SIMD3<Float>) -> Bool = { p in
      let back = p.z - front
      let t = (p.y - 0.32 * back) * 1.25 + 0.12 * sin(back * 3.2)
      return abs(t - t.rounded()) < 0.012 && back < 0.17 && abs(p.x) > 0.5 && p.y < 2.6
    }
    let points = view.points(of: { $0.hasSuffix("_Paint") }, where: between, limit: 300, spacing: 0.008)
    let plain = try await view.picture(look(0x2f6bff))
    let flames = try await view.picture(look(0x2f6bff, livery: .flames, liveryColor: 0xffffff))
    let white = try await view.picture(look(0xffffff))
    var (cheeks, checked) = (0, 0)
    for point in points {
      let want = view.pixel(of: point, in: white)
      // Not the outline, and not where the colors are too alike to tell.
      guard want[3] == 255, apart(want, view.pixel(of: point, in: plain)) > 40,
        let hit = view.seen(towards: point), abs(hit.normal.z) > 0.6
      else { continue }
      checked += 1
      if hit.part.hasPrefix("Fascia") { cheeks += 1 }
      #expect(apart(view.pixel(of: point, in: flames), want) <= 4, "\(point) \(view.pixel(of: point, in: flames)) not \(want)")
    }
    #expect(cheeks >= 10 && checked >= 20, "cheeks \(cheeks), checked \(checked)")
  }

  @Test func theSideStripesDoNotShowOnTheFront() async throws {
    let view = try await View()
    let plain = try await view.picture(look(0x2f6bff))
    let striped = try await view.picture(look(0x2f6bff, livery: .stripes))
    let paint: (String) -> Bool = { $0.hasSuffix("_Paint") }
    let front = view.points(of: paint, where: { $0.z < -3.55 && abs($0.x) > 0.5 }, limit: 400)
    let side = view.points(of: paint, where: { $0.x < -1.3 && $0.z > -2.8 && $0.y < 2 }, limit: 400)
    #expect(front.count > 20)
    // Not the outline, where a pixel also shows what is behind.
    var checked = 0
    for point in front where view.pixel(of: point, in: plain)[3] == 255 {
      checked += 1
      #expect(apart(view.pixel(of: point, in: striped), view.pixel(of: point, in: plain)) <= 4, "\(point) \(view.pixel(of: point, in: plain)) \(view.pixel(of: point, in: striped))")
    }
    #expect(checked >= 100, "checked \(checked)")
    #expect(side.filter { apart(view.pixel(of: $0, in: striped), view.pixel(of: $0, in: plain)) > 40 }.count > 5)
  }

  // Only the tires, so that their inner sides can be seen: on the right side of the
  // truck the camera looks at those.
  @Test func theRingIsOnTheOuterSideOfTheOuterTiresOnly() async throws {
    let view = try await View(only: { $0.hasSuffix("_Tyre") })
    let plain = try await view.picture(look())
    let ringed = try await view.picture(look(tires: .neon))
    let d = TruckDescription.current
    let band = try #require(d.bands[.neon])
    // Halfway the ring, on a flat part of the side of a tire.
    var (outer, others) = (0, 0)
    for z in [d.axleZ.x, d.axleZ.y, d.axleZ.z] {
      for turn in 0..<72 {
        let a = Float(turn) / 72 * 2 * .pi, r = (band.x + band.y) / 2
        for x in [Float(-4), 4] {
          // Seen along the line of the camera.
          let spot = SIMD3<Float>(x < 0 ? -1.26 : 0.87, d.axleY + r * sin(a), z + r * cos(a))
          guard let hit = view.seen(towards: spot) else { continue }
          let point = MapView.eye + simd_normalize(spot - MapView.eye) * hit.distance
          let radius = simd_length(SIMD2(point.y - d.axleY, point.z - z))
          guard radius > band.x + 0.008, radius < band.y - 0.008, abs(hit.normal.x) > 0.7 else { continue }
          let changed = apart(view.pixel(of: point, in: ringed), view.pixel(of: point, in: plain))
          if point.x < -1.074 {
            outer += 1
            #expect(changed > 40, "outer \(point): \(changed)")
          } else {
            others += 1
            #expect(changed <= 2, "inner \(point): \(changed)")
          }
        }
      }
    }
    #expect(outer > 10 && others > 10, "outer \(outer), others \(others)")
  }
}
}

// MARK: - Pictures to look at and to compare

/// spike/scenes.json
private struct SceneList: Decodable {
  struct Spec: Decodable {
    var name: String
    var cabPaint: Int
    var livery: TruckLook.Livery
    var liveryColor: Int
    var accessories: [TruckLook.Accessory]
    var light: Int?
    var rims: TruckLook.Rims
    var tires: TruckLook.Tires
  }
  var size: [Int]
  var mapSize: Int
  var angles: [Double]
  var scenes: [Spec]
  var mapScenes: [String]
}

/// The lists from src/mock/previewData.ts, as far as scenes.json counts in them.
private let cabPaints: [(UInt32, Bool)] = [
  (0x2f6bff, true), (0xe6e8f0, false), (0xd6334a, false), (0xfb8c35, false), (0x9a61fd, true),
  (0x1f2430, false), (0x2e8b57, false), (0xf5c518, false), (0x5ab8ff, false), (0x14b8a6, false),
  (0xaeb6c2, true), (0xd4a84a, true),
]
private let patternColors: [UInt32] = [0xff2a6d, 0x33e3fc, 0xf5b54a, 0xffffff, 0x111827]
private let lampColors: [UInt32] = [0xffc985, 0xcfe6ff, 0xffffff, 0x5f9bff]

private let pictureFolder = ProcessInfo.processInfo.environment["TRUCK_PICTURES"]

// Not a test: writes the pictures of spike/scenes.json for spike/compare.mjs, and a full
// turn of Kestrel. Run with TEST_RUNNER_TRUCK_PICTURES=<the spike folder's out/name> and
// TEST_RUNNER_TRUCK_SCENES=<scenes.json>.
@MainActor @Test(.enabled(if: pictureFolder != nil))
func writeTruckPictures() async throws {
  let out = URL(fileURLWithPath: try #require(pictureFolder))
  let scenesFile = try #require(ProcessInfo.processInfo.environment["TRUCK_SCENES"])
  let list = try JSONDecoder().decode(SceneList.self, from: Data(contentsOf: URL(fileURLWithPath: scenesFile)))
  for (folder, truck) in [("", TruckDescription.old), ("-kestrel", .current)] {
    let to = URL(fileURLWithPath: out.path + folder)
    try FileManager.default.createDirectory(at: to, withIntermediateDirectories: true)
    let clock = ContinuousClock(), start = clock.now
    let renderer = try await TruckRenderer(size: size, truck: truck)
    print("loading \(truck.file): \(start.duration(to: clock.now))")
    func write(_ name: String, width: Int, height: Int, angle: Double, time: Float?, camera: TruckCamera) async throws {
      let data = try await renderer.picture(width: width, height: height, angle: Float(angle), time: time, camera: camera)
      try data.write(to: to.appendingPathComponent("\(name).rgba"))
    }
    for s in list.scenes {
      let paint = cabPaints[s.cabPaint]
      let one = look(
        paint.0, metallic: paint.1, livery: s.livery, liveryColor: patternColors[s.liveryColor],
        accessories: Set(s.accessories), lights: s.light.map { lampColors[$0] }, rims: s.rims, tires: s.tires)
      try renderer.apply(one)
      for angle in list.angles {
        try await write("\(s.name)-\(angle)", width: list.size[0], height: list.size[1], angle: angle, time: 0, camera: .garage)
      }
      if list.mapScenes.contains(s.name) {
        try await write("map-\(s.name)", width: list.mapSize, height: list.mapSize, angle: 0, time: nil, camera: .map)
      }
      if s.name == "everything", !folder.isEmpty {
        for step in 0..<24 {
          let angle = Double(step) / 24 * 2 * .pi
          try await write("turn-\(step)", width: list.size[0], height: list.size[1], angle: angle, time: 0, camera: .garage)
        }
      }
    }
  }
}
