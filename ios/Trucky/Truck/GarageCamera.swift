import CoreGraphics
import Foundation
import simd

// The garage picture and its camera (garageScene.ts).
enum Garage {
  static let photo = CGSize(width: 1672, height: 941)
  static let focal = 1450.0
  static let platformRadius = 6.5
  static let truckScale: Float = 1.15
  static let turntableZ: Float = -1.2
  static let near = 0.5, far = 60.0
  static let eye = SIMD3<Float>(0, Float(0.39 * platformRadius), Float(-2.99 * platformRadius))
}

/// Where the garage picture goes in a view of this size: covering it, in the middle.
func photoCover(_ view: CGSize) -> CGRect {
  let s = max(view.width / Garage.photo.width, view.height / Garage.photo.height)
  let w = Garage.photo.width * s, h = Garage.photo.height * s
  return CGRect(x: (view.width - w) / 2, y: (view.height - h) / 2, width: w, height: h)
}

/// A symmetric camera. Depth runs from 1 (near) to 0 (far), as RealityKit expects.
func projection(tanHalfWidth: Double, tanHalfHeight: Double, near: Double, far: Double) -> simd_float4x4 {
  simd_float4x4(columns: (
    [Float(1 / tanHalfWidth), 0, 0, 0],
    [0, Float(1 / tanHalfHeight), 0, 0],
    [0, 0, Float(near / (far - near)), -1],
    [0, 0, Float(far * near / (far - near)), 0]))
}

func garageProjection(viewSize: CGSize) -> simd_float4x4 {
  let cover = photoCover(viewSize)
  let tanFull = Garage.photo.height / 2 / Garage.focal
  return projection(
    tanHalfWidth: tanFull * (cover.width / cover.height) * (viewSize.width / cover.width),
    tanHalfHeight: tanFull * (viewSize.height / cover.height),
    near: Garage.near, far: Garage.far)
}

/// The garage truck turns by the clock: the original turns 0.004 per picture at 60 per second.
func turntableAngle(from angle: Float, seconds: Double) -> Float {
  angle + Float(0.24 * seconds)
}

/// The camera of the map picture (mapTruckScene.ts): the front left of the truck, from high
/// up and far away.
enum MapView {
  static let center = SIMD3<Float>(0, 1.4, -1.1)
  static let eye = center + simd_normalize(SIMD3<Float>(-0.5, 0.95, -1)) * 16.5
  /// While driving: from behind and high up, so that the truck points up on the map.
  static let centerBehind = SIMD3<Float>(0, 1.4, -0.35)
  static let eyeBehind = centerBehind + simd_normalize(SIMD3<Float>(0, 1.5, 1)) * 21.5
  static let halfAngle: Float = 11 * .pi / 180
}
