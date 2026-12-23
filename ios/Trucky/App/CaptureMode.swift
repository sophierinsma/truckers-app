#if DEBUG
  import Foundation

  /// The launch options with which the captures make the app repeatable (see
  /// spike/screens). Only in debug builds.
  struct CaptureMode {
    /// The folder with the answers of the fake services.
    var fixtures: URL?
    /// The services that fail, answer with nothing, or answer late.
    var fail: Set<String> = []
    var empty: Set<String> = []
    var slow: Set<String> = []
    /// The angle at which the truck in the garage holds still.
    var still: Double?
    /// Where the drive holds still.
    var drivenKm: Double?

    static let current = CaptureMode(arguments: ProcessInfo.processInfo.arguments)

    /// Reads the arguments themselves: UserDefaults keeps only one value per option.
    init(arguments: [String]) {
      for (option, value) in zip(arguments, arguments.dropFirst()) {
        switch option {
        case "-fixtures": fixtures = URL(filePath: value, directoryHint: .isDirectory)
        case "-fail": fail.insert(value)
        case "-empty": empty.insert(value)
        case "-slow": slow.insert(value)
        case "-still": still = Double(value)
        case "-drivenKm": drivenKm = Double(value)
        default: break
        }
      }
    }
  }
#endif
