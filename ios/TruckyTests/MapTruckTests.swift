import Testing
import UIKit

@testable import Trucky

private func picture() -> TruckPictures {
  let dot = UIImage(cgImage: CGImage.dot, scale: 1, orientation: .up)
  return TruckPictures(parked: dot, driving: dot)
}

private extension CGImage {
  static var dot: CGImage {
    CGContext(
      data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      .makeImage()!
  }
}

@MainActor private func until(_ done: () -> Bool) async throws {
  while !done() { try await Task.sleep(for: .milliseconds(1)) }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct MapTruckTests {
  private let drawing = Held<TruckLook, TruckPictures>()
  private let red = look(0xd6334a)
  private let green = look(0x2e8b57)
  private let blue = look(0x2f6bff)

  private func mapTruck() -> MapTruck {
    MapTruck { [drawing] in try await drawing.hold($0) }
  }

  @Test func updatesDuringADrawingGiveOneMoreAndTheLastLookWins() async throws {
    let truck = mapTruck()
    #expect(truck.pictures == nil)
    truck.update(red)
    try await drawing.reach(1)
    truck.update(green)
    truck.update(blue)
    let (first, last) = (picture(), picture())
    await drawing.release(0, .success(first))
    try await drawing.reach(2)
    #expect(truck.pictures === first)
    await drawing.release(1, .success(last))
    try await until { !truck.isDrawing }
    #expect(truck.pictures === last)
    #expect(await drawing.items == [red, blue])
  }

  @Test func theSameLookIsNotDrawnAgain() async throws {
    let truck = mapTruck()
    truck.update(red)
    try await drawing.reach(1)
    truck.update(red)
    await drawing.release(0, .success(picture()))
    try await until { !truck.isDrawing }
    truck.update(red)
    try await until { !truck.isDrawing }
    #expect(await drawing.items == [red])
  }

  @Test func afterAFailureTheOldPictureStaysAndTheNextSaveTriesAgain() async throws {
    let truck = mapTruck()
    let old = picture()
    truck.update(red)
    try await drawing.reach(1)
    await drawing.release(0, .success(old))
    try await until { !truck.isDrawing }

    truck.update(green)
    try await drawing.reach(2)
    await drawing.release(1, .failure(Down()))
    try await until { !truck.isDrawing }
    #expect(truck.pictures === old)

    // Also the same look as the one that failed.
    truck.update(green)
    try await drawing.reach(3)
    await drawing.release(2, .success(picture()))
    try await until { !truck.isDrawing }
    #expect(truck.pictures !== old)
  }

  @Test func aSaveOfTheSameLookWhileItFailsTriesAgainToo() async throws {
    let truck = mapTruck()
    truck.update(red)
    try await drawing.reach(1)
    truck.update(red)
    await drawing.release(0, .failure(Down()))
    try await drawing.reach(2)
    await drawing.release(1, .success(picture()))
    try await until { !truck.isDrawing }
    #expect(truck.pictures != nil)
  }
}

// The Save button also works with nothing changed: after a failure that save must be seen.
@MainActor @Test func everySaveCountsAlsoOfTheSameChoices() {
  let (defaults, remove) = scratchDefaults()
  defer { remove() }
  let store = GarageStore(defaults: defaults)
  #expect(store.saves == 0)
  store.save(.standard)
  store.save(.standard)
  #expect(store.saves == 2)
}

// MARK: - The drawing itself

extension TruckSuites {
@MainActor
@Suite(.timeLimit(.minutes(1))) struct MapDrawingTests {
  @Test func theDrawnPictureIsThatOfARendererWithTheLook() async throws {
    let wanted = look(0xd6334a, livery: .flames, lights: 0xffc985)
    let drawn = try await MapTruck.pictures(of: wanted, pixels: 432) {}
    let renderer = try await TruckRenderer(size: size)
    try renderer.apply(look())
    let expected = try await renderer.mapPicture(wanted, pixels: 432)
    #expect(try Pixels(drawn.parked).width == 432)
    #expect(try Pixels(drawn.parked).data == Pixels(expected).data)
    let behind = try await renderer.mapPicture(wanted, pixels: 432, camera: .drive)
    #expect(try Pixels(drawn.driving).data == Pixels(behind).data)
    #expect(try Pixels(drawn.driving).data != Pixels(expected).data)
  }

  // Before the model files, the textures, the look, and for both pictures each of three drawings
  // and reading back.
  @Test func everyUseOfTheGraphicsChipIsAskedForFirst() async throws {
    var asked = 0
    _ = try await MapTruck.pictures(of: look(), pixels: 64) { asked += 1 }
    #expect(asked == 11)
    for stop in 1...11 {
      var calls = 0
      await #expect(throws: CancellationError.self) {
        _ = try await MapTruck.pictures(of: look(), pixels: 64) {
          calls += 1
          if calls == stop { throw CancellationError() }
        }
      }
      #expect(calls == stop)
    }
  }

  @Test func whatIsWantedInTheBackgroundIsDrawnAfterwards() async throws {
    var inBackground = true
    var looked = 0
    var drawn = false
    let drawing = Task {
      _ = try await MapTruck.pictures(of: look(), pixels: 64) {
        try await waitForForeground {
          looked += 1
          return inBackground
        }
      }
      drawn = true
    }
    try await until { looked >= 3 }
    #expect(!drawn)
    inBackground = false
    try await drawing.value
    #expect(drawn)
  }

  // Kestrel is taller than the truck the camera was made for.
  @Test func nothingIsCutOffAtTheEdges() async throws {
    let all = look(
      metallic: true, accessories: Set(kestrelParts), lights: 0xffffff, rims: .chrome, tires: .neon)
    let drawn = try await MapTruck.pictures(of: all, pixels: 432) {}
    for picture in [drawn.parked, drawn.driving] {
      let p = try Pixels(picture)
      for i in 0..<432 {
        for (x, y) in [(i, 0), (i, 431), (0, i), (431, i)] {
          #expect(p[x, y][3] == 0, "\(x), \(y)")
        }
      }
    }
  }
}
}
