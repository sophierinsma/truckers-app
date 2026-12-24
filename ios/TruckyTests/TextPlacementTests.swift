import SwiftUI
import Testing
@testable import Trucky

/// The first and last row and column of pixels with ink.
private struct Ink: Equatable, CustomStringConvertible {
  var left = Int.max, top = Int.max, right = -1, bottom = -1
  var description: String { "x \(left)-\(right) y \(top)-\(bottom)" }

  init(_ image: CGImage) {
    let (width, height) = (image.width, image.height)
    var data = [UInt8](repeating: 0, count: width * height * 4)
    let context = CGContext(
      data: &data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    // Through a pointer and without ranges: in a debug build those take seconds for a picture
    // of this size, and other tests wait for the main thread.
    data.withUnsafeBufferPointer { bytes in
      var y = 0
      while y < height {
        var x = 0
        while x < width {
          if bytes[(y &* width &+ x) &* 4 &+ 3] > 100 {
            if x < left { left = x }
            if x > right { right = x }
            if y < top { top = y }
            if y > bottom { bottom = y }
          }
          x &+= 1
        }
        y &+= 1
      }
    }
  }
}

private let room = CGSize(width: 800, height: 400)

/// As React Native draws a text: TextKit without the line gap of the font.
@MainActor private func original(_ text: String, _ font: UIFont) -> Ink {
  let storage = NSTextStorage(string: text, attributes: [.font: font, .foregroundColor: UIColor.white])
  let manager = NSLayoutManager()
  manager.usesFontLeading = false
  let container = NSTextContainer(size: room)
  container.lineFragmentPadding = 0
  manager.addTextContainer(container)
  storage.addLayoutManager(manager)
  let format = UIGraphicsImageRendererFormat()
  format.scale = 3
  format.opaque = false
  let image = UIGraphicsImageRenderer(size: room, format: format).image { _ in
    manager.drawGlyphs(forGlyphRange: manager.glyphRange(for: container), at: .zero)
  }
  return Ink(image.cgImage!)
}

@MainActor private func ours(_ view: some View) -> Ink {
  let renderer = ImageRenderer(
    content: view.frame(width: room.width, height: room.height, alignment: .topLeading))
  renderer.scale = 3
  return Ink(renderer.cgImage!)
}

private let sizes: [CGFloat] = [
  11, 12, 13, 14, 15, 16, 17, 18, 22, 24, 32, 60,
  // The same texts at larger settings of the phone.
  13.585, 14.82, 19.76, 39.3, 214.26,
]

// TextKit puts the baseline at the ascender rounded up to a pixel, SwiftUI at the nearest.
@MainActor @Test(arguments: sizes) func aLineOfTextStandsWhereTheOriginalDrawsIt(size: CGFloat) {
  let expected = original("Hxp", .systemFont(ofSize: size, weight: .semibold))
  let found = ours(Text(verbatim: "Hxp").textStyle(size: size, weight: .semibold, color: .white))
  #expect(found.top == expected.top && found.bottom == expected.bottom, "\(found) not \(expected)")
}

@MainActor @Test(arguments: [12, 13, 16] as [CGFloat])
func severalLinesStandWhereTheOriginalDrawsThem(size: CGFloat) {
  let text = "Hxp\nHxp\nHxp"
  let expected = original(text, .systemFont(ofSize: size))
  let found = ours(Text(verbatim: text).textStyle(size: size, color: .white))
  #expect(found.top == expected.top)
  #expect(abs(found.bottom - expected.bottom) <= 1, "\(found) not \(expected)")
}

// Icons are texts in the original too.
@MainActor @Test(arguments: [11, 12, 14, 16, 20, 24, 26, 28, 30, 96] as [CGFloat])
func anIconStandsWhereTheOriginalDrawsIt(size: CGFloat) throws {
  let font = try #require(UIFont(name: "MaterialDesignIcons", size: size))
  let expected = original(Icon.Name.cogOutline.glyph!, font)
  let found = ours(Icon(.cogOutline, size: size, color: .white))
  #expect(found.top == expected.top && found.bottom == expected.bottom, "\(found) not \(expected)")
}
