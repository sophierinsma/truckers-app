import SwiftUI

/// The panel at the bottom of the map where you build your route. You can pull it down
/// with your finger: let go far enough down and it folds into a small floating card.
/// Swipe the card up to unfold it.
struct RoutePanel: View {
  let model: MapModel
  let truckStops: TruckStops
  /// The height of the panel or the card as laid out, without what moves it.
  let onHeight: (CGFloat) -> Void

  @State private var fold = PanelFold()

  var body: some View {
    Group {
      if fold.folded {
        FoldedCard(model: model, fold: fold)
          .modifier(Slide(fold: fold, offset: \.cardOffset))
      } else {
        OpenPanel(model: model, truckStops: truckStops, fold: fold)
          .onGeometryChange(for: CGFloat.self, of: \.size.height) { fold.panelHeight = $0 }
          .modifier(Slide(fold: fold, offset: \.panelOffset))
      }
    }
    .onGeometryChange(for: CGFloat.self, of: \.size.height, action: onHeight)
  }
}

/// Moves what folds. On its own, so a finger moves it without laying out what is in it.
private struct Slide: ViewModifier {
  let fold: PanelFold
  let offset: KeyPath<PanelFold, CGFloat>

  func body(content: Content) -> some View {
    content
      .offset(y: fold[keyPath: offset])
      .onAppear { fold.appeared() }
  }
}

/// The unfolded panel in one of its three modes. It is made anew on each unfold, so it
/// starts with the route and empty fields.
private struct OpenPanel: View {
  private enum Mode { case route, endPoint, rest }

  let model: MapModel
  let truckStops: TruckStops
  let fold: PanelFold

  @State private var mode = Mode.route

  var body: some View {
    switch mode {
    case .route:
      RouteOverview(
        model: model, fold: fold, openTruckStops: { mode = .endPoint },
        openBreakSpots: { mode = .rest })
    case .endPoint:
      list(.truckStopsNearby) {
        model.chooseDestination($0)
      } chooseAddress: {
        await model.chooseDestination(address: $0)
      }
    case .rest:
      list(.chooseBreakSpot) {
        model.addBreak($0)
      } chooseAddress: {
        await model.addBreak(address: $0)
      }
    }
  }

  private func list(
    _ title: TextKey, choose: @escaping (Place) -> Void,
    chooseAddress: @escaping (Address) async -> AddressSearch
  ) -> some View {
    TruckStopList(
      title: title, model: model, truckStops: truckStops, fold: fold,
      choose: {
        choose($0)
        mode = .route
      },
      chooseAddress: {
        let result = await chooseAddress($0)
        if result == .found { mode = .route }
        return result
      },
      back: { mode = .route })
  }
}

/// The small floating glass card of the folded panel.
private struct FoldedCard: View {
  let model: MapModel
  let fold: PanelFold

  @GestureState private var touched = false
  /// Where the card is on screen, without its margins.
  @State private var card = CGRect.zero

  private var hasRoute: Bool { !model.stops.isEmpty || model.destination != nil }

  var body: some View {
    // In the original the glass has the top corners of the big panel, inside an edge of 24.
    Glass(
      radius: 24, topRadius: 28, blur: 30, shine: [.white.opacity(0.14), .white.opacity(0)]
    ) {
      HStack(spacing: 12) {
        Button(action: fold.unfold) {
          NoHeightWithoutRoom { title }
            // Only the room that is left: a title too wide for it wraps, as in the
            // original, and does not widen the card.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(StillButtonStyle())
        GradientButton(
          label: t(hasRoute ? .editRoute : .addStops), icon: hasRoute ? .pencilOutline : .plus,
          gradient: Theme.gradients.cyan, small: true, action: fold.unfold
        )
        .fixedSize(horizontal: true, vertical: false)
      }
      // A button too wide for the card runs off at its right, as in the original.
      .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
      .padding(EdgeInsets(top: 12, leading: 18, bottom: 12, trailing: 12))
    }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { card = $0 }
    .padding(.horizontal, 12)
    .padding(.bottom, 12)
    .contentShape(Rectangle())
    .highPriorityGesture(
      DragGesture(minimumDistance: 8, coordinateSpace: .global)
        .updating($touched) { _, touched, _ in touched = true }
        .onChanged { fold.drag(translation: $0.translation, at: $0.time) }
        .onEnded { fold.release(onCard: card.contains($0.location)) }
    )
    .onChange(of: touched) { if !touched { fold.cancelDrag() } }
  }

  private var title: some View {
    var style = Theme.type.title
    style.size = 20
    return VStack(alignment: .leading, spacing: 0) {
      YogaRow(spacing: 10) {
        RoundedRectangle(cornerRadius: 2, style: .circular)
          .fill(Theme.colors.cyan)
          .frame(width: 4, height: 22)
          .skewed(degrees: -16)
        Text(t(.routeTitle)).textStyle(style)
      }
      if !model.stops.isEmpty {
        HintText(text: t(.stopsCount, ["count": model.stops.count]))
      }
    }
  }
}
