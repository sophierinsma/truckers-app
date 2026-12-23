import SwiftUI

@main
struct TruckyApp: App {
  #if DEBUG
    /// The unit tests run inside the app, which then shows nothing: its map would load
    /// tiles and ask for the location.
    nonisolated static var runsTests: Bool {
      ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }
  #endif

  var body: some Scene {
    WindowGroup {
      #if DEBUG
        if Self.runsTests {
          Color.clear
        } else {
          RootView()
        }
      #else
        RootView()
      #endif
    }
  }
}

extension Bundle {
  /// The route server, from the build setting in Config/Trucky.xcconfig. Nil without one.
  var routingServer: URL? {
    Self.routingServer(from: object(forInfoDictionaryKey: "RoutingServer") as? String)
  }

  /// An empty setting leaves only the scheme ("http://"), which is no server.
  static func routingServer(from value: String?) -> URL? {
    guard let value, let url = URL(string: value), url.host()?.isEmpty == false else { return nil }
    return url
  }
}
