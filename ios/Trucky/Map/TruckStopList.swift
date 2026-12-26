import SwiftUI

/// As `toFixed(1)` of the original writes it, with a point in every language.
func distanceText(_ km: Double) -> String {
  // A number exactly halfway goes up there and to the even digit in `String(format:)`.
  // Only quarters can be exactly halfway.
  let halfway = (km * 4).rounded() == km * 4 && (km * 2).rounded() != km * 2
  return String(format: "%.1f km", halfway ? (km * 10).rounded(.up) / 10 : km)
}

/// The search for truck stops of one opened list.
@MainActor @Observable
final class TruckStopSearch {
  enum State: Equatable { case searching, found([Place]), failed }

  private(set) var state = State.searching

  /// A cancelled search changes nothing more. Without a point there is nothing to search.
  func run(near point: Coordinate?, in truckStops: TruckStops) async {
    guard let point else { return }
    state = .searching
    do {
      let places = try await truckStops.near(point)
      guard !Task.isCancelled else { return }
      state = .found(places)
    } catch {
      guard !Task.isCancelled else { return }
      state = .failed
    }
  }
}

/// The other two modes of the panel: choosing a truck stop, for the end point or a break.
struct TruckStopList: View {
  let title: TextKey
  let model: MapModel
  let truckStops: TruckStops
  let fold: PanelFold
  let choose: (Place) -> Void
  let chooseAddress: (Address) async -> AddressSearch
  let back: () -> Void

  private static let top = "suggestions"

  @State private var search = TruckStopSearch()
  /// Counts the attempts; "Try again" starts a new search.
  @State private var attempt = 0
  @State private var entry = AddressEntry()
  @FocusState private var typing: Bool

  private struct Question: Equatable {
    var near: Coordinate?
    var attempt: Int
  }

  var body: some View {
    PanelFrame(fold: fold) {
      backButton
      PanelTitle(text: t(title))
      // For places that are not in the list.
      AddressField(
        placeholder: .endPointPlaceholder, button: .choose, entry: entry, typing: $typing,
        find: chooseAddress)
      Color.clear.frame(height: 8)
      // The places offered come first.
      if entry.suggestions.isEmpty { status }
      ScrollView {
        VStack(spacing: 0) {
          SuggestionList(entry: entry, suggestions: model.suggestions, find: chooseAddress)
            .id(Self.top)
          if case .found(let places) = search.state {
            ForEach(places) { row($0) }
          }
        }
        .padding(.horizontal, 12)
        // With the keyboard open a tap between or beside the rows closes it too.
        .contentShape(Rectangle())
        .onTapGesture { typing = false }
      }
      .scrollDismissesKeyboard(.never)
      .showsSuggestions(of: entry, at: Self.top)
      .padding(.horizontal, -12)
      .scrolls()
    }
    .task(id: Question(near: model.searchCenter, attempt: attempt)) {
      await search.run(near: model.searchCenter, in: truckStops)
    }
  }

  private var backButton: some View {
    Button(action: back) {
      HStack(spacing: 0) {
        Icon(.chevronLeft, size: 22, color: Theme.colors.cyan)
        LinkText(key: .back)
      }
      // The whole row reacts, as in the original.
      .frame(maxWidth: .infinity, alignment: .leading)
      .hitSlop(8)
    }
    .buttonStyle(StillButtonStyle())
    .padding(.bottom, 8)
  }

  @ViewBuilder private var status: some View {
    switch search.state {
    case .failed:
      ErrorText(key: .truckStopsError)
      Button {
        attempt += 1
      } label: {
        // The margin above belongs to the button in the original.
        LinkText(key: .tryAgain)
          .padding(.top, 8)
          .frame(maxWidth: .infinity, alignment: .leading)
          .hitSlop(8)
      }
      .buttonStyle(StillButtonStyle())
    case .searching:
      HStack(spacing: 10) {
        ProgressView().tint(Theme.colors.cyan)
        HintText(text: t(.searchingTruckStops))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    case .found(let places):
      if places.isEmpty {
        HintText(text: t(.noTruckStops))
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
  }

  private func row(_ place: Place) -> some View {
    Button {
      // With the keyboard open, a tap on the list only closes it, as in the original.
      if typing { typing = false } else { choose(place) }
    } label: {
      PillRow(text: place.name) {
        RoundIcon(color: Theme.colors.amber) {
          Icon(.coffeeOutline, size: 18, color: Theme.colors.textOnAccent)
        }
      } trailing: {
        if let center = model.searchCenter {
          Text(verbatim: distanceText(distanceKm(center, place.coordinate)))
            .textStyle(size: 15, color: Theme.colors.textMuted)
        }
      }
    }
    .buttonStyle(StillButtonStyle())
  }
}
