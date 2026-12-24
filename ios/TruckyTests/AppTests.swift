import MapKit
import SwiftUI
import Testing
@testable import Trucky

// The start of the app.

@MainActor @Test func theMapModelIsMadeOnce() {
  #expect(RootView().map === RootView().map)
}

// The tests run inside the app: it must not load map tiles or ask for the location.
@Test func theAppShowsNothingWhileItRunsTests() {
  #expect(TruckyApp.runsTests)
}

// A route can still be on its way when the driver looks at another tab.
@Test(arguments: Trucky.Tab.allCases) func drivingShowsTheMapTab(tab: Trucky.Tab) {
  #expect(tab.after(driving: true) == .map)
  #expect(tab.after(driving: false) == tab)
}
