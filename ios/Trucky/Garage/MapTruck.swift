import Observation
import UIKit
import os

/// Your truck as the map shows it: where it stands, and from behind while it drives.
final class TruckPictures: Sendable {
  let parked, driving: UIImage

  init(parked: UIImage, driving: UIImage) {
    self.parked = parked
    self.driving = driving
  }
}

/// The pictures of your truck for the map, drawn from the 3D model with everything you chose
/// in the garage (MapTruckPictureMaker.tsx). Made once, so it lives as long as the app.
@MainActor @Observable final class MapTruck {
  /// nil until the first ones are drawn.
  private(set) var pictures: TruckPictures?
  @ObservationIgnored private(set) var isDrawing = false
  /// The last look asked for since the drawing of one began.
  @ObservationIgnored private var next: TruckLook?
  /// The look of `pictures`.
  @ObservationIgnored private var shown: TruckLook?
  private let draw: (TruckLook) async throws -> TruckPictures

  init(draw: @escaping (TruckLook) async throws -> TruckPictures) {
    self.draw = draw
  }

  /// Draws this look, after the one that is being drawn. Of the looks that come meanwhile
  /// only the last one is drawn.
  func update(_ look: TruckLook) {
    next = look
    guard !isDrawing else { return }
    isDrawing = true
    Task {
      while let look = next {
        next = nil
        if look == shown { continue }
        do {
          pictures = try await draw(look)
          shown = look
        } catch {
          // The marker keeps what it had.
          Logger(subsystem: "nl.lekkerontwerp.truckapp", category: "map")
            .error("Picture of the truck failed: \(String(describing: error))")
        }
      }
      isDrawing = false
    }
  }
}

extension MapTruck {
  /// Draws on this phone: 144 points square, at the sharpness of its screen.
  static func onThePhone() -> MapTruck {
    MapTruck { look in
      let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
      return try await pictures(of: look, pixels: Int(144 * (scene?.screen.scale ?? 3))) {
        // A screen refresh goes by first: the steps of a drawing right after each other
        // would stop the turning truck in the garage.
        try await Task.sleep(for: .milliseconds(20))
        try await waitForForeground { UIApplication.shared.applicationState == .background }
      }
    }
  }

  /// A renderer for these pictures, which goes afterwards. `before` is awaited ahead of each
  /// use of the graphics chip.
  static func pictures(
    of look: TruckLook, pixels: Int, before: @MainActor () async throws -> Void
  ) async throws -> TruckPictures {
    // Reading the model files uses it too.
    try await before()
    let renderer = try await TruckRenderer(size: CGSize(width: pixels, height: pixels), before: before)
    try await before()
    // Without a look of its own it would have a second renderer draw.
    try renderer.apply(look)
    return TruckPictures(
      parked: try await renderer.mapPicture(look, pixels: pixels, before: before),
      driving: try await renderer.mapPicture(look, pixels: pixels, camera: .drive, before: before))
  }
}
