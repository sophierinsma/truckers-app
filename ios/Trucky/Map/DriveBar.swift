import SwiftUI

extension EnvironmentValues {
  /// The room of the home bar, for what stands at the very bottom of the screen.
  @Entry var bottomSafeArea: CGFloat = 0
}

/// The time left as the drive bar shows it: "1 h 15 min", "20 min".
/// The original writes this the same in every language.
func formatMinutes(_ minutes: Double) -> String {
  // No drive lasts a billion minutes, and an endless or huge number does not fit in an Int.
  if minutes >= 1e9 { return "– min" }
  // In this order a value that is no number gives 0 too.
  let rounded = Int(max(0, minutes.rounded()))
  let hours = rounded / 60
  let rest = rounded % 60
  return hours > 0 ? "\(hours) h \(rest) min" : "\(rest) min"
}

/// The small bar at the bottom while driving. On purpose there is very little on it:
/// while driving you should only see the map and the route (safety first).
struct DriveBar: View {
  private static let radius: CGFloat = 28

  let remainingKm: Double
  let remainingMin: Double
  let arrived: Bool
  let onStop: () -> Void

  @Environment(\.bottomSafeArea) private var bottomSafeArea

  var body: some View {
    let shape = UnevenRoundedRectangle(
      topLeadingRadius: Self.radius, topTrailingRadius: Self.radius, style: .circular)
    HStack(spacing: 0) {
      DriveText(
        numbers: arrived ? nil : [formatMinutes(remainingMin), distanceText(remainingKm)]
      )
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      button
        .fixedSize(horizontal: true, vertical: false)
    }
    // The padding lies inside the border of 1, as in the original.
    .padding(
      EdgeInsets(top: 21, leading: 25, bottom: max(bottomSafeArea, 16) + 1, trailing: 25))
    .background(Theme.colors.panel, in: shape)
    .overlay(shape.strokeBorder(Theme.colors.border, lineWidth: 1))
  }

  @ViewBuilder private var button: some View {
    if arrived {
      GradientButton(label: t(.done), gradient: Theme.gradients.amber, action: onStop)
    } else {
      GradientButton(label: t(.stopRoute), outlineColor: Theme.colors.error, action: onStop)
    }
  }
}

/// What the bar says: the time and the distance left, or that you have arrived. A long text is
/// smaller, so that it does not run on under the button: "Du bist angekommen!", or the numbers
/// of a long route. On its own, so that it is measured only when it says something else and not
/// at every refresh of the screen.
private struct DriveText: View {
  /// Icons do not grow with the text size.
  private static let iconAscender = UIFont(name: "MaterialDesignIcons", size: 28)?.ascender ?? 0
  private static let sizes = stride(from: 1, through: 0.4, by: -0.05).map { CGFloat($0) }

  /// Nil on arrival.
  let numbers: [String]?

  @Environment(\.displayScale) private var displayScale

  var body: some View {
    ViewThatFits(in: .horizontal) {
      ForEach(Self.sizes, id: \.self) { size in
        // Measured with the widest digit: a 1 is narrower, and the text would change its size
        // again and again.
        row(numbers?.map { $0.replacing(/[0-9]/, with: "0") }, size)
          .hidden()
          .overlay(alignment: .leading) { row(numbers, size).fixedSize() }
      }
    }
    // Room between the text and the button.
    .padding(.trailing, 12)
  }

  private func row(_ numbers: [String]?, _ size: CGFloat) -> some View {
    BaselineRow(spacing: 12, scale: displayScale) {
      if let numbers {
        Text(verbatim: numbers[0])
          .textStyle(size: 30 * size, weight: .heavy, color: Theme.colors.cyan)
          // The soft text shadow of the original, with its radius of 10, is as wide as
          // a shadow of 5 here.
          .shadow(color: Theme.colors.cyan, radius: 5)
          // The original lines its texts up without the 6 points of padding it gives
          // this one for the glow, so it stands that much lower.
          .modifier(TextAscender(size: 30 * size, lower: 6))
        Text(verbatim: numbers[1])
          .textStyle(size: 18 * size, color: Theme.colors.textMuted)
          .modifier(TextAscender(size: 18 * size))
      } else {
        Icon(.flagCheckered, size: 28, color: Theme.colors.amber)
          .layoutValue(key: Ascender.self, value: Self.iconAscender)
        Text(t(.arrived))
          .textStyle(size: 22 * size, weight: .heavy, italic: true, color: Theme.colors.text)
          .modifier(TextAscender(size: 22 * size))
      }
    }
  }
}

/// How far below its top a part of the row has the line it is lined up on.
private struct Ascender: LayoutValueKey {
  static let defaultValue: CGFloat = 0
}

/// The ascender of a text of this size, as large as the phone makes it. `lower`: lines it
/// up that much lower.
private struct TextAscender: ViewModifier {
  let size: CGFloat
  var lower: CGFloat = 0
  @Environment(\.dynamicTypeSize) private var textSize

  func body(content: Content) -> some View {
    let font = UIFont.systemFont(ofSize: size * textScale(UIContentSizeCategory(textSize)))
    content.layoutValue(key: Ascender.self, value: font.ascender - lower)
  }
}

/// A row with `alignItems: 'baseline'` as the original (Yoga) lays it out: by the exact
/// ascenders, and each top down to a whole pixel. SwiftUI's own baselines are rounded
/// ones, which puts some texts a pixel lower. Each part may be as wide as the whole row,
/// so a text wraps only when it does not fit in the row by itself.
private struct BaselineRow: Layout {
  var spacing: CGFloat
  /// Pixels to a point.
  var scale: CGFloat

  private func sizes(_ room: ProposedViewSize, _ subviews: Subviews) -> [CGSize] {
    subviews.map { $0.sizeThatFits(ProposedViewSize(width: room.width, height: nil)) }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let sizes = sizes(proposal, subviews)
    let above = subviews.map { $0[Ascender.self] }.max() ?? 0
    let below = zip(subviews, sizes).map { $1.height - $0[Ascender.self] }.max() ?? 0
    let gaps = spacing * CGFloat(max(sizes.count - 1, 0))
    return CGSize(width: sizes.reduce(gaps) { $0 + $1.width }, height: above + below)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let line = subviews.map { $0[Ascender.self] }.max() ?? 0
    var x = bounds.minX
    for (part, size) in zip(subviews, sizes(proposal, subviews)) {
      // A little on top, so a whole number stays one.
      let top = ((line - part[Ascender.self]) * scale + 0.001).rounded(.down) / scale
      part.place(at: CGPoint(x: x, y: bounds.minY + top), proposal: ProposedViewSize(size))
      x += size.width + spacing
    }
  }
}
