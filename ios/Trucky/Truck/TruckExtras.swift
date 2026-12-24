import Foundation
import RealityKit
import simd

// The beams of light and the glows (truckExtras.ts). All points are in truck space.

/// The pixels of a beam's gradient, from the far end to the lamp.
let beamSteps = 512
/// The pixels before and after it, that repeat its two ends. iOS 18.0 ignores that the
/// texture is told not to repeat, and at the edge of a cone a pixel can ask for a place just
/// outside the cone: without these it gets the other end of the gradient, as loose dots.
let beamPadding = 512

/// Which light a cone belongs to.
enum BeamKind: CaseIterable {
  case head, bar, glow

  var strength: Float {
    switch self {
    case .head: 0.35
    case .bar: 0.18
    case .glow: 0.9
    }
  }
}

/// Kept like the meshes of the model files (see TruckDescription.swift).
@MainActor private var cones: [[Float]: MeshResource] = [:]

/// A cone of light from `at`, opening forward. A negative tilt aims it down.
/// uv.y runs from 1 at the lamp to 0 at the far end.
@MainActor
private func cone(at: SIMD3<Float>, radius: Float, length: Float, tilt: Float) throws -> MeshResource {
  let shape = [at.x, at.y, at.z, radius, length, tilt]
  if let made = cones[shape] { return made }
  let segments = 32
  let aim = simd_quatf(angle: tilt, axis: [1, 0, 0])
  let turn = aim * simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
  let middle = at + aim.act([0, 0, -length / 2])
  var positions: [SIMD3<Float>] = []
  var uvs: [SIMD2<Float>] = []
  var indices: [UInt32] = []
  for row in 0...1 {
    let v = Float(row), r = v * radius
    for i in 0...segments {
      let u = Float(i) / Float(segments), a = u * 2 * .pi
      positions.append(turn.act([r * sin(a), length / 2 - v * length, r * cos(a)]) + middle)
      uvs.append([u, (Float(beamPadding) + (1 - v) * Float(beamSteps)) / Float(beamSteps + 2 * beamPadding)])
    }
  }
  let n = UInt32(segments + 1)
  for a in 0..<UInt32(segments) {
    let b = a + n, c = b + 1, d = a + 1
    indices += [a, b, d, b, c, d]
  }
  var mesh = MeshDescriptor()
  mesh.positions = .init(positions)
  mesh.textureCoordinates = .init(uvs)
  mesh.primitives = .triangles(indices)
  let made = try MeshResource.generate(from: [mesh])
  cones[shape] = made
  return made
}

/// The light bar's lamps, and the middle of them, where its long beam starts.
struct BarLight {
  var lamps: [SIMD3<Float>]
  var middle: SIMD3<Float> { lamps.reduce(.zero, +) / Float(lamps.count) }
}

@MainActor
func truckBeams(headlights: [SIMD3<Float>], bar: BarLight?) throws -> [(kind: BeamKind, entity: ModelEntity)] {
  var beams: [(kind: BeamKind, entity: ModelEntity)] = []
  func add(_ kind: BeamKind, _ mesh: MeshResource) { beams.append((kind, ModelEntity(mesh: mesh))) }
  if let bar {
    for lamp in bar.lamps { add(.glow, try cone(at: lamp, radius: 0.22, length: 0.35, tilt: 0)) }
    add(.bar, try cone(at: bar.middle, radius: 1.4, length: 7, tilt: -0.32))
  }
  for lamp in headlights { add(.head, try cone(at: lamp, radius: 1.1, length: 6, tilt: -0.12)) }
  return beams
}
