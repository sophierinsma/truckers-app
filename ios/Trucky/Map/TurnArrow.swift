import SwiftUI

/// The picture of what to do next: an arrow that goes the way of the turn, a roundabout with the
/// number of the exit, or a flag. Drawn in a square.
struct TurnArrow: View {
  let kind: Maneuver.Kind
  /// Which way, in degrees to the right.
  let degrees: Double
  let size: CGFloat

  var body: some View {
    let line = StrokeStyle(lineWidth: size * 0.13, lineCap: .round, lineJoin: .round)
    ZStack {
      switch kind {
      case .arrive:
        Icon(.flagCheckered, size: size * 0.86, color: Theme.colors.amber)
      case .roundabout(let exit):
        Circle()
          .stroke(Theme.colors.textMuted, lineWidth: size * 0.09)
          .frame(width: size * 0.42, height: size * 0.42)
          .position(Self.point(Self.middle, size))
        arrow(line)
        if let exit {
          Text(verbatim: "\(exit)")
            .font(.system(size: size * 0.27, weight: .heavy))
            .foregroundStyle(Theme.colors.text)
            .position(Self.point(Self.middle, size))
        }
      case .turn:
        arrow(line)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }

  private func arrow(_ line: StrokeStyle) -> some View {
    let (shaft, head) = Self.lines(kind, degrees)
    return Path { path in
      for points in shaft + [head] { path.addLines(points.map { Self.point($0, size) }) }
    }
    .stroke(Theme.colors.cyan, style: line)
  }

  private static let middle = CGPoint(x: 0.5, y: 0.46)

  private static func point(_ point: CGPoint, _ size: CGFloat) -> CGPoint {
    CGPoint(x: point.x * size, y: point.y * size)
  }

  /// The lines of the arrow in a square of 1, and its head.
  static func lines(_ kind: Maneuver.Kind, _ degrees: Double) -> (
    shaft: [[CGPoint]], head: [CGPoint]
  ) {
    func way(_ from: CGPoint, _ degrees: Double, _ length: Double) -> CGPoint {
      let turned = degrees * .pi / 180
      return CGPoint(x: from.x + length * sin(turned), y: from.y - length * cos(turned))
    }
    func head(_ tip: CGPoint, _ degrees: Double) -> [CGPoint] {
      [way(tip, degrees + 140, 0.24), tip, way(tip, degrees - 140, 0.24)]
    }
    if case .roundabout = kind {
      let tip = way(middle, degrees, 0.42)
      return (
        [[CGPoint(x: 0.5, y: 0.94), way(middle, 180, 0.21)], [way(middle, degrees, 0.21), tip]],
        head(tip, degrees)
      )
    }
    // Back: over the left, and to the right only where the server says so.
    if abs(degrees) > 160 {
      let side = degrees < 0 ? 1.0 : -1.0
      let bend = (0...12).map { step in
        way(CGPoint(x: 0.5, y: 0.34), (90 - Double(step) * 15) * -side, 0.17)
      }
      let tip = CGPoint(x: 0.5 + side * 0.17, y: 0.72)
      return ([[CGPoint(x: 0.5 - side * 0.17, y: 0.92)] + bend + [tip]], head(tip, 180))
    }
    // The sharper the turn, the higher it starts, so that its end stays in the square.
    let corner = CGPoint(x: 0.5 - 0.12 * sin(degrees * .pi / 180), y: abs(degrees) > 100 ? 0.3 : 0.48)
    let tip = way(corner, degrees, 0.4)
    return ([[CGPoint(x: corner.x, y: 0.92), corner, tip]], head(tip, degrees))
  }
}
