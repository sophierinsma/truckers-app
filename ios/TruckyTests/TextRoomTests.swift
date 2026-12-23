import SwiftUI
import Testing
@testable import Trucky

@MainActor private func box(_ view: some View, width: CGFloat = 1000, height: CGFloat = 1000) -> CGSize {
  UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: height))
}

private let word = Text(verbatim: "Season")

@MainActor @Test func aTextThatFitsIsAsWideAsItsLetters() {
  #expect(box(word.textStyle(size: 20)).width < 100)
}

// The original never cuts a text off because its box is low.
@MainActor @Test func aLowBoxDoesNotCutAText() {
  let free = box(word.textStyle(size: 20), width: 30)
  #expect(free.height > 40)
  #expect(box(word.textStyle(size: 20), width: 30, height: 10) == free)
}

// The original: once a text wraps, its box is as wide as the room it had.
@MainActor @Test func aWrappedTextFillsItsRoom() {
  #expect(box(word.textStyle(size: 20), width: 45).width == 45)
}

@MainActor @Test func aTextOfOneLineIsStillCutShort() {
  let one = box(word.textStyle(size: 20).lineLimit(1), width: 30)
  #expect(one.height < 30 && one.width <= 30)
}

// A row of the original does not squeeze its texts: each may be as wide as the whole row,
// and the row hangs out on both sides.
@MainActor @Test func aRowDoesNotSqueezeItsTexts() {
  let styled = word.textStyle(size: 20)
  let one = box(styled)
  let row = box(
    YogaRow(spacing: 10) {
      styled
      styled
    }, width: one.width * 1.5)
  #expect(row.height == one.height)
  #expect(abs(row.width - (2 * one.width + 10)) < 1)
}

// A title too wide for the screen hangs out: it must not make the app wider than the screen.
@MainActor @Test func aLongTitleDoesNotWidenTheScreen() {
  let screen = Screen(title: "Driver profile and picture") {}
  #expect(box(screen, width: 200).width == 200)
}

// The original gives the box of a text from its left edge rounded down to its right edge
// rounded up to pixels (PixelGrid.cpp): the labels of five tabs on 393 points get these.
// The third one is why "Cabin" breaks after "Cab" (78.74 points) at the largest text size.
@MainActor @Test func tabLabelsGetTheRoomOfTheOriginal() {
  let rooms = (0..<5).map { TabBar.labelRoom($0, of: 5, across: 393, displayScale: 3) }
  #expect(rooms.map { Int(($0 * 3).rounded()) } == [236, 237, 237, 237, 236])
}
