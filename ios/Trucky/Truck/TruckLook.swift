import Foundation
import simd

/// How the truck looks, with every choice turned into a color or a name.
struct TruckLook: Equatable, Sendable {
  enum Livery: String, Codable, Sendable { case none, stripes, flames, blotches }
  enum Accessory: String, Codable, CaseIterable, Sendable {
    case horns, beacon, lightBar, sunVisor, exhausts, bullBar, spoiler
  }
  enum Rims: String, Codable, Sendable { case steel, chrome, black, gold, paint }
  enum Tires: String, Codable, CaseIterable, Sendable { case standard, whitewall, redLine, neon }

  var cab: UInt32
  var metallic: Bool
  var livery: Livery
  var liveryColor: UInt32
  var accessories: Set<Accessory>
  var lights: UInt32?
  var rims: Rims
  var tires: Tires
}

func linearColor(_ hex: UInt32) -> SIMD3<Float> {
  let c = SIMD3<Float>(Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) / 255
  func f(_ v: Float) -> Float { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
  return [f(c.x), f(c.y), f(c.z)]
}
