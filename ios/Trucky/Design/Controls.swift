import SwiftUI

/// A button that shows nothing while pressed, like most buttons of the original.
struct StillButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.contentShape(.rect)
  }
}

/// Options next to each other, like "Truck | Trailer". The chosen one is cyan.
struct Segmented: View {
  let options: [String]
  let selected: Int
  let onSelect: (Int) -> Void

  var body: some View {
    Glass {
      HStack(spacing: 0) {
        ForEach(options.indices, id: \.self) { index in
          let active = index == selected
          Button {
            onSelect(index)
          } label: {
            Text(options[index])
              .textStyle(
                size: 16, weight: .semibold,
                color: active ? Theme.colors.textOnAccent : Theme.colors.textMuted
              )
              .multilineTextAlignment(.center)
              .frame(maxWidth: .infinity)
              .frame(height: 40)
              .background {
                if active {
                  LinearFill(colors: Theme.gradients.cyan).clipShape(Capsule(style: .circular))
                }
              }
          }
          .buttonStyle(StillButtonStyle())
          .accessibilityAddTraits(active ? .isSelected : [])
        }
      }
      .padding(4)
    }
  }
}

/// A progress bar with a purple gradient, for XP. `progress` goes from 0 to 1.
struct ProgressBar: View {
  let progress: Double

  var body: some View {
    GeometryReader { area in
      let filled = area.size.width * (progress * 100).rounded() / 100
      let shape = RoundedRectangle(cornerRadius: 5, style: .circular)
      ZStack(alignment: .leading) {
        shape.fill(Theme.colors.input)
        // The glow lies on a layer of its own: the clipped fill cannot cast it.
        shape.fill(Theme.colors.purple)
          .frame(width: filled)
          .glow(Color(hex: 0xc77dff), opacity: 0.5, radius: 6)
        LinearFill(colors: Theme.gradients.purple, start: .leading, end: .trailing)
          .frame(width: filled)
          .clipShape(shape)
      }
    }
    .frame(height: 10)
  }
}

/// A small rounded label, like "Rare" or "Lv. 24".
struct Tag: View {
  let text: String
  let color: Color

  var body: some View {
    Text(text)
      .textStyle(size: 13, weight: .bold, color: Theme.colors.text)
      .padding(.horizontal, 10)
      .padding(.vertical, 3)
      .background(color, in: .rect(cornerRadius: 10, style: .circular))
  }
}
