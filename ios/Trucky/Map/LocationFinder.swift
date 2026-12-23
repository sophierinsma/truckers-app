import CoreLocation

/// Where the driver is.
protocol LocationFinder: Sendable {
  /// Throws when the app may not know.
  func find() async throws -> Coordinate
}

struct LocationRefused: Error {}

/// The phone's own position: asks for permission while the app is open, then asks once.
struct DeviceLocationFinder: LocationFinder {
  func find() async throws -> Coordinate {
    // Switched off for the whole phone. Not asked on the main thread, as Apple wants.
    guard CLLocationManager.locationServicesEnabled() else { throw LocationRefused() }
    let request = await LocationRequest()
    return try await withTaskCancellationHandler {
      try await request.coordinate()
    } onCancel: {
      Task { await request.finish(.failure(CancellationError())) }
    }
  }
}

/// One question to Core Location, which answers on the main thread.
@MainActor private final class LocationRequest: NSObject {
  private var manager: CLLocationManager?
  /// Nil once answered, so that it gets one answer only.
  private var continuation: CheckedContinuation<Coordinate, any Error>?
  private var asked = false

  func coordinate() async throws -> Coordinate {
    // A cancel that came before this found nothing to end.
    try Task.checkCancellation()
    return try await withCheckedThrowingContinuation { continuation in
      self.continuation = continuation
      // Made and given its delegate in one go: a manager tells the permission soon after
      // it is made, and a delegate that is set a moment later may never hear of it.
      let manager = CLLocationManager()
      // The accuracy that expo-location asks for by default.
      manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
      // Core Location now tells the permission, also when that was settled long ago.
      manager.delegate = self
      self.manager = manager
    }
  }

  func finish(_ result: Result<Coordinate, any Error>) {
    continuation?.resume(with: result)
    continuation = nil
    manager?.delegate = nil
    manager?.stopUpdatingLocation()
    manager = nil
  }
}

extension LocationRequest: @preconcurrency CLLocationManagerDelegate {
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    switch manager.authorizationStatus {
    case .notDetermined:
      manager.requestWhenInUseAuthorization()
    case .authorizedWhenInUse, .authorizedAlways:
      // This is also called when only the accuracy changes: ask for the position once.
      guard !asked else { return }
      asked = true
      manager.requestLocation()
    default:
      finish(.failure(LocationRefused()))
    }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let found = locations.last?.coordinate else { return finish(.failure(LocationRefused())) }
    finish(.success(Coordinate(latitude: found.latitude, longitude: found.longitude)))
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
    finish(.failure(error))
  }
}

#if DEBUG
  /// For the captures of the loading state: asks another finder, but only after longer
  /// than any capture takes. Cancelling ends it at once.
  struct SlowLocationFinder: LocationFinder {
    let wrapped: any LocationFinder

    func find() async throws -> Coordinate {
      try await Task.sleep(for: .seconds(3600))
      return try await wrapped.find()
    }
  }
#endif
