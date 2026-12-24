import Testing
@testable import Trucky

// What src/mock/previewData.ts says about the season, and CabinScreen.tsx about the cabin.

@Test func theExampleSeason() {
  #expect(PreviewData.Season.number == 1)
  #expect(PreviewData.Season.daysLeft == 34)
}

@Test func theExampleRewards() {
  let rewards = PreviewData.rewards
  #expect(rewards.map(\.level) == [23, 24, 25])
  #expect(rewards.map(\.unlocked) == [true, true, false])
  #expect(rewards.map(\.free) == [.carLightHigh, .paletteSwatchOutline, .tire])
  #expect(rewards.map(\.premium) == [.bullhornOutline, .truckOutline, .starCircleOutline])
}

@Test func theThingsInTheCabinInOrder() {
  #expect(CabinItem.allCases.map(\.text) == [.seat, .dashboard, .bedding, .lights, .plushies, .flags])
  #expect(
    CabinItem.allCases.map(\.icon) == [
      .seatOutline, .speedometer, .bedOutline, .lightbulbOnOutline, .teddyBear,
      .flagVariantOutline,
    ])
}

@Test func tappingAnItemChoosesItAndTappingAgainKeepsIt() {
  var choice = CabinChoice()
  #expect(choice.item == nil)
  choice.tap(.bedding)
  #expect(choice.item == .bedding)
  choice.tap(.bedding)
  #expect(choice.item == .bedding)
  choice.tap(.flags)
  #expect(choice.item == .flags)
}
