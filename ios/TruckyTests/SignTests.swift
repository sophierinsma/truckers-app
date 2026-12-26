import SwiftUI
import Testing
@testable import Trucky

// The next turn, the speed limit and the speed over the map while driving.

@Test(arguments: [
  (0, "0 m"), (-1, "0 m"), (0.004, "0 m"), (0.006, "10 m"), (0.123, "120 m"), (0.294, "290 m"),
  (0.31, "300 m"), (0.33, "350 m"), (0.974, "950 m"), (0.98, "1.0 km"), (1.44, "1.4 km"),
  (9.94, "9.9 km"), (9.97, "10 km"), (128.6, "129 km"),
] as [(Double, String)]) func howFarTheNextTurnIs(km: Double, text: String) {
  #expect(turnDistanceText(km) == text)
}

@MainActor @Test(arguments: [
  (50, 50, false), (50.4, 50, false), (50.6, 50, true), (81, 80, true), (200, nil, false),
  (nil, 50, false),
] as [(Double?, Double?, Bool)]) func redOnlyAboveTheLimit(speed: Double?, limit: Double?, red: Bool) {
  #expect(SpeedSigns.isTooFast(speed, limit: limit) == red)
}

// The arrow goes the way of the turn, inside its square.
@MainActor @Test(arguments: [-180, -135, -90, -45, 0, 45, 90, 135, 180] as [Double])
func theArrowGoesTheWayOfTheTurn(degrees: Double) throws {
  for kind in [Maneuver.Kind.turn(degrees), .roundabout(exit: 2)] {
    let (shaft, head) = TurnArrow.lines(kind, degrees)
    let all = shaft.flatMap { $0 } + head
    // Half of the line lies outside its points.
    #expect(all.allSatisfy { (0.05...0.95).contains($0.x) && (0.02...0.95).contains($0.y) }, "\(all)")
    let start = try #require(shaft.first?.first), tip = head[1]
    #expect(start.y > 0.9 && shaft.last?.last == tip)
    if case .turn = kind, abs(degrees) < 160 {
      #expect((tip.x - start.x) * degrees > 0 || degrees == 0)
    }
  }
}

@MainActor private func height(_ view: some View, width: CGFloat) -> CGFloat {
  UIHostingController(rootView: view.frame(width: width))
    .sizeThatFits(in: CGSize(width: width, height: 1000)).height
}

// The longest texts of the server on the narrowest iPhone: the road must stay in sight.
@MainActor @Test(arguments: [DynamicTypeSize.large, .xxxLarge])
func theDirectionsStayInTheirCard(size: DynamicTypeSize) {
  func card(_ text: String) -> some View {
    DirectionsCard(
      kind: .turn(90), degrees: 90, distance: "950 m", text: text, spoken: ""
    )
    .dynamicTypeSize(size)
  }
  let short = height(card("A6"), width: 343)
  let long = height(
    card("A27: Lelystad, Almere, Almere Hout, Zeewolde, Harderwijk, Kampen, Zwolle"), width: 343)
  #expect(short >= 86 && short < 120, "\(short)")
  #expect(long < 170, "\(long)")
}
