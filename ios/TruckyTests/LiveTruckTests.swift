import Metal
import Testing

@testable import Trucky

/// Draws nothing and remembers what was asked of it.
@MainActor private final class FakeTruck: GarageTruck {
  var viewSize = CGSize.zero
  private(set) var applied: [TruckLook] = []
  private(set) var drawn: [(angle: Float, time: Float?)] = []
  private(set) var prepared = 0
  private(set) var warmed = 0
  var drawingFails = false
  /// As RealityKit does with a drawing it gives up: the completion is let go, not called.
  var drops = false
  /// Holds `prepare` after its first drawing, until the test lets it go.
  var preparing: Held<Int, Void>?
  /// The same for `warmUp`.
  var warming: Held<Int, Void>?

  func apply(_ look: TruckLook) throws { applied.append(look) }

  // Three drawings, as the renderer's.
  func prepare(before: @MainActor () async throws -> Void) async throws {
    for i in 0..<3 {
      try await before()
      prepared += 1
      if i == 0 { try await preparing?.hold(i) }
    }
  }

  func render(
    angle: Float, time: Float?, camera: TruckCamera, to texture: any MTLTexture,
    whenScheduled: (@Sendable () -> Void)?, onComplete: (@Sendable () -> Void)?
  ) throws {
    if drawingFails { throw Down() }
    drawn.append((angle, time))
    if !drops { onComplete?() }
  }

  func warmUp(before: @MainActor () async throws -> Void) async throws {
    for i in 0..<2 {
      try await before()
      warmed += 1
      if i == 0 { try await warming?.hold(i) }
    }
  }
}

@MainActor private let texture: any MTLTexture = {
  let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false)
  return MTLCreateSystemDefaultDevice()!.makeTexture(descriptor: d)!
}()

@MainActor private func turntable(_ truck: FakeTruck, still: Float? = nil, look first: TruckLook = look()) -> Turntable {
  Turntable(look: first, still: still) { size, _ in
    truck.viewSize = size
    return truck
  }
}

/// Lets the tasks that are waiting run until this is so.
@MainActor private func until(_ done: () -> Bool) async throws {
  while !done() { try await Task.sleep(for: .milliseconds(1)) }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct TurntableTests {
  @Test func itStartsWhereTheOriginalStartsAndTurnsByTheClock() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    await table.load(size: size)
    for i in 0...60 { table.frame(to: texture, at: 100 + Double(i) / 60) }
    #expect(truck.drawn.first?.angle == 0 && truck.drawn.first?.time == 0)
    #expect(abs(truck.drawn.last!.angle - 0.24) < 0.0001)
    #expect(abs(truck.drawn.last!.time! - 1) < 0.0001)
    #expect(truck.viewSize == size)
  }

  // The beacon goes by the clock, the angle does not count what was not shown.
  @Test func afterALongHitchItGoesOnFromTheSameAngle() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    await table.load(size: size)
    for now in [10, 10.1, 15, 15.1] { table.frame(to: texture, at: now) }
    #expect(abs(truck.drawn[2].angle - truck.drawn[1].angle) < 0.0001)
    #expect(abs(truck.drawn[3].angle - 0.048) < 0.0001)
    #expect(abs(truck.drawn[2].time! - 5) < 0.0001)
  }

  @Test func inTheBackgroundNothingIsDrawnAndTheAngleWaits() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    await table.load(size: size)
    table.frame(to: texture, at: 10)
    table.frame(to: texture, at: 10.1)
    table.inBackground = true
    table.frame(to: texture, at: 10.15)
    #expect(truck.drawn.count == 2)
    table.inBackground = false
    // Back so soon that the time alone would not tell that there was a pause.
    table.frame(to: texture, at: 10.2)
    #expect(truck.drawn.count == 3)
    #expect(truck.drawn[2].angle == truck.drawn[1].angle)
  }

  @Test func loadingThatEndsInTheBackgroundDrawsOnlyAfterwards() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    table.inBackground = true
    let loading = Task { await table.load(size: size) }
    try await Task.sleep(for: .milliseconds(300))
    #expect(truck.applied.isEmpty && truck.prepared == 0 && !table.isDrawable)
    table.inBackground = false
    await loading.value
    #expect(truck.prepared == 3 && table.isDrawable)
  }

  @Test func holdsStillForTheCaptures() async throws {
    let truck = FakeTruck()
    let table = turntable(truck, still: 0.6)
    await table.load(size: size)
    for now in [10, 10.1, 10.2] { table.frame(to: texture, at: now) }
    #expect(truck.drawn.map(\.angle) == [0.6, 0.6, 0.6])
    #expect(truck.drawn.map(\.time) == [0, 0, 0])
  }

  @Test func theSpinnerStaysUntilThePictureIsThereThenItWarmsUpOnce() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    #expect(table.phase == .loading && !table.isDrawable)
    await table.load(size: size)
    #expect(table.phase == .loading && table.isDrawable && truck.warmed == 0)
    for now in [10, 10.1, 10.2] { table.frame(to: texture, at: now) }
    try await until { table.phase == .shown && truck.warmed == 2 }
    try await Task.sleep(for: .milliseconds(20))
    #expect(truck.warmed == 2)
  }

  @Test func loadingThatFailsEndsWithoutASpinnerAndWithoutATruck() async throws {
    let table = Turntable(look: look(), still: nil) { _, _ in throw Down() }
    await table.load(size: size)
    #expect(table.phase == .failed && !table.isDrawable)
    table.look = look(0xd6334a)
    table.frame(to: texture, at: 10)
    #expect(table.phase == .failed)
  }

  @Test func aFirstPictureThatCannotBeDrawnIsAFailureToo() async throws {
    let truck = FakeTruck()
    truck.drawingFails = true
    let table = turntable(truck)
    await table.load(size: size)
    table.frame(to: texture, at: 10)
    #expect(table.phase == .failed && !table.isDrawable)
  }

  @Test func aDroppedPictureIsFollowedByAnother() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    await table.load(size: size)
    truck.drops = true
    for i in 1..<Turntable.picturesToGiveUp { table.frame(to: texture, at: 10 + Double(i) / 60) }
    try await Task.sleep(for: .milliseconds(50))
    #expect(table.phase == .loading && table.isDrawable)
    truck.drops = false
    table.frame(to: texture, at: 12)
    try await until { table.phase == .shown }
    #expect(table.isDrawable)
  }

  @Test func aTruckThatIsNeverDrawnCountsAsFailed() async throws {
    let truck = FakeTruck()
    truck.drops = true
    let table = turntable(truck)
    await table.load(size: size)
    for i in 0..<Turntable.picturesToGiveUp { table.frame(to: texture, at: 10 + Double(i) / 60) }
    try await until { table.phase == .failed }
    #expect(!table.isDrawable)
  }

  @Test(arguments: [false, true])
  func theLastLookWinsWithoutLoadingAgain(duringPreparing: Bool) async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>()
    truck.preparing = gate
    var loads = 0
    let held = Held<Int, Void>()
    let table = Turntable(look: look(1), still: nil) { _, _ in
      loads += 1
      try await held.hold(0)
      return truck
    }
    let loading = Task { await table.load(size: size) }
    try await held.reach(1)
    if !duringPreparing { table.look = look(2); table.look = look(3) }
    await held.release(0, .success(()))
    try await gate.reach(1)
    if duringPreparing { table.look = look(2); table.look = look(3) }
    await gate.release(0, .success(()))
    await loading.value
    #expect(truck.applied.last == look(3))
    table.look = look(4)
    table.look = look(4)
    #expect(truck.applied.filter { $0 == look(4) }.count == 1)
    #expect(loads == 1)
  }

  @Test func aLoadThatIsNoLongerWantedShowsNothing() async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>(cancellable: false)
    truck.preparing = gate
    let table = turntable(truck)
    let loading = Task { await table.load(size: size) }
    try await gate.reach(1)
    loading.cancel()
    await gate.release(0, .success(()))
    await loading.value
    #expect(!table.isDrawable && table.phase == .loading)
  }

  @Test func goingToTheBackgroundWhilePreparingStopsTheDrawing() async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>()
    truck.preparing = gate
    let table = turntable(truck)
    let loading = Task { await table.load(size: size) }
    try await gate.reach(1)
    table.inBackground = true
    await gate.release(0, .success(()))
    try await Task.sleep(for: .milliseconds(300))
    #expect(truck.prepared == 1 && !table.isDrawable && table.phase == .loading)
    table.inBackground = false
    await loading.value
    #expect(truck.prepared == 3 && table.isDrawable)
  }

  @Test func inTheBackgroundTheModelIsNotRead() async throws {
    var reads = 0
    let truck = FakeTruck()
    let table = Turntable(look: look(), still: nil) { _, _ in
      reads += 1
      return truck
    }
    table.inBackground = true
    let loading = Task { await table.load(size: size) }
    try await Task.sleep(for: .milliseconds(300))
    #expect(reads == 0)
    table.inBackground = false
    await loading.value
    #expect(reads == 1 && table.isDrawable)
  }

  // Between reading the model and making its textures.
  @Test(arguments: [false, true])
  func theRendererWaitsForTheForegroundAndGivesUpWhenLeft(left: Bool) async throws {
    let truck = FakeTruck()
    let reading = Held<Int, Void>(cancellable: false)
    var made = false
    let table = Turntable(look: look(), still: nil) { _, before in
      try await reading.hold(0)
      try await before()
      made = true
      return truck
    }
    let loading = Task { await table.load(size: size) }
    try await reading.reach(1)
    if left { loading.cancel() } else { table.inBackground = true }
    await reading.release(0, .success(()))
    try await Task.sleep(for: .milliseconds(300))
    #expect(!made)
    table.inBackground = false
    await loading.value
    #expect(made == !left && table.phase != .failed)
  }

  @Test func leavingWhileTheModelLoadsAppliesAndDrawsNothing() async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>(cancellable: false)
    let table = Turntable(look: look(), still: nil) { _, _ in
      try await gate.hold(0)
      return truck
    }
    let loading = Task { await table.load(size: size) }
    try await gate.reach(1)
    loading.cancel()
    await gate.release(0, .success(()))
    await loading.value
    #expect(truck.applied.isEmpty && truck.prepared == 0)
  }

  @Test func leavingWhilePreparingStopsTheDrawing() async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>(cancellable: false)
    truck.preparing = gate
    let table = turntable(truck)
    let loading = Task { await table.load(size: size) }
    try await gate.reach(1)
    loading.cancel()
    await gate.release(0, .success(()))
    await loading.value
    #expect(truck.prepared == 1)
  }

  @Test func theWarmUpStopsWhenTheGarageIsGone() async throws {
    let truck = FakeTruck()
    let gate = Held<Int, Void>()
    truck.warming = gate
    weak var gone: Turntable?
    do {
      let table = turntable(truck)
      await table.load(size: size)
      table.frame(to: texture, at: 10)
      try await gate.reach(1)
      gone = table
    }
    try await until { gone == nil }
    await gate.release(0, .success(()))
    try await Task.sleep(for: .milliseconds(100))
    #expect(truck.warmed == 1)
  }

  @Test func theTruckGoesWithTheGarage() async throws {
    weak var gone: FakeTruck?
    weak var goneTable: Turntable?
    do {
      let truck = FakeTruck()
      let table = turntable(truck)
      await table.load(size: size)
      table.frame(to: texture, at: 10)
      try await until { truck.warmed == 2 }
      (gone, goneTable) = (truck, table)
    }
    try await until { gone == nil && goneTable == nil }
  }

  @Test func aNewSizeReachesTheCamera() async throws {
    let truck = FakeTruck()
    let table = turntable(truck)
    await table.load(size: size)
    table.resize(to: CGSize(width: 440, height: 350))
    #expect(truck.viewSize == CGSize(width: 440, height: 350))
  }
}
