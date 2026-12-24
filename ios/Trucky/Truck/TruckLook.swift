import Foundation
import simd

/// How the truck looks, with every choice turned into a color or a name.
struct TruckLook: Equatable, Sendable {
  enum Livery: String, Codable, Sendable { case none, stripes, flames, blotches }
  enum Accessory: String, Codable, CaseIterable, Sendable {
    case horns, beacon, lightBar, sunVisor, exhausts, bullBar, spoiler
  }
  enum Rims: String, Codable, CaseIterable, Sendable {
    case steel, chrome, black, gold, paint

    /// The same in the garage tiles. nil: the color of the cab.
    var color: UInt32? {
      switch self {
      case .steel: 0xb8c0c8
      case .chrome: 0xe8edf3
      case .black: 0x1b1e24
      case .gold: 0xd9a93a
      case .paint: nil
      }
    }
  }
  enum Tires: String, Codable, CaseIterable, Sendable {
    case standard, whitewall, redLine, neon

    /// The line on the side of the tire, the same in the garage tiles.
    var lineColor: UInt32 {
      switch self {
      case .standard: 0x141414
      case .whitewall: 0xeef0f2
      case .redLine: 0xe02a3c
      case .neon: 0x33e3fc
      }
    }
  }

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
