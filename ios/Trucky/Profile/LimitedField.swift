import SwiftUI

/// A text field of the settings that takes no more than `limit` (see `excess`). It is
/// UIKit's own, as in the original: SwiftUI's does not say when a word is being composed.
struct LimitedField: View {
  @Binding var text: String
  let placeholder: TextKey
  /// What screen readers call the field.
  let label: TextKey
  let limit: Int
  /// Grows with its text.
  var lines = false
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    let font = UIFont.systemFont(ofSize: 16 * Trucky.textScale(UIContentSizeCategory(textSize)))
    // Inside the border of 1.
    let shape = RoundedRectangle(cornerRadius: 24, style: .circular)
    Group {
      if lines {
        Lines(field: self, font: font)
      } else {
        Line(field: self, font: font)
      }
    }
    .background(Theme.colors.input, in: shape)
    .overlay(shape.strokeBorder(Theme.colors.border, lineWidth: 1).allowsHitTesting(false))
  }
}

/// The room around the text: the padding of the original and its border.
private let sides: CGFloat = 16 + 1
private let topAndBottom: CGFloat = 14 + 1

private struct Line: UIViewRepresentable {
  let field: LimitedField
  let font: UIFont

  final class Field: UITextField {
    /// The font the field was last given.
    var styled: UIFont?

    override func textRect(forBounds bounds: CGRect) -> CGRect {
      super.textRect(forBounds: bounds).insetBy(dx: sides, dy: 1)
    }

    override func editingRect(forBounds bounds: CGRect) -> CGRect {
      textRect(forBounds: bounds)
    }
  }

  final class Coordinator: NSObject, UITextFieldDelegate {
    var field: LimitedField

    init(_ field: LimitedField) { self.field = field }

    @objc func changed(_ view: UITextField) {
      shorten(view, to: field.limit)
      field.text = view.text ?? ""
    }

    func textFieldDidEndEditing(_ view: UITextField) { changed(view) }

    func textFieldShouldReturn(_ view: UITextField) -> Bool {
      view.resignFirstResponder()
    }
  }

  func makeCoordinator() -> Coordinator { Coordinator(field) }

  func makeUIView(context: Context) -> Field {
    let view = Field()
    view.delegate = context.coordinator
    view.addTarget(context.coordinator, action: #selector(Coordinator.changed), for: .editingChanged)
    view.textColor = UIColor(Theme.colors.text)
    view.keyboardAppearance = .dark
    view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return view
  }

  func updateUIView(_ view: Field, context: Context) {
    context.coordinator.field = field
    // Setting the font restyles all text, also a word that is being composed. Compared with
    // what was set: the field's own `font` can be another one for Japanese or emoji.
    if view.styled != font {
      view.styled = font
      view.font = font
      view.attributedPlaceholder = NSAttributedString(
        string: t(field.placeholder),
        attributes: [.foregroundColor: UIColor(Theme.colors.textMuted), .font: font])
    }
    view.accessibilityLabel = t(field.label)
    // Setting the text would end a word that is being composed.
    if view.markedTextRange == nil, view.text != field.text { view.text = field.text }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
    CGSize(
      width: proposal.replacingUnspecifiedDimensions().width,
      height: max(Theme.sizes.buttonHeight, font.lineHeight.rounded(.up) + 2))
  }
}

private struct Lines: UIViewRepresentable {
  let field: LimitedField
  let font: UIFont

  final class Field: UITextView {
    let placeholder = UILabel()
    /// The font the field was last given.
    var styled: UIFont?

    override func layoutSubviews() {
      super.layoutSubviews()
      let width = max(0, bounds.width - 2 * sides)
      let height = placeholder.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        .height
      placeholder.frame = CGRect(x: sides, y: topAndBottom, width: width, height: height)
    }
  }

  final class Coordinator: NSObject, UITextViewDelegate {
    var field: LimitedField

    init(_ field: LimitedField) { self.field = field }

    func textViewDidChange(_ view: UITextView) {
      shorten(view, to: field.limit)
      field.text = view.text
      (view as? Field)?.placeholder.isHidden = !view.text.isEmpty
    }

    func textViewDidEndEditing(_ view: UITextView) { textViewDidChange(view) }
  }

  func makeCoordinator() -> Coordinator { Coordinator(field) }

  func makeUIView(context: Context) -> Field {
    let view = Field()
    view.delegate = context.coordinator
    view.backgroundColor = .clear
    view.textColor = UIColor(Theme.colors.text)
    view.keyboardAppearance = .dark
    view.isScrollEnabled = false
    view.textContainer.lineFragmentPadding = 0
    view.textContainerInset = UIEdgeInsets(
      top: topAndBottom, left: sides, bottom: topAndBottom, right: sides)
    view.placeholder.numberOfLines = 0
    view.placeholder.textColor = UIColor(Theme.colors.textMuted)
    // The field itself says it.
    view.placeholder.isAccessibilityElement = false
    view.addSubview(view.placeholder)
    return view
  }

  func updateUIView(_ view: Field, context: Context) {
    context.coordinator.field = field
    // As in `Line`: only when it changes.
    if view.styled != font {
      view.styled = font
      view.font = font
      view.placeholder.font = font
    }
    view.placeholder.text = t(field.placeholder)
    view.accessibilityLabel = t(field.label)
    if view.markedTextRange == nil, view.text != field.text { view.text = field.text }
    view.placeholder.isHidden = !view.text.isEmpty
    view.setNeedsLayout()
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
    let width = proposal.replacingUnspecifiedDimensions().width
    var height = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
    // An empty field is as high as its example text needs, as in the original.
    if uiView.text.isEmpty {
      let room = CGSize(width: max(0, width - 2 * sides), height: .greatestFiniteMagnitude)
      height = max(height, uiView.placeholder.sizeThatFits(room).height + 2 * topAndBottom)
    }
    return CGSize(width: width, height: max(96, height))
  }
}
