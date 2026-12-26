import CoreLocation
import QuartzCore

/// Where the phone is, again and again while driving.
protocol PositionSource: Sendable {
  /// Ends when who listens stops.
  @MainActor func positions() -> AsyncStream<Fix>
}

/// The real positions of the phone, about once a second. Permission was asked when the app started.
/// Only while the app is open: it does not ask to go on in the background.
struct PhonePositions: PositionSource {
  @MainActor func positions() -> AsyncStream<Fix> {
    let (stream, continuation) = AsyncStream<Fix>.makeStream(bufferingPolicy: .bufferingNewest(1))
    let listener = PositionListener(continuation)
    continuation.onTermination = { _ in Task { @MainActor in listener.stop() } }
    return stream
  }
}

/// Core Location answers on the main thread, where it was made.
@MainActor private final class PositionListener: NSObject {
  private let manager = CLLocationManager()
  private let fixes: AsyncStream<Fix>.Continuation

  init(_ fixes: AsyncStream<Fix>.Continuation) {
    self.fixes = fixes
    super.init()
    manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
    manager.activityType = .automotiveNavigation
    // It must not stop by itself at a long traffic light.
    manager.pausesLocationUpdatesAutomatically = false
    manager.delegate = self
    manager.startUpdatingLocation()
  }

  func stop() {
    manager.delegate = nil
    manager.stopUpdatingLocation()
  }
}

extension PositionListener: @preconcurrency CLLocationManagerDelegate {
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let last = locations.last else { return }
    let now = CACurrentMediaTime()
    let fix = Fix(last, now: now)
    if fix.isFresh(at: now) { fixes.yield(fix) }
  }

  /// Not finding it for a while is no reason to stop: it goes on trying.
  func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {}
}

extension Fix {
  /// The phone begins with its last position, also when that is hours old.
  func isFresh(at now: Double) -> Bool { now - time <= 10 }

  /// `now`: the time on the clock of the screen. A position can be older than the moment it comes.
  init(_ location: CLLocation, now: Double, date: Date = Date()) {
    self.init(
      coordinate: Coordinate(
        latitude: location.coordinate.latitude, longitude: location.coordinate.longitude),
      // Below zero means that it does not know.
      accuracy: location.horizontalAccuracy < 0 ? .infinity : location.horizontalAccuracy,
      speedKmh: location.speed < 0 ? nil : location.speed * 3.6,
      course: location.course < 0 ? nil : location.course,
      time: now - max(0, date.timeIntervalSince(location.timestamp)))
  }
}
