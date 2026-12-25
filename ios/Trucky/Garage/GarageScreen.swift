import SwiftUI

/// The garage: your truck, what you can choose for it, and the button that saves that.
struct GarageScreen: View {
  enum Category: CaseIterable {
    case paint, livery, accessories, lights, wheels

    var icon: Icon.Name {
      switch self {
      case .paint: .spray
      case .livery: .paletteSwatchOutline
      case .accessories: .starFourPointsOutline
      case .lights: .lightbulbOutline
      case .wheels: .tire
      }
    }

    var text: TextKey {
      switch self {
      case .paint: .paint
      case .livery: .livery
      case .accessories: .accessories
      case .lights: .lights
      case .wheels: .wheels
      }
    }
  }

  private static let liveries: [(TruckLook.Livery, TextKey)] = [
    (.none, .liveryNone), (.stripes, .liveryStripes), (.flames, .liveryFlames),
    (.blotches, .liveryBlotches),
  ]

  private static let accessories: [(TruckLook.Accessory, Icon.Name, TextKey)] = [
    (.horns, .bullhornOutline, .horns), (.beacon, .alarmLightOutline, .beacon),
    (.lightBar, .carLightHigh, .lightBar), (.sunVisor, .sunglasses, .sunVisor),
    (.exhausts, .smoke, .exhausts), (.bullBar, .shieldCar, .bullBar),
    (.spoiler, .weatherWindy, .spoiler),
  ]

  private let store: GarageStore
  @State private var draft: GarageDraft
  /// Paint at each opening.
  @State private var category: Category

  init(store: GarageStore, category: Category = .paint) {
    self.store = store
    _category = State(initialValue: category)
    _draft = State(initialValue: GarageDraft(store.saved))
  }

  private var choices: GarageChoices { draft.choices }
  private var paint: Paint { Paint.named(choices.paint) }

  var body: some View {
    Screen(title: t(.tabGarage), dusk: true) {
      Showroom(look: choices.look)
      CategoryBar(
        categories: Category.allCases.map { ($0, $0.icon) }, active: category,
        onChange: { category = $0 }, label: { t($0.text) })
      switch category {
      case .paint: paints
      case .livery: liveries
      case .accessories: accessories
      case .lights: lights
      case .wheels: wheels
      }
    } footer: {
      saveButton
    }
  }

  private var saveButton: some View {
    let button = draft.button(saved: store.saved)
    return GradientButton(
      label: t(button == .saved ? .saved : .save),
      icon: button == .saved ? .checkBold : .contentSaveOutline,
      gradient: button == .quiet ? nil : Theme.gradients.cyan,
      outlineColor: Theme.colors.textMuted
    ) {
      draft.save(to: store)
    }
  }

  private func change<Value>(_ field: WritableKeyPath<GarageChoices, Value>, to value: Value) {
    draft.change { $0[keyPath: field] = value }
  }

  // MARK: - Paint

  /// Two rows: normal paint and shiny metallic paint.
  @ViewBuilder private var paints: some View {
    ForEach([false, true], id: \.self) { metallic in
      let row = Paint.all.filter { $0.metallic == metallic }
      OptionLabel(text: t(metallic ? .metallic : .paintNormal))
      SwatchRow(
        colors: row.map(\.color), active: row.firstIndex { $0.id == choices.paint } ?? -1,
        metallic: { _ in metallic }, name: { row[$0].name }
      ) {
        change(\.paint, to: row[$0].id)
      }
    }
    YogaRow(spacing: 10) {
      Text(paint.name)
        .textStyle(size: 18, weight: .semibold, color: Theme.colors.text)
      if paint.metallic {
        Tag(text: t(.rare), color: Theme.colors.purple)
        Text(t(.metallic))
          .textStyle(Theme.type.hint)
      }
    }
    // At the left edge; what does not fit runs off at the right, as in the original.
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
  }

  // MARK: - Livery

  /// A pattern painted on the cab, in a color.
  @ViewBuilder private var liveries: some View {
    TileRow {
      ForEach(Self.liveries, id: \.0) { livery, text in
        OptionTile(active: choices.livery == livery, label: t(text)) {
          change(\.livery, to: livery)
        } content: {
          LiveryPreview(livery: livery, paint: paint.color, color: choices.patternColor.color)
        }
      }
    }
    if choices.livery != .none {
      OptionLabel(text: t(.patternColor))
      let colors = PatternColor.allCases
      SwatchRow(
        colors: colors.map(\.color),
        active: colors.firstIndex(of: choices.patternColor) ?? -1,
        name: { t(.colorNumber, ["number": $0 + 1]) }
      ) {
        change(\.patternColor, to: colors[$0])
      }
    }
  }

  // MARK: - Accessories

  /// You can choose more than one.
  @ViewBuilder private var accessories: some View {
    TileGrid(items: Array(Self.accessories.indices)) { index in
      let (accessory, icon, text) = Self.accessories[index]
      let active = choices.accessories.contains(accessory)
      OptionTile(active: active, label: t(text), checked: active) {
        draft.toggle(accessory)
      } content: {
        Icon(icon, size: 30, color: active ? Theme.colors.cyan : Theme.colors.textMuted)
      }
    }
    Text(t(.chooseMore))
      .textStyle(Theme.type.hint)
  }

  // MARK: - Lights

  private static func text(of light: LightColor) -> TextKey {
    switch light {
    case .warm: .lightWarm
    case .cold: .lightCold
    case .white: .lightWhite
    case .blue: .lightBlue
    }
  }

  /// The color of the headlights, or off.
  private var lights: some View {
    TileRow {
      OptionTile(active: choices.light == nil, label: t(.lightsOff)) {
        change(\.light, to: nil)
      } content: {
        Icon(.lightbulbOffOutline, size: 28, color: Theme.colors.textMuted)
      }
      ForEach(LightColor.allCases, id: \.self) { light in
        OptionTile(active: choices.light == light, label: t(Self.text(of: light))) {
          change(\.light, to: light)
        } content: {
          Circle()
            .fill(Color(hex: light.color))
            .frame(width: 26, height: 26)
            .glow(Color(hex: light.color), opacity: 1, radius: 10)
        }
      }
    }
  }

  // MARK: - Wheels

  private static func text(of rims: TruckLook.Rims) -> TextKey {
    switch rims {
    case .steel: .rimSteel
    case .chrome: .rimChrome
    case .black: .rimBlack
    case .gold: .rimGold
    case .paint: .rimPaint
    }
  }

  private static func text(of tires: TruckLook.Tires) -> TextKey {
    switch tires {
    case .standard: .tireStandard
    case .whitewall: .tireWhitewall
    case .redLine: .tireRedLine
    case .neon: .tireNeon
    }
  }

  /// The rims without a color of their own have that of the cab.
  @ViewBuilder private var wheels: some View {
    OptionLabel(text: t(.rims))
    TileGrid(items: TruckLook.Rims.allCases) { rims in
      OptionTile(active: choices.rims == rims, label: t(Self.text(of: rims))) {
        change(\.rims, to: rims)
      } content: {
        WheelPreview(rim: rims.color ?? paint.color, line: choices.tires.lineColor)
      }
    }
    OptionLabel(text: t(.tires))
    TileGrid(items: TruckLook.Tires.allCases) { tires in
      OptionTile(active: choices.tires == tires, label: t(Self.text(of: tires))) {
        change(\.tires, to: tires)
      } content: {
        WheelPreview(
          rim: choices.rims.color ?? paint.color, line: tires.lineColor, glows: tires == .neon)
      }
    }
  }
}
