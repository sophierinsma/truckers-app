import SwiftUI

/// One icon of MaterialCommunityIcons, the set the original uses. It has the size of the
/// original: it does not grow with the text size of the phone. Screen readers skip it,
/// unless it gets a label.
struct Icon: View {
  /// The names are those of the original. Only the icons the app uses are here.
  enum Name: String, CaseIterable {
    case accountOutline = "account-outline"
    case alarmLightOutline = "alarm-light-outline"
    case arrowUp = "arrow-up"
    case bedOutline = "bed-outline"
    case bullhornOutline = "bullhorn-outline"
    case carLightHigh = "car-light-high"
    case checkBold = "check-bold"
    case chevronLeft = "chevron-left"
    case clockOutline = "clock-outline"
    case close
    case coffeeOutline = "coffee-outline"
    case cogOutline = "cog-outline"
    case contentSaveOutline = "content-save-outline"
    case crown
    case crownOutline = "crown-outline"
    case fire
    case flagCheckered = "flag-checkered"
    case flagOutline = "flag-outline"
    case flagVariantOutline = "flag-variant-outline"
    case lightbulbOffOutline = "lightbulb-off-outline"
    case lightbulbOnOutline = "lightbulb-on-outline"
    case lightbulbOutline = "lightbulb-outline"
    case lock
    case mapMarkerOutline = "map-marker-outline"
    case navigationVariant = "navigation-variant"
    case navigationVariantOutline = "navigation-variant-outline"
    case paletteSwatchOutline = "palette-swatch-outline"
    case pause
    case pauseCircleOutline = "pause-circle-outline"
    case pencil
    case pencilOutline = "pencil-outline"
    case plus
    case roadVariant = "road-variant"
    case seatOutline = "seat-outline"
    case shieldCar = "shield-car"
    case smoke
    case speedometer
    case spray
    case starCircleOutline = "star-circle-outline"
    case starFourPointsOutline = "star-four-points-outline"
    case sunglasses
    case teddyBear = "teddy-bear"
    case tire
    case trophyOutline = "trophy-outline"
    case truckFastOutline = "truck-fast-outline"
    case truckOutline = "truck-outline"
    case weatherWindy = "weather-windy"

    /// The character of this icon in the font.
    var glyph: String? {
      Name.numbers[self].flatMap(Unicode.Scalar.init).map { String($0) }
    }

    private static let numbers: [Name: UInt32] = [
    .accountOutline: 0xF0013,
    .alarmLightOutline: 0xF0BEA,
    .arrowUp: 0xF005D,
    .bedOutline: 0xF0099,
    .bullhornOutline: 0xF0B23,
    .carLightHigh: 0xF0C4C,
    .checkBold: 0xF0E1E,
    .chevronLeft: 0xF0141,
    .clockOutline: 0xF0150,
    .close: 0xF0156,
    .coffeeOutline: 0xF06CA,
    .cogOutline: 0xF08BB,
    .contentSaveOutline: 0xF0818,
    .crown: 0xF01A5,
    .crownOutline: 0xF11D0,
    .fire: 0xF0238,
    .flagCheckered: 0xF023C,
    .flagOutline: 0xF023D,
    .flagVariantOutline: 0xF023E,
    .lightbulbOffOutline: 0xF0E50,
    .lightbulbOnOutline: 0xF06E9,
    .lightbulbOutline: 0xF0336,
    .lock: 0xF033E,
    .mapMarkerOutline: 0xF07D9,
    .navigationVariant: 0xF18F0,
    .navigationVariantOutline: 0xF18F1,
    .paletteSwatchOutline: 0xF135C,
    .pause: 0xF03E4,
    .pauseCircleOutline: 0xF03E6,
    .pencil: 0xF03EB,
    .pencilOutline: 0xF0CB6,
    .plus: 0xF0415,
    .roadVariant: 0xF0462,
    .seatOutline: 0xF0CC4,
    .shieldCar: 0xF0F83,
    .smoke: 0xF1799,
    .speedometer: 0xF04C5,
    .spray: 0xF0665,
    .starCircleOutline: 0xF09A4,
    .starFourPointsOutline: 0xF0AE3,
    .sunglasses: 0xF04E0,
    .teddyBear: 0xF18FB,
    .tire: 0xF1896,
    .trophyOutline: 0xF053A,
    .truckFastOutline: 0xF129C,
    .truckOutline: 0xF129D,
    .weatherWindy: 0xF059D,
    ]
  }

  private let name: Name
  private let size: CGFloat
  private let color: Color
  private let label: String?
  @Environment(\.displayScale) private var displayScale

  init(_ name: Name, size: CGFloat, color: Color, label: String? = nil) {
    self.name = name
    self.size = size
    self.color = color
    self.label = label
  }

  /// Icons are texts in the original: they stand where its texts stand.
  private var shift: CGFloat {
    UIFont(name: "MaterialDesignIcons", size: size).map {
      baselineShift($0, displayScale: displayScale)
    } ?? 0
  }

  var body: some View {
    // The font file of the original calls itself MaterialDesignIcons.
    Text(verbatim: name.glyph ?? "")
      .font(.custom("MaterialDesignIcons", fixedSize: size))
      .foregroundStyle(color)
      .offset(y: shift)
      // The box of the original is one pixel wider and higher than the glyph (it rounds
      // up after adding a little), which moves what lies around it.
      .frame(
        width: size + 1 / displayScale, height: size + 1 / displayScale, alignment: .topLeading
      )
      .accessibilityLabel(label ?? "")
      .accessibilityHidden(label == nil)
  }
}
