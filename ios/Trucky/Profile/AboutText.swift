import SwiftUI

/// The about text of the profile, in UIKit's label: SwiftUI's `Text` moves a word down so
/// that the last line is not a single word, which the original does not.
struct AboutText: UIViewRepresentable {
  let text: String
  let color: Color
  @Environment(\.dynamicTypeSize) private var textSize

  func makeUIView(context: Context) -> UILabel {
    let label = UILabel()
    label.numberOfLines = 0
    label.lineBreakStrategy = []
    return label
  }

  func updateUIView(_ label: UILabel, context: Context) {
    label.font = .systemFont(ofSize: 15 * Trucky.textScale(UIContentSizeCategory(textSize)))
    label.textColor = UIColor(color)
    label.text = text
  }

  /// As wide as its longest line, within the room it gets.
  func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
    let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 10_000, height: 0)).width
    return uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
  }
}
