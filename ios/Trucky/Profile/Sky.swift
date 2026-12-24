import CoreGraphics

/// The skies you can choose as the background of your profile picture
/// (AvatarBackground.tsx of the original).
enum Sky: String, Codable, CaseIterable {
  case sunset, sunny, morning, clear, rainy, autumn, winter

  var text: TextKey {
    switch self {
    case .sunset: .bgSunset
    case .sunny: .bgSunny
    case .morning: .bgMorning
    case .clear: .bgClear
    case .rainy: .bgRainy
    case .autumn: .bgAutumn
    case .winter: .bgWinter
    }
  }

  /// From top to bottom.
  var colors: [UInt32] {
    switch self {
    case .sunset: [0x2a1650, 0x7b2cbf, 0xff4878, 0xffa046]
    case .sunny: [0x1f7bff, 0x5fb0ff, 0xbfe3ff]
    case .morning: [0x7fa8f0, 0xd8c8f0, 0xffcfa0]
    case .clear: [0x050a1f, 0x13235a, 0x2b4585]
    case .rainy: [0x1b2230, 0x38475b, 0x5b6b80]
    case .autumn: [0x4a2412, 0xb0521f, 0xf0a040]
    case .winter: [0x8fb0dc, 0xcfe0f4, 0xf6f9ff]
    }
  }

  /// A small thing in the sky. Its place is in percent of the picture, so it works at
  /// every size.
  struct Mark {
    enum Size {
      /// Round: as high as it is wide.
      case percentOfWidth(Double)
      case points(Double, Double)
    }

    var x: Double
    var y: Double
    var size: Size
    var color: UInt32
    var opacity = 1.0
    var corner = 999.0
    /// In degrees, clockwise.
    var turned = 0.0
    var glow: UInt32?

    /// On whole pixels, as the original lays it out.
    func frame(in picture: CGSize, scale: CGFloat) -> CGRect {
      let (width, height): (CGFloat, CGFloat) =
        switch size {
        case .percentOfWidth(let percent):
          (picture.width * percent / 100, picture.width * percent / 100)
        case .points(let width, let height): (width, height)
        }
      func pixel(_ points: CGFloat) -> CGFloat { (points * scale).rounded() }
      let left = picture.width * x / 100
      let top = picture.height * y / 100
      return CGRect(
        x: pixel(left) / scale, y: pixel(top) / scale,
        width: (pixel(left + width) - pixel(left)) / scale,
        height: (pixel(top + height) - pixel(top)) / scale)
    }
  }

  var marks: [Mark] {
    switch self {
    // Low in the sky, top left.
    case .sunset:
      [Mark(x: 6, y: 10, size: .percentOfWidth(34), color: 0xffcf6b, opacity: 0.9)]
    case .morning:
      [Mark(x: 6, y: 14, size: .percentOfWidth(34), color: 0xfff0c8, opacity: 0.9)]
    case .sunny:
      [Mark(x: 12, y: 8, size: .percentOfWidth(26), color: 0xfff6c0, glow: 0xfff3a0)]
    case .clear:
      [Mark(x: 14, y: 10, size: .percentOfWidth(16), color: 0xf1f0e0)]
        + Self.places([
          (12, 10), (30, 22), (55, 8), (72, 18), (88, 30), (20, 38), (64, 34), (42, 16),
        ]) { Mark(x: $0, y: $1, size: .points(2, 2), color: 0xffffff, corner: 1) }
    case .rainy:
      Self.places([
        (8, 5), (22, 20), (36, 2), (50, 18), (64, 4), (78, 22), (92, 8), (15, 40), (44, 38),
        (70, 42),
      ]) {
        Mark(
          x: $0, y: $1, size: .points(1.5, 10), color: 0xc8dcff, opacity: 0.6, corner: 1,
          turned: 12)
      }
    case .winter:
      Self.places([
        (10, 8), (26, 26), (40, 6), (58, 20), (74, 10), (90, 28), (18, 44), (50, 40), (84, 48),
      ]) { Mark(x: $0, y: $1, size: .points(4, 4), color: 0xffffff, corner: 2) }
    case .autumn:
      // The leaves are red and yellow in turn.
      Self.places([(12, 14), (34, 30), (56, 10), (80, 24), (24, 46), (66, 40)]) {
        Mark(x: $0, y: $1, size: .points(6, 4), color: 0xe0452b, corner: 3, turned: 30)
      }
      .enumerated().map { index, leaf in
        var leaf = leaf
        if index % 2 == 1 { leaf.color = 0xffcf5a }
        return leaf
      }
    }
  }

  private static func places(_ places: [(Double, Double)], _ mark: (Double, Double) -> Mark)
    -> [Mark]
  {
    places.map { mark($0.0, $0.1) }
  }
}
