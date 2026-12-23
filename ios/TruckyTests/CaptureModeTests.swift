import Foundation
import Testing
@testable import Trucky

@Test func withoutOptionsNothingIsFaked() {
  let mode = CaptureMode(arguments: ["Trucky", "-AppleLanguages", "(nl)"])
  #expect(mode.fixtures == nil && mode.still == nil && mode.drivenKm == nil)
  #expect(mode.fail.isEmpty && mode.empty.isEmpty && mode.slow.isEmpty)
}

@Test func readsTheOptionsOfTheCaptures() {
  let mode = CaptureMode(arguments: [
    "Trucky", "-fixtures", "/tmp/some folder", "-still", "0.6", "-drivenKm", "999.0",
    "-empty", "photon", "-slow", "location",
  ])
  #expect(mode.fixtures?.path == "/tmp/some folder")
  #expect(mode.still == 0.6)
  #expect(mode.drivenKm == 999)
  #expect(mode.empty == ["photon"])
  #expect(mode.slow == ["location"])
}

// UserDefaults would keep only the last one.
@Test func aRepeatedOptionKeepsEveryService() {
  let mode = CaptureMode(arguments: ["Trucky", "-fail", "truck-stops", "-fail", "overpass"])
  #expect(mode.fail == ["truck-stops", "overpass"])
}

@Test func anOptionWithoutAValueIsIgnored() {
  let mode = CaptureMode(arguments: ["Trucky", "-still", "soon", "-fail"])
  #expect(mode.still == nil && mode.fail.isEmpty)
}
