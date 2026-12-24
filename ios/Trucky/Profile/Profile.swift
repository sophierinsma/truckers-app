/// Your profile, as it is saved.
struct Profile: Codable, Equatable {
  var name: String
  var bio: String
  /// The sky behind your profile picture.
  var sky: Sky
  /// Your character in your profile picture: a name in `avatars`.
  var avatar: String

  /// The characters: `avatar-N` in the asset catalog is `assets/avatars/N.webp`. The catalog
  /// does not take WebP, so each was converted to PNG, without loss. After a picture changes,
  /// from the repository:
  ///
  ///     sips -s format png assets/avatars/N.webp \
  ///       --out ios/Trucky/Assets.xcassets/Avatars/avatar-N.imageset/avatar-N.png
  static let avatars = (1...42).map { "avatar-\($0)" }
  /// The longest name and about text, in UTF-16 units as the original counts them.
  static let nameLimit = 30
  static let bioLimit = 140

  /// Made anew each time: the name is in the phone's language.
  static var standard: Profile {
    Profile(name: t(.defaultName), bio: "", sky: .sunset, avatar: avatars[0])
  }
}

extension Profile {
  private enum CodingKeys: String, CodingKey {
    case name, bio, sky, avatar
  }

  /// A field that is missing or can't be read gets its standard, the others stay.
  init(from decoder: any Decoder) throws {
    let stored = try decoder.container(keyedBy: CodingKeys.self)
    func read<Value: Decodable>(_ key: CodingKeys) -> Value? {
      try? stored.decode(Value.self, forKey: key)
    }
    self = .standard
    name = limited(read(.name) ?? name, to: Self.nameLimit)
    bio = limited(read(.bio) ?? bio, to: Self.bioLimit)
    sky = read(.sky) ?? sky
    if let saved: String = read(.avatar), Self.avatars.contains(saved) {
      avatar = saved
    }
  }

  func encode(to encoder: any Encoder) throws {
    var stored = encoder.container(keyedBy: CodingKeys.self)
    // The standard name is not stored: nobody typed it, and it follows the phone's language.
    if name != t(.defaultName) { try stored.encode(name, forKey: .name) }
    try stored.encode(bio, forKey: .bio)
    try stored.encode(sky, forKey: .sky)
    try stored.encode(avatar, forKey: .avatar)
  }
}
