import SwiftUI

extension EnvironmentValues {
  /// The height of the window: the panel takes at most a part of it.
  @Entry var windowHeight: CGFloat = .infinity
}

/// The children below each other. The one that `scrolls()` gets only the room the others
/// leave under `maxHeight`; without it the column is as tall as its content.
struct CappedColumn: Layout {
  var maxHeight: CGFloat

  struct Scrolls: LayoutValueKey {
    static let defaultValue = false
  }

  private func sizes(width: CGFloat?, _ subviews: Subviews) -> [CGSize] {
    let proposal = ProposedViewSize(width: width, height: nil)
    var sizes = subviews.map { $0.sizeThatFits(proposal) }
    let others = zip(subviews, sizes).reduce(0) { $0 + ($1.0[Scrolls.self] ? 0 : $1.1.height) }
    for (index, part) in subviews.enumerated() where part[Scrolls.self] {
      sizes[index].height = min(sizes[index].height, max(0, maxHeight - others))
    }
    return sizes
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let sizes = sizes(width: proposal.width, subviews)
    return CGSize(
      width: proposal.width ?? sizes.map(\.width).max() ?? 0,
      height: min(maxHeight, sizes.reduce(0) { $0 + $1.height }))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var y = bounds.minY
    for (part, size) in zip(subviews, sizes(width: bounds.width, subviews)) {
      part.place(
        at: CGPoint(x: bounds.minX, y: y),
        proposal: ProposedViewSize(width: bounds.width, height: size.height))
      y += size.height
    }
  }
}

extension View {
  func scrolls() -> some View {
    layoutValue(key: CappedColumn.Scrolls.self, value: true)
  }
}

/// The edge of the panel: left, top and right, not the bottom.
private struct PanelEdge: Shape {
  let radius: CGFloat

  func path(in rect: CGRect) -> Path {
    // Half a point in: the line is 1 point wide and lies inside.
    let inner = rect.insetBy(dx: 0.5, dy: 0.5)
    let radius = radius - 0.5
    var path = Path()
    path.move(to: CGPoint(x: inner.minX, y: rect.maxY))
    path.addArc(
      center: CGPoint(x: inner.minX + radius, y: inner.minY + radius), radius: radius,
      startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
    path.addArc(
      center: CGPoint(x: inner.maxX - radius, y: inner.minY + radius), radius: radius,
      startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
    path.addLine(to: CGPoint(x: inner.maxX, y: rect.maxY))
    return path
  }
}

/// Frosted glass with the sunset in the top right corner, as far as inside the edge.
private struct PanelGlass: View {
  private static let radius: CGFloat = 28
  private static let largestSunset: CGFloat = 240

  var body: some View {
    let shape = UnevenRoundedRectangle(
      topLeadingRadius: Self.radius, topTrailingRadius: Self.radius, style: .circular)
    ZStack {
      BlurView(intensity: 40, cornerRadius: Self.radius, corners: .top)
      Group {
        Theme.colors.panelGlass
        LinearFill(colors: [.white.opacity(0.07), .white.opacity(0)])
          .frame(height: 160)
          .frame(maxHeight: .infinity, alignment: .top)
        GeometryReader { glass in
          let side = min(glass.size.height, Self.largestSunset)
          SunsetCorner(size: side, radius: Self.radius)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
      }
      .clipShape(shape)
    }
  }
}

/// The dark card the panel is made of, with the little handle at the top. The content is
/// a column; the part that `scrolls()` gives way when the panel would get too tall.
struct PanelFrame<Content: View>: View {
  let fold: PanelFold
  @ViewBuilder let content: Content

  @Environment(\.windowHeight) private var windowHeight
  @GestureState private var touched = false

  var body: some View {
    // Border 1 and padding 20 at the sides; border 1 and padding 6 above, 20 below.
    CappedColumn(maxHeight: windowHeight * 0.55 - 27) {
      handle
      content
    }
    .padding(EdgeInsets(top: 7, leading: 21, bottom: 20, trailing: 21))
    .background {
      ZStack {
        PanelGlass()
          .padding(EdgeInsets(top: 1, leading: 1, bottom: 0, trailing: 1))
        PanelEdge(radius: 28).stroke(Theme.colors.border, lineWidth: 1)
      }
      // The map behind the panel must not get its touches.
      .contentShape(Rectangle())
      .onTapGesture {}
    }
  }

  /// A larger area than the handle itself, so it is easy to grab.
  private var handle: some View {
    Capsule(style: .circular)
      .fill(.white.opacity(0.35))
      .frame(width: 44, height: 5)
      .padding(.top, 4)
      .padding(.bottom, 14)
      .frame(maxWidth: .infinity)
      .contentShape(Rectangle())
      .gesture(
        // On screen, not in the panel: that moves with the finger.
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
          .updating($touched) { _, touched, _ in touched = true }
          .onChanged { fold.drag(translation: $0.translation, at: $0.time) }
          .onEnded { _ in fold.release() }
      )
      .onChange(of: touched) { if !touched { fold.cancelDrag() } }
      .accessibilityElement()
      .accessibilityLabel(t(.foldPanel))
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { fold.fold() }
  }
}

/// A big italic title with a cyan bar in front of it.
struct PanelTitle: View {
  let text: String

  var body: some View {
    YogaRow(spacing: 12) {
      RoundedRectangle(cornerRadius: 3, style: .circular)
        .fill(Theme.colors.cyan)
        .frame(width: 5, height: 30)
        .skewed(degrees: -16)
      Text(text).textStyle(Theme.type.title)
    }
    // Without `minWidth` a title that wraps is drawn with more room than it was measured
    // with, and runs past the edge of the panel.
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    .padding(.bottom, 8)
  }
}

/// The round colored icon in front of each point of the route. With `glowing` it gets a
/// neon glow in its own color.
struct RoundIcon<Content: View>: View {
  let color: Color
  var glowing = false
  @ViewBuilder let content: Content

  var body: some View {
    content
      .frame(width: 36, height: 36)
      .background {
        if glowing {
          Circle().fill(color).glow(color)
        } else {
          Circle().fill(color)
        }
      }
  }
}

/// A pill-shaped row: an icon, a text on one line, and what belongs on the right.
struct PillRow<Lead: View, Trail: View>: View {
  let text: String
  @ViewBuilder let icon: Lead
  @ViewBuilder let trailing: Trail

  var body: some View {
    HStack(spacing: 12) {
      icon
      Text(text)
        .textStyle(size: 18, color: Theme.colors.text)
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
      // Keeps its own width: the text gives way.
      trailing
        .fixedSize(horizontal: true, vertical: false)
    }
    // Inside the border of 1.
    .padding(EdgeInsets(top: 9, leading: 9, bottom: 9, trailing: 17))
    .background {
      // A light, see-through layer with a soft shine at the top, like glass.
      ZStack {
        LinearFill(colors: [.white.opacity(0.12), .white.opacity(0.02)])
          .clipShape(Capsule(style: .circular))
          .padding(1)
        Capsule(style: .circular).strokeBorder(Theme.colors.glassBorder, lineWidth: 1)
      }
    }
    .padding(.bottom, 8)
  }
}

/// A line of text that can be tapped.
struct LinkText: View {
  let key: TextKey

  var body: some View {
    Text(t(key)).textStyle(size: 16, color: Theme.colors.cyan)
  }
}

struct ErrorText: View {
  let key: TextKey

  var body: some View {
    Text(t(key))
      .textStyle(size: 15, color: Theme.colors.error)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, 6)
  }
}

struct HintText: View {
  let text: String

  var body: some View {
    Text(text).textStyle(Theme.type.hint).padding(.bottom, 4)
  }
}

extension View {
  /// `hitSlop` of the original: taps this far outside the view still count.
  func hitSlop(_ points: CGFloat) -> some View {
    padding(points).contentShape(Rectangle()).padding(-points)
  }
}
