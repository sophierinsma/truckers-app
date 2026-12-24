import Foundation
import Observation

/// The saved choices of the garage, kept on the phone. Later, with accounts, on the server
/// too, so friends can see your truck.
@MainActor @Observable final class GarageStore {
  private static let key = "garage-choices"

  private(set) var saved: GarageChoices
  @ObservationIgnored private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
    saved =
      defaults.data(forKey: Self.key)
      .flatMap { try? JSONDecoder().decode(GarageChoices.self, from: $0) } ?? .standard
  }

  func save(_ choices: GarageChoices) {
    saved = choices
    // Names and lists only: this can't fail.
    defaults.set(try? JSONEncoder().encode(choices), forKey: Self.key)
  }
}
