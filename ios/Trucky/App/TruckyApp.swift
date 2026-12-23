import SwiftUI

@main
struct TruckyApp: App {
  var body: some Scene {
    WindowGroup {
      RootView()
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
