import SwiftUI

/// Your cabin. A preview: later it becomes a 3D cabin you can look around in.
struct CabinScreen: View {
  /// Forgotten when you leave the tab.
  @State private var choice: CabinChoice

  init(choice: CabinChoice = CabinChoice()) {
    _choice = State(initialValue: choice)
  }

  var body: some View {
    Screen(title: t(.myCabin), dusk: true) {
      CabinView()
      // Three in a row, each 31% of the width.
      WrappingColumns(fraction: 0.31, spacing: 10) {
        ForEach(CabinItem.allCases, id: \.self) { item in tile(item) }
      }
    }
  }

  private func tile(_ item: CabinItem) -> some View {
    let active = choice.item == item
    return Button {
      choice.tap(item)
    } label: {
      Glass(
        radius: Theme.sizes.tileRadius,
        borderColor: active ? Theme.colors.amber : Theme.colors.glassBorder,
        borderWidth: active ? 2 : 1
      ) {
        VStack(spacing: 0) {
          Icon(item.icon, size: 30, color: active ? Theme.colors.amber : Theme.colors.textMuted)
          Text(t(item.text))
            .textStyle(size: 13, color: active ? Theme.colors.text : Theme.colors.textMuted)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
      }
      .background {
        if active { OuterGlow() }
      }
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityAddTraits(active ? .isSelected : [])
  }
}

/// The glow around the chosen item. Only around it: the original shows none through its glass.
private struct OuterGlow: View {
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: Theme.sizes.tileRadius, style: .circular)
    shape
      .fill(Theme.colors.amber)
      .glow(Theme.colors.amber)
      .mask {
        Rectangle()
          // Room for the glow.
          .padding(-30)
          .overlay { shape.blendMode(.destinationOut) }
          .compositingGroup()
      }
  }
}

/// A wrapping row of columns that are all a part of its width. Each keeps its own height.
private struct WrappingColumns: Layout {
  let fraction: CGFloat
  let spacing: CGFloat

  private func frames(width: CGFloat, _ subviews: Subviews) -> [CGRect] {
    let column = width * fraction
    let perRow = max(1, Int((width + spacing) / (column + spacing)))
    var frames: [CGRect] = []
    var y: CGFloat = 0
    for start in stride(from: 0, to: subviews.count, by: perRow) {
      var height: CGFloat = 0
      for (place, index) in (start..<min(start + perRow, subviews.count)).enumerated() {
        let size = subviews[index].sizeThatFits(ProposedViewSize(width: column, height: nil))
        frames.append(
          CGRect(x: CGFloat(place) * (column + spacing), y: y, width: column, height: size.height))
        height = max(height, size.height)
      }
      y += height + spacing
    }
    return frames
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let width = proposal.replacingUnspecifiedDimensions().width
    let height = frames(width: width, subviews).map(\.maxY).max() ?? 0
    return CGSize(width: width, height: height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (part, frame) in zip(subviews, frames(width: bounds.width, subviews)) {
      part.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
        proposal: ProposedViewSize(frame.size))
    }
  }
}
