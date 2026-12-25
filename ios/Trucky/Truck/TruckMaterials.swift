import Foundation
import UIKit
import Metal
import RealityKit
import simd

private let linearSRGB = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!
// RealityKit works in Display P3 and converts every color to it. The shaders calculate with
// sRGB numbers, like three.js. Calling them P3 makes them arrive unchanged.
private let unchanged = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)!

private func color(_ c: SIMD3<Float>) -> UIColor {
  UIColor(cgColor: CGColor(colorSpace: unchanged, components: [CGFloat(c.x), CGFloat(c.y), CGFloat(c.z), 1])!)
}

private func linearComponents(_ c: UIColor) -> SIMD3<Float> {
  let g = c.cgColor.converted(to: linearSRGB, intent: .relativeColorimetric, options: nil)!.components!
  return [Float(g[0]), Float(g[1]), Float(g[2])]
}

/// What a part of the model looks like in its file.
struct PartMaterial {
  var color = SIMD3<Float>.one
  var metalness: Float = 0
  var roughness: Float = 1
  var emissive = SIMD3<Float>.zero
  var picture: MaterialParameters.Texture?

  @MainActor init(of model: ModelComponent) {
    guard let p = model.materials.first as? PhysicallyBasedMaterial else { return }
    color = linearComponents(p.baseColor.tint)
    metalness = p.metallic.scale
    roughness = p.roughness.scale
    emissive = linearComponents(p.emissiveColor.color) * p.emissiveIntensity
    picture = p.baseColor.texture
  }
}

/// The shaders, shared by every renderer, so that each is made once. The map makes a new
/// renderer for every picture.
@MainActor
final class TruckShaders {
  private struct Programs: Sendable {
    var ours: [String: CustomMaterial.Program] = [:]
    var adding: UnlitMaterial.Program
  }
  /// Those of Truck.metal, each with how it lies over what is behind it. nil: it covers it.
  private static let all: [(name: String, blending: MaterialParameterTypes.BlendMode?)] = [
    ("truckStandard", nil), ("truckPaint", nil), ("truckMetallicPaint", nil), ("truckChrome", nil),
    ("truckTire", nil), ("truckFlat", nil), ("truckDome", .alpha), ("truckShadow", .alpha),
  ]
  private static var ofTheApp: TruckShaders?

  let library: any MTLLibrary
  fileprivate var templates: [String: CustomMaterial] = [:]
  /// RealityKit's own, for light that is added to what is behind it.
  fileprivate var adding: UnlitMaterial.Program?
  private var making: Task<Programs, any Error>?

  init(library: any MTLLibrary) { self.library = library }

  var ready: Set<String> { Set(templates.keys) }

  /// Makes all of them next to the main thread. The first time after the app was installed
  /// that takes the phone seconds, in which the screen would stand still.
  func prepare() async throws {
    guard templates.isEmpty else { return }
    // Shared by who asks meanwhile, and not stopped when one of them is.
    let task = making ?? Task { [library] in try await Self.programs(library) }
    making = task
    defer { if making == task { making = nil } }
    let programs = try await task.value
    adding = programs.adding
    templates = programs.ours.mapValues { CustomMaterial(program: $0) }
  }

  /// One after the other: RealityKit keeps the shaders in a list without a lock, and making
  /// several at once crashes iOS 26. For the same reason none is made later, when a truck
  /// may be drawn: the renderers of the app wait for this before they draw.
  private nonisolated static func programs(_ library: any MTLLibrary) async throws -> Programs {
    var light = UnlitMaterial.Program.Descriptor()
    light.blendMode = .add
    var programs = Programs(adding: await .init(descriptor: light))
    for (name, blending) in await all {
      var descriptor = CustomMaterial.Program.Descriptor()
      descriptor.lightingModel = .unlit
      descriptor.blendMode = blending
      programs.ours[name] = try await .init(surfaceShader: .init(named: name, in: library), descriptor: descriptor)
    }
    return programs
  }

  static func app(on device: any MTLDevice) throws -> TruckShaders {
    if let ofTheApp { return ofTheApp }
    let shaders = TruckShaders(library: try device.makeDefaultLibrary(bundle: .main))
    ofTheApp = shaders
    return shaders
  }
}

/// Makes the materials of Truck.metal and the textures they read. The shaders have to be
/// ready.
@MainActor
final class TruckMaterials {
  /// The numbers that change per picture, for the shaders (see Truck.metal).
  static let frameSize = 10

  let frame: LowLevelTexture
  private let frameTexture: TextureResource
  private let device: any MTLDevice
  private let queue: any MTLCommandQueue
  private let shaders: TruckShaders
  private var beamTextures: [BeamKind: TextureResource] = [:]
  private var liveryNumbers: TextureResource?

  init(device: any MTLDevice, queue: any MTLCommandQueue, shaders: TruckShaders) async throws {
    (self.device, self.queue, self.shaders) = (device, queue, shaders)
    var f = LowLevelTexture.Descriptor()
    f.pixelFormat = .rgba16Float
    f.width = Self.frameSize
    f.height = 1
    f.textureUsage = [.shaderRead]
    frame = try LowLevelTexture(descriptor: f)
    frameTexture = try await TextureResource(from: frame)
  }

  private func material(
    _ shader: String, color tint: SIMD3<Float> = .one, metalness: Float = 0, roughness: Float = 1,
    emissive: SIMD3<Float> = .zero, custom: SIMD4<Float> = .zero, picture: MaterialParameters.Texture? = nil,
    blending: CustomMaterial.Blending = .opaque
  ) throws -> CustomMaterial {
    guard var m = shaders.templates[shader] else { throw TruckError.noShader(shader) }
    m.baseColor = .init(tint: color(tint), texture: picture.map { .init($0.resource) })
    m.metallic = .init(scale: metalness)
    m.roughness = .init(scale: roughness)
    m.emissiveColor = .init(color: color(emissive))
    m.custom = .init(value: custom, texture: .init(frameTexture))
    m.blending = blending
    return m
  }

  /// A part that keeps the look of its file.
  func plain(_ p: PartMaterial) throws -> CustomMaterial {
    try material(
      "truckStandard", color: p.color, metalness: p.metalness, roughness: p.roughness, emissive: p.emissive,
      custom: [1, 0, 0, 0], picture: p.picture)
  }

  /// `off`: see TruckDescription.headlightOffColor.
  func headlight(_ p: PartMaterial, lights: UInt32?, off: UInt32?) throws -> CustomMaterial {
    let own = off.map { linearColor(lights ?? $0) }
    return try material(
      "truckStandard", color: own ?? p.color, metalness: p.metalness, roughness: p.roughness,
      emissive: linearColor(lights ?? 0xffffff), custom: [lights == nil ? 0 : 2, 0, 0, 0],
      picture: own == nil ? p.picture : nil)
  }

  /// The cab's paint. Without `patterned` it has the color and finish only.
  func paint(_ look: TruckLook, patterned: Bool) throws -> CustomMaterial {
    let livery: TruckLook.Livery = patterned ? look.livery : .none
    let pattern: Float = switch livery { case .none: 0; case .stripes: 1; case .flames: 2; case .blotches: 3 }
    return try material(
      look.metallic ? "truckMetallicPaint" : "truckPaint", color: linearColor(look.cab), metalness: 0.1,
      roughness: 0.6, custom: .init(linearColor(look.liveryColor), pattern), picture: .init(try liveryTable()))
  }

  func rims(_ look: TruckLook) throws -> CustomMaterial {
    let tint = linearColor(look.rims.color ?? look.cab)
    return switch look.rims {
    case .chrome: try material("truckChrome", color: tint * 0.4, emissive: tint)
    case .gold: try material("truckChrome", color: tint * 0.5, emissive: tint)
    case .black: try material("truckStandard", color: tint, metalness: 0.2, roughness: 0.35)
    case .steel, .paint: try material("truckStandard", color: tint, metalness: 0.4, roughness: 0.45)
    }
  }

  func tire(_ p: PartMaterial, tires: TruckLook.Tires) throws -> CustomMaterial {
    // What Truck.metal calls each line.
    let style: Float = switch tires {
    case .standard: 0
    case .whitewall: 1
    case .redLine: 2
    case .neon: 3
    }
    return try material(
      "truckTire", color: p.color, metalness: p.metalness, roughness: p.roughness,
      custom: .init(linearColor(tires.lineColor), style), picture: p.picture)
  }

  /// Chrome that mirrors the garage, with white highlights.
  func chrome() throws -> CustomMaterial {
    try material("truckChrome", color: linearColor(0x6b727c), emissive: .one)
  }

  func flat(_ tint: SIMD3<Float>) throws -> CustomMaterial {
    try material("truckFlat", color: tint)
  }

  /// The amber glass of the beacon.
  func dome() throws -> CustomMaterial {
    try material(
      "truckDome", color: linearColor(0xffa62b), roughness: 1, emissive: linearColor(0xff9a1a),
      blending: .transparent(opacity: .init(floatLiteral: 1)))
  }

  func shadow() throws -> CustomMaterial {
    try material("truckShadow", blending: .transparent(opacity: .init(floatLiteral: 1)))
  }

  /// A beam of light: brightest at the lamp, fading out with strength * fade².
  /// This has to be an UnlitMaterial with the add mode: a CustomMaterial covers what is
  /// behind it. The add mode ignores opacity and leaves the opacity of the picture alone.
  func beam(_ kind: BeamKind, lights: UInt32?) throws -> UnlitMaterial {
    guard let program = shaders.adding else { throw TruckError.noShader("beams") }
    if beamTextures[kind] == nil {
      // The first row of a texture is the one at uv.y = 1.
      let rows = (-beamPadding..<beamSteps + beamPadding).reversed()
      beamTextures[kind] = try texture(width: 1, height: rows.count, rows.map { i in
        let fade = (Float(min(max(i, 0), beamSteps - 1)) + 0.5) / Float(beamSteps)
        return kind.strength * fade * fade
      })
    }
    // Without this the texture repeats, and the far end of a beam gets some of the bright end.
    let d = MTLSamplerDescriptor()
    (d.minFilter, d.magFilter, d.sAddressMode, d.tAddressMode) = (.linear, .linear, .clampToEdge, .clampToEdge)
    let edge = MaterialParameters.Texture.Sampler(d)
    var m = UnlitMaterial(program: program)
    m.color = .init(tint: color(linearColor(lights ?? 0xffffff)), texture: .init(beamTextures[kind]!, sampler: edge))
    m.blending = .transparent(opacity: .init(floatLiteral: 1))
    m.faceCulling = .none
    m.writesDepth = false
    return m
  }

  /// A texture of gray values.
  private func texture(width: Int, height: Int, _ values: [Float]) throws -> TextureResource {
    var d = LowLevelTexture.Descriptor()
    d.pixelFormat = .rgba16Float
    d.width = width
    d.height = height
    d.textureUsage = [.shaderRead]
    let t = try LowLevelTexture(descriptor: d)
    let halves: [Float16] = values.flatMap { v -> [Float16] in [Float16(v), Float16(v), Float16(v), 1] }
    guard let buffer = device.makeBuffer(bytes: halves, length: halves.count * 2, options: .storageModeShared),
      let commands = queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder()
    else { throw TruckError.noGraphics }
    blit.copy(from: buffer, sourceOffset: 0, sourceBytesPerRow: width * 8, sourceBytesPerImage: halves.count * 2,
      sourceSize: .init(width: width, height: height, depth: 1), to: t.replace(using: commands),
      destinationSlice: 0, destinationLevel: 0, destinationOrigin: .init(x: 0, y: 0, z: 0))
    blit.endEncoding()
    commands.commit()
    commands.waitUntilCompleted()
    return try TextureResource(from: t)
  }

  /// liveryHash from livery.ts for x -3...12, y 0...23, z -8...7, in the same order of
  /// calculating, so rounding gives the same numbers on every phone.
  private func liveryTable() throws -> TextureResource {
    if let liveryNumbers { return liveryNumbers }
    func part(_ v: Int) -> Float {
      let a: Float = Float(v) * 0.3183099, b: Float = a + 0.1
      return (b - b.rounded(.down)) * 17
    }
    var values: [Float] = []
    for y in 0..<24 { for z in -8..<8 { for x in -3..<13 {
      let p = part(x), q = part(y), r = part(z)
      let xy: Float = p * q, xyz: Float = xy * r, s: Float = p + q, sum: Float = s + r
      let n: Float = xyz * sum
      values.append(n - n.rounded(.down))
    } } }
    let t = try texture(width: 256, height: 24, values)
    liveryNumbers = t
    return t
  }
}
