import Foundation
import Observation

/// Your profile, kept on the phone. Later, with accounts, on the server too, so friends
/// see it.
@MainActor @Observable final class ProfileStore {
  private static let key = "profile"

  private(set) var saved: Profile
  @ObservationIgnored private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
    saved =
      defaults.data(forKey: Self.key)
      .flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? .standard
  }

  func save(_ profile: Profile) {
    var profile = profile
    var name = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    // A field lets a word that is still being composed run past the limit.
    name = limited(name, to: Profile.nameLimit).trimmingCharacters(in: .whitespacesAndNewlines)
    profile.name = name.isEmpty ? t(.defaultName) : name
    profile.bio = limited(profile.bio, to: Profile.bioLimit)
    saved = profile
    // Texts and names only: this can't fail.
    defaults.set(try? JSONEncoder().encode(profile), forKey: Self.key)
  }

  // The two screens that change the profile each save their own part only.

  func save(name: String, bio: String) {
    var profile = saved
    (profile.name, profile.bio) = (name, bio)
    save(profile)
  }

  func save(avatar: String, sky: Sky) {
    var profile = saved
    (profile.avatar, profile.sky) = (avatar, sky)
    save(profile)
  }
}
