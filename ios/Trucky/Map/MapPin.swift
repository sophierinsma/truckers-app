import SwiftUI

/// What is on a pin.
enum PinLook: Hashable {
  /// A customer with its number.
  case stop(Int)
  /// A break.
  case rest
  /// The end point.
  case destination
}

/// A pin for the map: a circle with a number or icon, and a point underneath that shows
/// exactly where the place is.
struct MapPin: View {
  /// The width of the circle.
  static let size: CGFloat = 34
  private static let point: CGFloat = 10
  /// The point lies 1 over the circle.
  static let height = size + point - 1

  let look: PinLook

  private var color: Color {
    switch look {
    case .stop: Theme.colors.purple
    case .rest: Theme.colors.cyan
    case .destination: Theme.colors.amber
    }
  }

  var body: some View {
    VStack(spacing: 0) {
      ZStack {
        Circle().fill(color)
        Circle().strokeBorder(Theme.colors.text, lineWidth: 2)
        inside
      }
      .frame(width: Self.size, height: Self.size)
      // A triangle in the color of the border of the circle.
      Path { path in
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: Self.point * 1.4, y: 0))
        path.addLine(to: CGPoint(x: Self.point * 0.7, y: Self.point))
        path.closeSubpath()
      }
      .fill(Theme.colors.text)
      .frame(width: Self.point * 1.4, height: Self.point)
      .padding(.top, -1)
    }
  }

  @ViewBuilder private var inside: some View {
    switch look {
    case .stop(let number): label("\(number)")
    case .rest: Icon(.pause, size: 18, color: Theme.colors.textOnAccent)
    // A symbol, not a text to translate.
    case .destination: label("☕")
    }
  }

  private func label(_ text: String) -> some View {
    Text(verbatim: text)
      .textStyle(size: 15, weight: .bold, color: Theme.colors.textOnAccent)
  }
}
