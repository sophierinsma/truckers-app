import Metal
import Observation
import os

/// What the turntable needs of the truck's renderer, so the tests can stand in for it.
@MainActor protocol GarageTruck: AnyObject {
  var viewSize: CGSize { get set }
  func apply(_ look: TruckLook) throws
  /// Draws out of sight until the first picture on screen has nothing missing.
  /// `before` is awaited ahead of each drawing.
  func prepare(before: @MainActor () async throws -> Void) async throws
  func render(
    angle: Float, time: Float?, camera: TruckCamera, to texture: any MTLTexture,
    whenScheduled: (@Sendable () -> Void)?, onComplete: (@Sendable () -> Void)?) throws
  /// `before` is awaited ahead of each drawing.
  func warmUp(before: @MainActor () async throws -> Void) async throws
}

extension TruckRenderer: GarageTruck {}

/// The truck of one visit to the garage: it loads it and says at which angle each picture is.
@MainActor @Observable final class Turntable {
  enum Phase { case loading, shown, failed }
  /// Makes the truck of a view of this size. The second is awaited before the GPU is used.
  typealias Load = @MainActor (CGSize, @MainActor () async throws -> Void) async throws -> any GarageTruck

  /// A longer gap between two pictures was a pause, in which the truck did not turn.
  private static let longestStep = 0.25
  /// So many pictures on screen given up in a row and the truck counts as failed: a second
  /// of them at 60 a second. Longer than a passing fault, such as a shader that is still
  /// being made, and short enough not to keep someone looking at a spinner.
  static let picturesToGiveUp = 60

  private(set) var phase = Phase.loading
  /// Loaded and ready to be drawn on screen.
  private(set) var isDrawable = false
  var look: TruckLook {
    didSet { if look != oldValue { try? truck?.apply(look) } }
  }
  /// iOS stops an app that uses the GPU there.
  var inBackground = false {
    didSet { last = nil }
  }

  @ObservationIgnored private var truck: (any GarageTruck)?
  @ObservationIgnored private var size = CGSize.zero
  @ObservationIgnored private var angle: Float = 0
  @ObservationIgnored private var first: Double?
  @ObservationIgnored private var last: Double?
  /// Pictures given up while loading. None was drawn yet then, so they are in a row.
  @ObservationIgnored private var dropped = 0
  private let still: Float?
  private let make: Load

  /// `still`: the angle at which the truck holds still, for the captures.
  init(look: TruckLook, still: Float?, load: @escaping Load) {
    self.look = look
    self.still = still
    make = load
  }

  func load(size: CGSize) async {
    guard truck == nil, phase == .loading else { return }
    self.size = size
    do {
      // Reading the model files uses the GPU too, out of our reach once it has started.
      try await mayDraw()
      let made = try await make(size) { try await self.mayDraw() }
      try await mayDraw()
      made.viewSize = self.size
      try made.apply(look)
      truck = made
      try await made.prepare { try await self.mayDraw() }
      try Task.checkCancellation()
      isDrawable = true
    } catch is CancellationError {
      truck = nil
    } catch {
      fail(error)
    }
  }

  func resize(to size: CGSize) {
    self.size = size
    truck?.viewSize = size
  }

  /// Draws one picture of the screen. `now` is the clock, in seconds.
  func frame(to texture: any MTLTexture, at now: Double, whenScheduled: (@Sendable () -> Void)? = nil) {
    guard isDrawable, !inBackground, let truck else { return }
    if let last, now - last <= Self.longestStep { angle = turntableAngle(from: angle, seconds: now - last) }
    last = now
    let start = first ?? now
    first = start
    var onComplete: (@Sendable () -> Void)?
    if phase == .loading {
      let end = DrawingEnd { [weak self] result in
        _ = Task { @MainActor in
          switch result {
          case .success: self?.shown()
          case .failure(let error): self?.gaveUp(error)
          }
        }
      }
      onComplete = { end(.success(())) }
    }
    do {
      try truck.render(
        angle: still ?? angle, time: still == nil ? Float(now - start) : 0, camera: .garage, to: texture,
        whenScheduled: whenScheduled, onComplete: onComplete)
    } catch {
      // Once a picture is there, a missed one does no harm.
      if phase == .loading { fail(error) }
    }
  }

  /// The next picture of the screen tries again by itself, up to a point.
  private func gaveUp(_ error: any Error) {
    guard phase == .loading else { return }
    dropped += 1
    if dropped == Self.picturesToGiveUp { fail(error) }
  }

  private func shown() {
    guard phase == .loading, let truck else { return }
    phase = .shown
    // Without it only the first choice of each material waits.
    // Weak also in the task: it must not keep the turntable of a garage that was left.
    Task { [weak self] in
      try? await truck.warmUp {
        guard let self else { throw CancellationError() }
        try await self.foreground()
      }
    }
  }

  /// Ahead of each use of the GPU while loading: not in the background, and not for a
  /// garage that was left.
  private func mayDraw() async throws {
    try await foreground()
    try Task.checkCancellation()
  }

  private func foreground() async throws {
    try await waitForForeground { inBackground }
  }

  private func fail(_ error: any Error) {
    Logger(subsystem: "nl.lekkerontwerp.truckapp", category: "garage")
      .error("3D truck failed to load: \(String(describing: error))")
    phase = .failed
    isDrawable = false
    truck = nil
  }
}
