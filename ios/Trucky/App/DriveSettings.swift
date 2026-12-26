import Foundation
import Observation

/// What a developer can change about driving.
@MainActor @Observable final class DriveSettings {
  private static let key = "simulatesDriving"

  private let defaults: UserDefaults

  /// A drive goes by itself. Off: it follows the real position of the phone.
  var simulates: Bool { didSet { defaults.set(simulates, forKey: Self.key) } }

  init(defaults: UserDefaults) {
    self.defaults = defaults
    simulates = defaults.object(forKey: Self.key) as? Bool ?? true
  }
}
