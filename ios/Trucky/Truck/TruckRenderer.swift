import Foundation
import Metal
import RealityKit
import UIKit
import simd

enum TruckCamera { case garage, map, drive }

/// Draws the truck, for the garage and for the picture on the map.
@MainActor
final class TruckRenderer {
  enum Role { case plain, paint, fairing, rims, tires, lamps, auxiliary, beacon, chrome }
  struct Part {
    var entity: Entity
    var role: Role
    var original: PartMaterial
  }

  let device: any MTLDevice
  let queue: any MTLCommandQueue
  /// The size of the garage view, for its camera.
  var viewSize: CGSize
  /// The model, with its accessories on it.
  let truck: Entity
  let parts: [Part]
  private(set) var look: TruckLook?

  private let description: TruckDescription
  private let library: (any MTLLibrary)?
  private let materials: TruckMaterials
  private let renderer: RealityRenderer
  private let camera = Entity()
  private let turntable = Entity()
  /// Where the shadow lies. Kept like the meshes of the model files.
  private static let floor = MeshResource.generatePlane(width: 4.2, depth: 10)
  private let shadow: ModelEntity
  private let accessories: [TruckLook.Accessory: Entity]
  private let beams: [(kind: BeamKind, entity: ModelEntity)]
  private let barLight: BarLight?
  private let beaconLight: SIMD3<Float>?

  /// `library`: the shaders, when they are not those of the app. `before` is awaited when
  /// the model files are read, ahead of the textures, which RealityKit fills on the GPU.
  init(
    size: CGSize, truck d: TruckDescription = .current, library: (any MTLLibrary)? = nil,
    before: @MainActor () async throws -> Void = {}
  ) async throws {
    viewSize = size
    (description, self.library) = (d, library)
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      throw TruckError.noGraphics
    }
    (self.device, self.queue) = (device, queue)
    let (model, accessories) = try await loadTruck(d)
    (truck, self.accessories) = (model, accessories)
    let shaders = try library.map(TruckShaders.init) ?? TruckShaders.app(on: device)
    try await shaders.prepare()
    try await before()
    materials = try await TruckMaterials(device: device, queue: queue, shaders: shaders)
    renderer = try RealityRenderer()
    renderer.cameraSettings.isToneMappingEnabled = false
    renderer.cameraSettings.colorBackground = .color(CGColor(red: 0, green: 0, blue: 0, alpha: 0))

    func point(_ name: String) throws -> SIMD3<Float> {
      guard let node = model.findEntity(named: name) else { throw TruckError.noNode(name) }
      return node.position(relativeTo: model)
    }
    // A truck has a light bar or a beacon only when it has that accessory.
    barLight = d.accessories.contains(.lightBar) ? BarLight(lamps: try d.barLamps.map(point)) : nil
    beaconLight = d.accessories.contains(.beacon) ? try d.beaconLight.map(point) : nil
    parts = Self.parts(of: model, d)

    shadow = ModelEntity(mesh: Self.floor, materials: [try materials.shadow()])
    shadow.position.y = 0.02
    beams = try truckBeams(headlights: d.headlights, bar: barLight)
    turntable.addChild(shadow)
    turntable.addChild(model)
    for beam in beams { turntable.addChild(beam.entity) }
    renderer.entities.append(turntable)
    renderer.entities.append(camera)
    renderer.activeCamera = camera
  }

  /// Every mesh with its role. A mesh without a role in its name has that of the node
  /// above it.
  private static func parts(of model: Entity, _ d: TruckDescription) -> [Part] {
    let roles: [([String], Role)] = [
      (d.paint, .paint), (d.fairing, .fairing), (d.rims, .rims), (d.tires, .tires), (d.lamps, .lamps),
      (d.auxiliary, .auxiliary), (d.beacon, .beacon), (d.chrome, .chrome),
    ]
    var parts: [Part] = []
    func visit(_ e: Entity, _ above: Role) {
      let role = roles.first { TruckDescription.has($0.0, e.name) }?.1 ?? above
      if let mesh = e.components[ModelComponent.self] {
        parts.append(Part(entity: e, role: role, original: PartMaterial(of: mesh)))
      }
      for child in e.children { visit(child, role) }
    }
    visit(model, .plain)
    return parts
  }

  func apply(_ look: TruckLook) throws {
    self.look = look
    let paint = try materials.paint(look, patterned: true)
    let lamp = linearColor(look.lights ?? 0xffffff)
    for part in parts {
      let material: any Material =
        switch part.role {
        case .plain: try materials.plain(part.original)
        case .paint: paint
        case .fairing: try materials.paint(look, patterned: false)
        case .rims: try materials.rims(look)
        case .tires: try materials.tire(part.original, tires: look.tires)
        case .lamps: try materials.headlight(part.original, lights: look.lights, off: description.headlightOffColor)
        case .auxiliary: try materials.flat(lamp)
        case .beacon: try materials.dome()
        case .chrome: try materials.chrome()
        }
      part.entity.components[ModelComponent.self]?.materials = [material]
    }
    for beam in beams {
      beam.entity.model?.materials = [try materials.beam(beam.kind, lights: look.lights)]
    }
  }

  private func updateFrame(camera: TruckCamera, time: Float?, commands: any MTLCommandBuffer) {
    let d = description
    let chosen = look?.accessories ?? []
    let beacon = chosen.contains(.beacon) && beaconLight != nil ? time.map { (sin($0 * 6) + 1) / 2 * 4 } ?? 0 : 0
    let ring = d.bands[look?.tires ?? .standard] ?? .zero
    let values: [SIMD4<Float>] = [
      .init(linearColor(look?.lights ?? 0xffffff), look?.lights == nil ? 0 : 1),
      [chosen.contains(.lightBar) && barLight != nil ? 1 : 0, beacon, camera == .garage ? 0 : 1,
        time.map { 0.4 + (sin($0 * 6) + 1) / 2 * 1.6 } ?? 1],
      .init(d.axleZ, d.axleY),
      [d.frontZ, d.spareAboveY, d.ringOutsideFromX ?? 0, camera == .garage ? Garage.turntableZ : 0],
      .init(d.headlights.first ?? .zero, 0), .init(d.headlights.last ?? .zero, 0),
      .init(barLight?.middle ?? .zero, 0), .init(beaconLight ?? .zero, 0),
      [ring.x, ring.y, 0, 0],
      [d.sideStripeFromFront.x, d.sideStripeFromFront.y, d.flamesFromFront, 0],
    ]
    assert(values.count == TruckMaterials.frameSize)
    let halves = values.flatMap { [Float16($0.x), Float16($0.y), Float16($0.z), Float16($0.w)] }
    let row = halves.count * 2
    guard let buffer = device.makeBuffer(bytes: halves, length: row, options: .storageModeShared),
      let blit = commands.makeBlitCommandEncoder()
    else { return }
    blit.copy(from: buffer, sourceOffset: 0, sourceBytesPerRow: row, sourceBytesPerImage: row,
      sourceSize: .init(width: values.count, height: 1, depth: 1), to: materials.frame.replace(using: commands),
      destinationSlice: 0, destinationLevel: 0, destinationOrigin: .init(x: 0, y: 0, z: 0))
    blit.endEncoding()
  }

  /// `time` drives the beacon. nil: it does not shine, as in the map picture.
  func render(
    angle: Float, time: Float?, camera kind: TruckCamera, to texture: any MTLTexture,
    whenScheduled: (@Sendable () -> Void)? = nil, onComplete: (@Sendable () -> Void)? = nil
  ) throws {
    guard let commands = queue.makeCommandBuffer() else { throw TruckError.noGraphics }
    updateFrame(camera: kind, time: time, commands: commands)
    commands.commit()

    shadow.isEnabled = kind == .garage
    for (accessory, entity) in accessories {
      entity.isEnabled = look?.accessories.contains(accessory) == true
    }
    for beam in beams {
      // No long beams on the map picture: they would stick out of it.
      beam.entity.isEnabled =
        switch beam.kind {
        case .head: look?.lights != nil && kind == .garage
        case .bar: look?.accessories.contains(.lightBar) == true && kind == .garage
        case .glow: look?.accessories.contains(.lightBar) == true
        }
    }
    switch kind {
    case .garage:
      turntable.transform = Transform(
        scale: .init(repeating: Garage.truckScale), rotation: .init(angle: angle, axis: [0, 1, 0]),
        translation: [0, 0, Garage.turntableZ])
      camera.transform = Transform(rotation: .init(angle: .pi, axis: [0, 1, 0]), translation: Garage.eye)
      camera.components.set(ProjectiveTransformCameraComponent(projectionMatrix: garageProjection(viewSize: viewSize)))
    case .map, .drive:
      turntable.transform = .identity
      if kind == .map {
        camera.look(at: MapView.center, from: MapView.eye, relativeTo: nil)
      } else {
        camera.look(at: MapView.centerBehind, from: MapView.eyeBehind, relativeTo: nil)
      }
      let t = Double(tan(MapView.halfAngle))
      camera.components.set(ProjectiveTransformCameraComponent(
        projectionMatrix: projection(tanHalfWidth: t, tanHalfHeight: t, near: 0.1, far: 200)))
    }
    let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
    try renderer.updateAndRender(deltaTime: 1.0 / 60, cameraOutput: output,
      whenScheduled: { _ in whenScheduled?() }, onComplete: { _ in onComplete?() })
  }

  // ----- Pictures -----

  /// Draws what a renderer without a look may not: there is no way back to that, because
  /// RealityKit keeps some of a material that is taken off again.
  private func standIn(before: @MainActor () async throws -> Void) async throws -> TruckRenderer {
    try await TruckRenderer(size: viewSize, truck: description, library: library, before: before)
  }

  /// Draws out of sight until the first picture on screen has nothing missing. The first
  /// frames may still miss materials that are being prepared. `before` is awaited ahead of
  /// each drawing.
  func prepare(before: @MainActor () async throws -> Void) async throws {
    let texture = makeTexture(width: 64, height: 64)
    for _ in 0..<3 {
      try await draw(nil, angle: 0, time: 0, camera: .garage, to: texture, before: before)
    }
  }

  /// Draws every material once, out of sight, so the first choice of each does not wait.
  func warmUp(before: @MainActor () async throws -> Void = {}) async throws {
    let drawer = look == nil ? try await standIn(before: before) : self
    let texture = drawer.makeTexture(width: 64, height: 64)
    let all = Set(TruckLook.Accessory.allCases)
    let looks = [false, true].map { metallic in
      TruckLook(
        cab: 0x2f6bff, metallic: metallic, livery: .stripes, liveryColor: 0xffffff, accessories: all,
        lights: 0xffffff, rims: metallic ? .chrome : .steel, tires: .neon)
    }
    for look in looks {
      try await drawer.draw(look, angle: 0, time: 0, camera: .garage, to: texture, before: before)
    }
  }

  /// The truck for the map: square, without long beams, see-through around it. `camera`: as it
  /// stands there, or from behind for a drive. `before` is awaited ahead of each use of the
  /// graphics chip.
  func mapPicture(
    _ look: TruckLook, pixels: Int, camera: TruckCamera = .map,
    before: @MainActor () async throws -> Void = {}
  ) async throws -> UIImage {
    let data = try await picture(
      width: pixels, height: pixels, angle: 0, time: nil, camera: camera, look: look, before: before)
    guard let provider = CGDataProvider(data: data as CFData),
      let image = CGImage(
        width: pixels, height: pixels, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: pixels * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
        decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    else { throw TruckError.noGraphics }
    return UIImage(cgImage: image)
  }

  func makeTexture(width: Int, height: Int) -> any MTLTexture {
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]
    d.storageMode = .private
    return device.makeTexture(descriptor: d)!
  }

  /// Draws one frame and waits for it, see `awaitDrawing`. Another look than the one shown
  /// is put back before anything else can happen, so a view that draws meanwhile never shows it.
  private func draw(
    _ look: TruckLook?, angle: Float, time: Float?, camera: TruckCamera, to texture: any MTLTexture,
    before: @MainActor () async throws -> Void
  ) async throws {
    try await awaitDrawing(before: before) { onComplete in
      let shown = self.look
      // Applying takes time: not for the look that is on already.
      let other = look == shown ? nil : look
      // It was applied before, so this works.
      defer { if other != nil, let shown { try? apply(shown) } }
      if let other { try apply(other) }
      try render(angle: angle, time: time, camera: camera, to: texture, onComplete: onComplete)
    }
  }

  /// Premultiplied RGBA bytes, top row first. `look`: another one than the one shown.
  func picture(
    width: Int, height: Int, angle: Float, time: Float?, camera: TruckCamera, look: TruckLook? = nil,
    before: @MainActor () async throws -> Void = {}
  ) async throws -> Data {
    if let look, self.look == nil {
      let other = try await standIn(before: before)
      try other.apply(look)
      return try await other.picture(
        width: width, height: height, angle: angle, time: time, camera: camera, before: before)
    }
    let texture = makeTexture(width: width, height: height)
    // The first frames may still miss materials that are being prepared.
    for _ in 0..<3 {
      try await draw(look, angle: angle, time: time, camera: camera, to: texture, before: before)
    }
    try await before()
    return try bytes(of: texture)
  }

  private func bytes(of texture: any MTLTexture) throws -> Data {
    let row = texture.width * 4
    guard let buffer = device.makeBuffer(length: row * texture.height, options: .storageModeShared),
      let commands = queue.makeCommandBuffer(), let blit = commands.makeBlitCommandEncoder()
    else { throw TruckError.noGraphics }
    blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: .init(x: 0, y: 0, z: 0),
      sourceSize: .init(width: texture.width, height: texture.height, depth: 1), to: buffer,
      destinationOffset: 0, destinationBytesPerRow: row, destinationBytesPerImage: row * texture.height)
    blit.endEncoding()
    commands.commit()
    commands.waitUntilCompleted()
    var data = Data(bytes: buffer.contents(), count: buffer.length)
    data.withUnsafeMutableBytes { (p: UnsafeMutableRawBufferPointer) in
      for i in stride(from: 0, to: p.count, by: 4) { p.swapAt(i, i + 2) }
    }
    return data
  }
}
