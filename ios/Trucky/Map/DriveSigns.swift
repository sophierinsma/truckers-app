import SwiftUI

/// How far it is to the next turn: "250 m", "1.4 km", "23 km".
func turnDistanceText(_ km: Double) -> String {
  let meters = max(0, km * 1000)
  let step = meters < 300 ? 10.0 : 50
  let rounded = (meters / step).rounded() * step
  if rounded < 1000 { return "\(Int(rounded)) m" }
  return km < 9.95 ? distanceText(km) : "\(Int(km.rounded())) km"
}

/// What lies over the map while driving, besides the bar: the next turn at the top, and below it how
/// fast you may drive and how fast you do. Taps go through to the map.
struct DriveSigns: View {
  let model: MapModel

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      if let notice = model.notice {
        DriveNotice(text: t(notice))
      } else if let next = model.next {
        DirectionsCard(
          kind: next.maneuver.kind, degrees: next.degrees, distance: turnDistanceText(next.km),
          text: next.text, spoken: next.maneuver.spoken)
      }
      if !model.hasArrived {
        SpeedSigns(limit: model.limitKmh, speed: model.speedKmh)
      }
    }
    .padding(.horizontal, 16)
    .padding(.top, 8)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    // Larger letters would hide the road.
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .allowsHitTesting(false)
  }
}

private struct SignCard<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Theme.sizes.cardRadius, style: .circular)
    HStack(spacing: 14) { content }
      .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
      .padding(.horizontal, 17)
      .padding(.vertical, 13)
      .background(Theme.colors.panel, in: shape)
      .overlay(shape.strokeBorder(Theme.colors.border, lineWidth: 1))
  }
}

/// The next turn: which way, how far, and the street or signpost to follow.
struct DirectionsCard: View {
  let kind: Maneuver.Kind
  let degrees: Double
  let distance: String
  let text: String
  /// The whole sentence, for a screen reader.
  let spoken: String

  var body: some View {
    SignCard {
      TurnArrow(kind: kind, degrees: degrees, size: 54)
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: distance)
          .textStyle(size: 30, weight: .heavy, color: Theme.colors.text)
          .monospacedDigit()
          .lineLimit(1)
        if !text.isEmpty {
          Text(verbatim: text)
            .textStyle(size: 18, weight: .semibold, color: Theme.colors.textMuted)
            .lineLimit(2)
            .minimumScaleFactor(0.75)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "\(distance). \(spoken.isEmpty ? text : spoken)"))
  }
}

/// What stands at the top when there is no next turn to show for the moment.
private struct DriveNotice: View {
  let text: String

  var body: some View {
    SignCard {
      ProgressView().tint(Theme.colors.cyan)
      Text(verbatim: text)
        .textStyle(size: 18, weight: .semibold, color: Theme.colors.text)
    }
    .accessibilityElement(children: .combine)
  }
}

/// The speed limit as the sign along the road, and below it your own speed: red when that is higher.
/// Like signs, they do not grow with the text size.
struct SpeedSigns: View {
  /// In km/h, or nil when it is not known.
  let limit: Double?
  let speed: Double?

  private static let red = Color(hex: 0xd52b1e)
  private static let width: CGFloat = 66

  /// Both as they are shown: 80.4 in a zone of 80 is not too fast.
  static func isTooFast(_ speed: Double?, limit: Double?) -> Bool {
    guard let speed, let limit else { return false }
    return speed.rounded() > limit.rounded()
  }

  var body: some View {
    VStack(spacing: 8) {
      if let limit {
        let number = Int(limit.rounded())
        numbers("\(number)", size: number >= 100 ? 22 : 26, color: .black)
          .frame(width: Self.width, height: Self.width)
          .background { Circle().fill(.white).strokeBorder(Self.red, lineWidth: 7) }
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(t(.speedLimitLabel, ["limit": number]))
      }
      let tooFast = Self.isTooFast(speed, limit: limit)
      let shape = RoundedRectangle(cornerRadius: 16, style: .circular)
      let number = speed.map { "\(Int($0.rounded()))" } ?? "–"
      numbers(number, size: 28, color: Theme.colors.text)
        .frame(width: Self.width, height: 60)
        .background(tooFast ? Self.red : Theme.colors.panel, in: shape)
        .overlay(
          shape.strokeBorder(tooFast ? .white.opacity(0.6) : Theme.colors.border, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t(.yourSpeedLabel, ["speed": number]))
    }
    // As one picture: otherwise the numbers cast a shadow on their own sign.
    .compositingGroup()
    .shadow(color: .black.opacity(0.35), radius: 5, y: 2)
  }

  private func numbers(_ number: String, size: CGFloat, color: Color) -> some View {
    VStack(spacing: -2) {
      Text(verbatim: number)
        .font(.system(size: size, weight: .heavy))
        .monospacedDigit()
      Text(verbatim: "km/h")
        .font(.system(size: 10, weight: .semibold))
        .opacity(0.7)
    }
    .foregroundStyle(color)
  }
}
