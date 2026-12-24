/// Example data for the preview screens (src/mock/previewData.ts). None of it is real yet:
/// later it comes from the server.
enum PreviewData {
  enum Driver {
    static let level = 24
    static let xp = 7250
    static let xpForNextLevel = 10000
    static let totalKm = 248500
    static let countries = 14
    static let achievements = 36
    static let friendCount = 27
  }

  /// Its theme is the text `seasonTheme`.
  enum Season {
    static let number = 1
    static let daysLeft = 34
  }

  /// A level of the battle pass with its two rewards. `unlocked` means you have the level.
  struct Reward {
    let level: Int
    let unlocked: Bool
    let free: Icon.Name
    let premium: Icon.Name
  }

  /// The original also names them, but shows the names nowhere.
  static let rewards = [
    Reward(level: 23, unlocked: true, free: .carLightHigh, premium: .bullhornOutline),
    Reward(level: 24, unlocked: true, free: .paletteSwatchOutline, premium: .truckOutline),
    Reward(level: 25, unlocked: false, free: .tire, premium: .starCircleOutline),
  ]
}
