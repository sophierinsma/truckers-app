import SwiftUI

/// A full screen with a title at the top and content that scrolls below it. `footer` stays
/// fixed at the bottom (for example a save button); `headerRight` is something small on
/// the right of the title. With `dusk` the screen gets a soft purple glow at the top.
/// The parts of the content are 16 points apart and as wide as the screen minus 16.
struct Screen<Content: View, Footer: View, HeaderRight: View>: View {
  let title: String
  var dusk = false
  @ViewBuilder let content: Content
  @ViewBuilder var footer: Footer
  @ViewBuilder var headerRight: HeaderRight

  var body: some View {
    VStack(spacing: 0) {
      header
      ScrollView {
        VStack(alignment: .leading, spacing: 16) { content }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(16)
          .padding(.bottom, 16)
      }
      if Footer.self != EmptyView.self {
        footer
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
      }
    }
    .background(Theme.colors.background.ignoresSafeArea())
    .overlay {
      // On top of everything (taps go through), so it also blends over a 3D garage.
      if dusk {
        VStack(spacing: 0) {
          LinearFill(
            colors: [
              Color(hex: 0x7b2cbf, opacity: 0.28), Color(hex: 0xff4878, opacity: 0.08),
              Color(hex: 0x091224, opacity: 0),
            ],
            locations: [0, 0.45, 1]
          )
          .frame(height: 260)
          Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
      }
    }
  }

  private var header: some View {
    YogaRow(spacing: 10) {
      // The slanted cyan bar and italic title, like the Trucky logo.
      RoundedRectangle(cornerRadius: 3, style: .circular)
        .fill(Theme.colors.cyan)
        .frame(width: 5, height: 24)
        .skewed(degrees: -16)
      Text(title)
        .textStyle(size: 22, weight: .heavy, italic: true, color: Theme.colors.text)
      // Says that this screen is only a design preview for now.
      Text(t(.preview))
        .textStyle(
          TextStyle(size: 11, weight: .bold, color: Theme.colors.amber, uppercase: true)
        )
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .overlay {
          RoundedRectangle(cornerRadius: 10, style: .circular)
            .strokeBorder(Theme.colors.amber, lineWidth: 1)
        }
    }
    // As wide as the screen whatever the row needs: it hangs out on both sides.
    .frame(minWidth: 0, maxWidth: .infinity)
    .padding(.vertical, 12)
    .overlay(alignment: .trailing) { headerRight.padding(.trailing, 16) }
  }
}

extension Screen where Footer == EmptyView, HeaderRight == EmptyView {
  init(title: String, dusk: Bool = false, @ViewBuilder content: () -> Content) {
    self.init(
      title: title, dusk: dusk, content: content, footer: { EmptyView() },
      headerRight: { EmptyView() })
  }
}

extension Screen where Footer == EmptyView {
  init(
    title: String, dusk: Bool = false, @ViewBuilder content: () -> Content,
    @ViewBuilder headerRight: () -> HeaderRight
  ) {
    self.init(
      title: title, dusk: dusk, content: content, footer: { EmptyView() },
      headerRight: headerRight)
  }
}

extension Screen where HeaderRight == EmptyView {
  init(
    title: String, dusk: Bool = false, @ViewBuilder content: () -> Content,
    @ViewBuilder footer: () -> Footer
  ) {
    self.init(
      title: title, dusk: dusk, content: content, footer: footer,
      headerRight: { EmptyView() })
  }
}
