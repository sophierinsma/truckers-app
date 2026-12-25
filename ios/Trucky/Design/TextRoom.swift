import SwiftUI

// How the original (React Native, laid out by Yoga) gives its texts room, where SwiftUI
// does it another way. It shows with the larger text sizes of the phone.

/// The box of a text: once it wraps, it is as wide as the room it had, so its lines start
/// at the edge of that room and not at that of the longest line.
struct TextBox: Layout {
  var alignment: TextAlignment

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let text = subviews.first else { return .zero }
    let size = text.sizeThatFits(proposal)
    let wrapped = size.height > text.sizeThatFits(.unspecified).height + 0.5
    guard wrapped, let room = proposal.width, room > 0, room < .infinity else { return size }
    return CGSize(width: room, height: size.height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let anchor: UnitPoint =
      switch alignment {
      case .leading: .topLeading
      case .center: .top
      case .trailing: .topTrailing
      }
    let x = bounds.minX + bounds.width * anchor.x
    subviews.first?.place(
      at: CGPoint(x: x, y: bounds.minY), anchor: anchor, proposal: ProposedViewSize(bounds.size))
  }
}

/// Texts that got no room at all take no height either. SwiftUI would put each letter on a
/// line of its own.
struct NoHeightWithoutRoom: Layout {
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    if let room = proposal.width, room <= 0 { return .zero }
    return subviews.first?.sizeThatFits(proposal) ?? .zero
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews.first?.place(
      at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: proposal)
  }
}

/// A row that does not squeeze what is in it: each part may be as wide as the whole row.
/// What does not fit hangs out evenly on both sides (center the row in its room).
struct YogaRow: Layout {
  var spacing: CGFloat

  private func sizes(_ room: ProposedViewSize, _ subviews: Subviews) -> [CGSize] {
    subviews.map { $0.sizeThatFits(ProposedViewSize(width: room.width, height: nil)) }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let sizes = sizes(proposal, subviews)
    let gaps = spacing * CGFloat(max(sizes.count - 1, 0))
    return CGSize(
      width: sizes.reduce(gaps) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    var x = bounds.minX
    for (part, size) in zip(subviews, sizes(proposal, subviews)) {
      part.place(
        at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: ProposedViewSize(size))
      x += size.width + spacing
    }
  }
}

/// A text in the middle of its box, on the whole pixel to the top left, where the original
/// puts it. SwiftUI takes the nearest one.
struct MiddleText: Layout {
  var displayScale: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    proposal.replacingUnspecifiedDimensions()
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    guard let text = subviews.first else { return }
    let size = text.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
    // A little off, so a whole number stays one.
    func start(_ room: CGFloat) -> CGFloat {
      (room / 2 * displayScale + 0.001).rounded(.down) / displayScale
    }
    text.place(
      at: CGPoint(
        x: bounds.minX + start(bounds.width - size.width),
        y: bounds.minY + start(bounds.height - size.height)),
      proposal: ProposedViewSize(size))
  }
}
