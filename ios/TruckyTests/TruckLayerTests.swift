import RealityKit
import Testing
import UIKit

@testable import Trucky

// The layered picture on the map is made here from the model. After an update of the model,
// write it again (from the repository), then run the tests as usual. In the writing run the
// second test still sees the old layers, so it may fail there.
//
//   TEST_RUNNER_TRUCK_LAYERS="$PWD/ios/Trucky/Assets.xcassets" xcodebuild test \
//     -project ios/Trucky.xcodeproj -scheme Trucky -destination "id=<simulator>" \
//     -only-testing:TruckyTests/TruckSuites/LayerTests

private let side = 216

/// The three layers, as the marker lays them over each other: the whole truck with white
/// paint, white where your color goes, and the light and shadow over that color.
private struct Layers {
  var base, cab, shade: Pixels
}

/// Drawn twice as large and halved, for smooth edges.
@MainActor private func drawn(_ renderer: TruckRenderer) async throws -> Pixels {
  let data = try await renderer.picture(
    width: side * 2, height: side * 2, angle: 0, time: nil, camera: .map)
  return Pixels(width: side * 2, height: side * 2, data: [UInt8](data)).halved()
}

@MainActor private func makeLayers() async throws -> Layers {
  var standard = GarageChoices.standard.look
  let color = standard.cab
  let renderer = try await TruckRenderer(size: size)
  func painted(_ paint: UInt32) async throws -> Pixels {
    standard.cab = paint
    try renderer.apply(standard)
    return try await drawn(renderer)
  }
  // Several colors, to see how much of each pixel follows the paint.
  let colors: [UInt32] = [color, 0x000000, 0xffffff, 0xd6334a, 0x2e8b57, 0xf5c518]
  var pictures: [Pixels] = []
  for paint in colors { pictures.append(try await painted(paint)) }
  // Where the paint is: white on the painted parts, black on all others.
  // With the app's own flat shader: RealityKit's unlit material is not flat.
  let materials = try await TruckMaterials(
    device: renderer.device, queue: renderer.queue, shaders: TruckShaders.app(on: renderer.device))
  let (white, black) = (try materials.flat(.one), try materials.flat(.zero))
  for part in renderer.parts {
    let paint = part.role == .paint || part.role == .fairing
    part.entity.components[ModelComponent.self]?.materials = [paint ? white : black]
  }
  let mask = try await drawn(renderer)

  func rgb(_ c: UInt32) -> SIMD3<Double> {
    SIMD3(Double(c >> 16 & 255), Double(c >> 8 & 255), Double(c & 255)) / 255
  }
  let paints = colors.map(rgb)
  let meanPaint = paints.reduce(.zero, +) / Double(paints.count)
  var base = pictures[2]
  var cab = base, shade = base
  for i in stride(from: 0, to: base.data.count, by: 4) {
    func value(_ p: Pixels) -> SIMD3<Double> {
      SIMD3(Double(p.data[i]), Double(p.data[i + 1]), Double(p.data[i + 2])) / 255
    }
    let coverage = Double(mask.data[i]) / 255
    let opacity = Double(pictures[0].data[i + 3]) / 255
    var (painted, light, alpha) = (coverage, SIMD3<Double>.zero, 0.0)
    if coverage > 0 {
      let values = pictures.map(value)
      let meanValue = values.reduce(.zero, +) / Double(values.count)
      var (together, apart) = (0.0, 0.0)
      for (paint, v) in zip(paints, values) {
        together += ((paint - meanPaint) * (v - meanValue)).sum()
        apart += ((paint - meanPaint) * (paint - meanPaint)).sum()
      }
      // How much your color shows in this pixel.
      let through = together / apart
      let wanted = value(pictures[0])
      if opacity < 1 {
        // On the outline three see-through layers would add up to a dark rim: here the
        // cab and the shade do it alone.
        let shows = min(max(through, 0), opacity)
        alpha = opacity - shows
        painted = alpha < 1 ? shows / (1 - alpha) : 0
        light = wanted - paints[0] * shows
        for c in 0..<4 { base.data[i + c] = 0 }
      } else {
        let under = value(base) * (1 - coverage) + paints[0] * coverage
        alpha = 1 - min(max(through / coverage, 0), 1)
        // In the standard color the three must come out as drawn, so where the shade
        // cannot reach that, it covers more.
        for c in 0..<3 {
          if under[c] > 0 { alpha = max(alpha, 1 - wanted[c] / under[c]) }
          if under[c] < 1 { alpha = max(alpha, (wanted[c] - under[c]) / (1 - under[c])) }
        }
        alpha = min(alpha, 1)
        light = wanted - under * (1 - alpha)
      }
    }
    for c in 0..<3 {
      cab.data[i + c] = UInt8((painted * 255).rounded())
      shade.data[i + c] = UInt8((min(max(light[c], 0), alpha) * 255).rounded())
    }
    cab.data[i + 3] = UInt8((painted * 255).rounded())
    shade.data[i + 3] = UInt8((alpha * 255).rounded())
  }
  return Layers(base: base, cab: cab, shade: shade)
}

private func png(_ p: Pixels) throws -> Data {
  let provider = try #require(CGDataProvider(data: Data(p.data) as CFData))
  let image = try #require(
    CGImage(
      width: p.width, height: p.height, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: p.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
      provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
  return try #require(UIImage(cgImage: image).pngData())
}

/// The picture in the app.
@MainActor private func asset(_ name: String) throws -> Pixels {
  let image = try #require(UIImage(named: name)?.cgImage)
  var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
  data.withUnsafeMutableBytes { p in
    let context = CGContext(
      data: p.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
      bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  }
  return Pixels(width: image.width, height: image.height, data: data)
}

/// The mean difference per channel, over the pixels that either picture has something in.
private func difference(_ a: Pixels, _ b: Pixels) -> Double {
  var (sum, count) = (0, 0)
  for i in stride(from: 0, to: a.data.count, by: 4) where a.data[i + 3] > 0 || b.data[i + 3] > 0 {
    for c in 0..<4 { sum += abs(Int(a.data[i + c]) - Int(b.data[i + c])) }
    count += 4
  }
  return Double(sum) / Double(max(count, 1))
}

extension TruckSuites {
@MainActor
@Suite struct LayerTests {
  // Fails after an update of the model, until the layers are written again (see above).
  @Test func theLayersInTheAppAreThoseOfTheModel() async throws {
    let made = try await makeLayers()
    let layers = [
      ("TruckBase", "base", made.base), ("TruckCab", "cab", made.cab),
      ("TruckShade", "shade", made.shade),
    ]
    if let folder = ProcessInfo.processInfo.environment["TRUCK_LAYERS"] {
      for (set, file, pixels) in layers {
        try png(pixels).write(to: URL(filePath: folder).appending(path: "\(set).imageset/\(file).png"))
      }
      return
    }
    for (set, _, pixels) in layers {
      let shipped = try asset(set)
      #expect(shipped.width == side && shipped.height == side, "\(set)")
      #expect(difference(shipped, pixels) < 2, "\(set)")
    }
  }

  // What the marker shows until the picture is drawn, in the color you start with.
  @Test func theLayersTogetherLookLikeTheDrawnTruck() async throws {
    let color = GarageChoices.standard.look.cab
    let (base, cab, shade) = (try asset("TruckBase"), try asset("TruckCab"), try asset("TruckShade"))
    var together = base
    let paint = [color >> 16 & 255, color >> 8 & 255, color & 255, 255].map { Int($0) }
    for i in stride(from: 0, to: base.data.count, by: 4) {
      let (covered, shaded) = (Int(cab.data[i + 3]), Int(shade.data[i + 3]))
      for c in 0..<4 {
        let painted = (paint[c] * covered + Int(base.data[i + c]) * (255 - covered) + 127) / 255
        together.data[i + c] = UInt8(min(255, Int(shade.data[i + c]) + (painted * (255 - shaded) + 127) / 255))
      }
    }
    let renderer = try await TruckRenderer(size: size)
    try renderer.apply(GarageChoices.standard.look)
    let picture = try await drawn(renderer)
    let off = difference(together, picture)
    print("layers against the drawn truck: \(off) per channel")
    #expect(off < 1)
  }
}
}
