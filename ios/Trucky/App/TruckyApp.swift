import SwiftUI

@main
struct TruckyApp: App {
  var body: some Scene {
    WindowGroup {
      Color("Background").ignoresSafeArea()
    }
  }
}

extension Bundle {
  /// The route server, from the build setting in Config/Trucky.xcconfig.
  var routingServer: URL? {
    (object(forInfoDictionaryKey: "RoutingServer") as? String).flatMap(URL.init(string:))
  }
}
