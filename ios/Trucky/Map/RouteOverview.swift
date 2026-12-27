import SwiftUI

/// The calculation of the route after a tap on "Start route".
@MainActor @Observable
final class StartRoute {
  private(set) var busy = false
  private(set) var failed = false

  /// `run` returns false when there is no route.
  func start(_ run: () async -> Bool) async {
    guard !busy else { return }
    busy = true
    failed = false
    let started = await run()
    busy = false
    failed = !started && !Task.isCancelled
  }
}

/// The first mode of the panel: start, stops and end point.
struct RouteOverview: View {
  let model: MapModel
  let fold: PanelFold
  let openTruckStops: () -> Void
  let openBreakSpots: () -> Void

  private static let field = "address"
  private static let startArea = "start"

  @State private var entry = AddressEntry()
  @FocusState private var typing: Bool

  var body: some View {
    PanelFrame(fold: fold) {
      PanelTitle(text: t(.routeTitle))
      // The negative margin and the padding give the glow of the icons room.
      ScrollView {
        VStack(alignment: .leading, spacing: 0) { rows }
          .padding(.horizontal, 12)
          // A tap that no button or field takes closes the keyboard.
          .contentShape(Rectangle())
          .onTapGesture { typing = false }
      }
      .scrollDismissesKeyboard(.immediately)
      .showsSuggestions(of: entry, at: Self.field)
      .scrolls(to: Self.startArea, for: model.shortPlaces)
      .padding(.horizontal, -12)
      .scrolls()
    }
  }

  @ViewBuilder private var rows: some View {
    label(.start)
    PillRow(text: t(.yourLocation)) {
      RoundIcon(color: Theme.colors.cyan, glowing: true) {
        Icon(.navigationVariantOutline, size: 18, color: Theme.colors.textOnAccent)
      }
    } trailing: {
    }

    label(.stops)
    if model.stops.isEmpty {
      HintText(text: t(.noStops))
    }
    let numbers = stopNumbers(model.stops)
    ForEach(Array(model.stops.enumerated()), id: \.element.id) { index, stop in
      stopRow(stop, number: numbers[index], first: index == 0)
    }
    AddressField(
      placeholder: .addStopPlaceholder, button: .add, entry: entry, typing: $typing,
      find: model.addStop
    )
    .id(Self.field)
    SuggestionList(entry: entry, suggestions: model.suggestions, find: model.addStop)
    GradientButton(label: t(.addBreak), icon: .pauseCircleOutline, action: openBreakSpots)
      .padding(.top, 10)

    label(.endPoint)
    if let destination = model.destination {
      PillRow(text: destination.name) {
        RoundIcon(color: Theme.colors.amber) {
          Icon(.coffeeOutline, size: 18, color: Theme.colors.textOnAccent)
        }
      } trailing: {
        Button(action: openTruckStops) {
          LinkText(key: .change).hitSlop(8)
        }
        .buttonStyle(StillButtonStyle())
      }
    } else {
      GradientButton(
        label: t(.chooseTruckStop), icon: .coffeeOutline, gradient: Theme.gradients.amber,
        action: openTruckStops)
    }

    // Once there is somewhere to go.
    if !model.stops.isEmpty || model.destination != nil {
      StartArea(model: model).id(Self.startArea)
    }
  }

  private func label(_ key: TextKey) -> some View {
    Text(t(key))
      .textStyle(Theme.type.label)
      .padding(.top, 16)
      .padding(.bottom, 8)
  }

  private func stopRow(_ stop: Place, number: Int?, first: Bool) -> some View {
    PillRow(text: number == nil ? "\(t(.breakLabel)) · \(stop.name)" : stop.name) {
      if let number {
        RoundIcon(color: Theme.colors.purple) {
          Text(verbatim: "\(number)")
            .textStyle(size: 16, weight: .bold, color: Theme.colors.textOnAccent)
        }
      } else {
        RoundIcon(color: Theme.colors.cyan) {
          Icon(.pause, size: 20, color: Theme.colors.textOnAccent)
        }
      }
    } trailing: {
      if !first {
        iconButton(.arrowUp, .moveUp) { model.moveStopUp(id: stop.id) }
      }
      iconButton(.close, .remove) { model.removeStop(id: stop.id) }
    }
  }

  /// A small round button, to move or remove a stop.
  private func iconButton(
    _ icon: Icon.Name, _ label: TextKey, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Icon(icon, size: 20, color: Theme.colors.textMuted)
        .frame(width: 32, height: 32)
        .background(Theme.colors.panel, in: Circle())
        .hitSlop(6)
    }
    .buttonStyle(StillButtonStyle())
    .accessibilityLabel(t(label))
  }
}

/// What the driver has to know before starting: which places the route does not come to.
private struct ShortPlaces: View {
  let places: [MapModel.ShortPlace]
  let busy: Bool
  let driveInto: (MapModel.ShortPlace) -> Void

  private static let shape = RoundedRectangle(cornerRadius: 18, style: .circular)

  var body: some View {
    VStack(spacing: 0) {
      ForEach(places) { place in
        if place != places.first {
          Theme.colors.border.frame(height: 1).padding(.leading, 45)
        }
        row(place)
      }
    }
    .background(Theme.colors.input, in: Self.shape)
    .overlay(Self.shape.strokeBorder(Theme.colors.amber, lineWidth: 1))
    .padding(.bottom, 12)
  }

  private func row(_ place: MapModel.ShortPlace) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Icon(.roadVariant, size: 22, color: Theme.colors.amber)
      VStack(alignment: .leading, spacing: 2) {
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: place.place.name)
            .textStyle(size: 16, color: Theme.colors.text)
            .lineLimit(1)
          Text(text(place)).textStyle(size: 14, color: Theme.colors.textMuted)
        }
        .accessibilityElement(children: .combine)
        if place.reason == .deadEnd, place.km > 0 {
          Button { driveInto(place) } label: {
            LinkText(key: .driveIntoDeadEnd).padding(.vertical, 8).contentShape(Rectangle())
          }
          .buttonStyle(StillButtonStyle())
          .disabled(busy)
        }
      }
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, 15)
    .padding(.vertical, 10)
  }

  private func text(_ place: MapModel.ShortPlace) -> String {
    guard place.km > 0 else { return t(.deadEndTurn) }
    // The number and its unit stay on one line.
    let distance = turnDistanceText(place.km).replacingOccurrences(of: " ", with: "\u{a0}")
    return t(place.reason == .closed ? .closedToTrucks : .deadEnd, ["distance": distance])
  }
}

private struct StartArea: View {
  let model: MapModel
  @State private var route = StartRoute()

  var body: some View {
    VStack(spacing: 0) {
      if !model.shortPlaces.isEmpty {
        ShortPlaces(places: model.shortPlaces, busy: route.busy) { place in
          Task { await route.start { await model.driveIntoDeadEnd(place.id) } }
        }
      }
      GradientButton(
        label: t(.startRoute), icon: .navigationVariant, gradient: Theme.gradients.cyan,
        busy: route.busy
      ) {
        Task { await route.start { await model.startRoute() } }
      }
      if route.failed {
        ErrorText(key: .routeError)
      }
    }
    .padding(.top, 20)
  }
}
