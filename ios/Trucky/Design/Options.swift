import SwiftUI

// The parts for choosing things, used in the garage and the avatar picker: a bar with
// categories, square tiles in rows of four, and rows of color swatches.

/// The categories in a glass bar: an icon with a name under it.
struct CategoryBar<Key: Hashable>: View {
  let categories: [(Key, Icon.Name)]
  let active: Key
  let onChange: (Key) -> Void
  let label: (Key) -> String

  var body: some View {
    Glass(radius: 22) {
      HStack(spacing: 4) {
        ForEach(categories, id: \.0) { key, icon in
          let chosen = key == active
          let color = chosen ? Theme.colors.cyan : Theme.colors.textMuted
          let shape = RoundedRectangle(cornerRadius: 16, style: .circular)
          Button {
            onChange(key)
          } label: {
            VStack(spacing: 0) {
              Icon(icon, size: 24, color: color)
              Text(label(key))
                .textStyle(size: 11, color: color)
                .lineLimit(1)
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(1)
            .background {
              if chosen {
                shape.fill(Color(hex: 0x33e3fc, opacity: 0.08))
                shape.strokeBorder(Theme.colors.cyan, lineWidth: 1)
              }
            }
          }
          .buttonStyle(StillButtonStyle())
          .accessibilityAddTraits(chosen ? .isSelected : [])
        }
      }
      .exactlyOfferedWidth()
      .padding(6)
    }
  }
}

/// A row of swatches that you swipe sideways, running to the edges of the screen (it
/// reaches 16 points past its place on both sides) so you can see there is more.
struct SwatchRow: View {
  let colors: [UInt32]
  let active: Int
  /// Which swatches get the shiny metallic look.
  var metallic: (Int) -> Bool = { _ in false }
  /// What screen readers say for a swatch.
  let name: (Int) -> String
  let onChange: (Int) -> Void

  var body: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 12) {
        ForEach(colors.indices, id: \.self) { index in
          Swatch(color: colors[index], metallic: metallic(index), active: index == active) {
            onChange(index)
          }
          .accessibilityLabel(name(index))
        }
      }
      .padding(.horizontal, 22)
      // Room for the glow of the chosen swatch.
      .padding(.vertical, 8)
    }
    .scrollIndicators(.hidden)
    .padding(.horizontal, -16)
  }
}

/// A tilted color swatch. Metallic ones get a shiny gradient, normal ones are flat.
struct Swatch: View {
  let color: UInt32
  var metallic = false
  let active: Bool
  let action: () -> Void

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .circular)
    let border: CGFloat = active ? 3 : 0
    Button(action: action) {
      ZStack {
        shape.fill(Color(hex: color))
        if metallic {
          // Light in the top left, a shine across the middle, darker bottom right.
          LinearFill(
            colors: [0.45, 0, -0.15, 0.25, -0.4].map { Color(hex: shade(color, $0)) },
            locations: [0, 0.35, 0.55, 0.65, 1], start: .topLeading, end: .bottomTrailing
          )
          .clipShape(shape)
          .padding(border)
        }
        if active {
          shape.strokeBorder(Theme.colors.cyan, lineWidth: border)
        }
      }
      .frame(width: 58, height: 52)
      .compositingGroup()
      .glow(Theme.colors.cyan, opacity: active ? 0.8 : 0, radius: 8)
      .skewed(degrees: -12)
      // The check mark stands up straight.
      .overlay {
        if active {
          Icon(
            .checkBold, size: 22,
            color: isLight(color) ? Theme.colors.textOnAccent : Theme.colors.text)
        }
      }
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityAddTraits(active ? .isSelected : [])
  }
}

/// A square glass tile with something on top and, if wanted, a name below. It takes an
/// equal part of its row.
struct OptionTile<Content: View>: View {
  let active: Bool
  var label: String?
  var checked = false
  let action: () -> Void
  @ViewBuilder let content: Content

  private var border: CGFloat { active ? 2 : 1 }

  var body: some View {
    Button(action: action) {
      VStack(spacing: 6) {
        Glass(
          radius: Theme.sizes.tileRadius,
          borderColor: active ? Theme.colors.cyan : Theme.colors.glassBorder,
          borderWidth: border
        ) {
          Color.clear
            .overlay { content }
            .overlay(alignment: .topTrailing) {
              if checked { checkBadge }
            }
            // As `overflow: 'hidden'` of the original: at the inside of the border. The
            // content only: a mask around the whole tile would break its blur.
            .clipShape(.rect(cornerRadius: Theme.sizes.tileRadius - border, style: .circular))
        }
        .aspectRatio(1, contentMode: .fit)

        if let label {
          Text(label)
            .textStyle(size: 12, color: active ? Theme.colors.text : Theme.colors.textMuted)
            .lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityAddTraits(active ? .isSelected : [])
  }

  private var checkBadge: some View {
    Icon(.checkBold, size: 12, color: Theme.colors.textOnAccent)
      .frame(width: 18, height: 18)
      .background(Theme.colors.cyan, in: .circle)
      .padding(6)
  }
}

/// Tiles of equal width next to each other.
struct TileRow<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    HStack(alignment: .top, spacing: 10) { content }
      .exactlyOfferedWidth()
  }
}

/// The items in rows of four, `nil` where the last row is not full.
func rowsOfFour<Item>(_ items: [Item]) -> [[Item?]] {
  stride(from: 0, to: items.count, by: 4).map { start in
    (start..<start + 4).map { $0 < items.count ? items[$0] : nil }
  }
}

/// Tiles in rows of four, so the names still fit under them. A shorter last row gets
/// empty places, so all tiles have the same size. The rows are spaced by the stack
/// around the grid, as in the original.
struct TileGrid<Item: Hashable, Tile: View>: View {
  let items: [Item]
  @ViewBuilder let tile: (Item) -> Tile

  var body: some View {
    let rows = rowsOfFour(items)
    ForEach(rows.indices, id: \.self) { row in
      TileRow {
        ForEach(0..<4, id: \.self) { column in
          if let item = rows[row][column] {
            tile(item)
          } else {
            Color.clear.frame(maxWidth: .infinity).frame(height: 0)
          }
        }
      }
    }
  }
}

/// A heading above a group of options.
struct OptionLabel: View {
  let text: String

  var body: some View {
    Text(text)
      .textStyle(Theme.type.label)
      .frame(maxWidth: .infinity, alignment: .leading)
  }
}

extension View {
  /// Equal parts of a row are rounded to whole pixels, so together they can ask for a
  /// third of a point more than there is, which would widen the whole screen.
  fileprivate func exactlyOfferedWidth() -> some View {
    frame(minWidth: 0, maxWidth: .infinity)
  }
}
