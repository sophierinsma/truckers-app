#if DEBUG
  import Foundation

  extension Services {
    static func locationFinder(for mode: CaptureMode) -> any LocationFinder {
      let device = DeviceLocationFinder()
      return mode.slow.contains("location") ? SlowLocationFinder(wrapped: device) : device
    }

    /// The fake services of the captures, or nil without `-fixtures`.
    static func capture(_ mode: CaptureMode) -> Services? {
      guard let folder = mode.fixtures else { return nil }
      // The address is never asked: it only makes the app try our own server first.
      return Services(
        http: FixtureHTTP(folder: folder, mode: mode), geocoder: NoGeocoder(),
        suggester: NoSuggestions(), server: OwnServer(url: URL(string: "http://capture.invalid")!))
    }
  }

  /// Apple's address search finds nothing in the captures.
  private struct NoGeocoder: Geocoder {
    func find(_ text: String) async throws -> Place? { nil }
  }

  /// Answers from the folder of the captures, as its README says (spike/screens/fixtures).
  private struct FixtureHTTP: HTTP {
    let folder: URL
    let mode: CaptureMode

    func data(for request: URLRequest) async throws -> Data {
      guard let url = request.url, let service = service(of: url) else {
        throw URLError(.unsupportedURL)
      }
      if mode.fail.contains(service.name) { throw HTTPStatusError(status: 503) }
      if mode.empty.contains(service.name) {
        return try service.empty.map { Data($0.utf8) } ?? file("photon-empty")
      }
      // Late: longer than any capture takes. Cancelling ends it at once.
      if mode.slow.contains(service.name) { try await Task.sleep(for: .seconds(3600)) }
      return try service.name == "photon" ? search(url) : file(service.file)
    }

    /// Which service an address belongs to, its file and its answer with nothing.
    private func service(of url: URL) -> (name: String, file: String, empty: String?)? {
      switch (url.host(), url.lastPathComponent) {
      case ("photon.komoot.io", _): ("photon", "photon", nil)
      case (_, "interpreter"): ("overpass", "overpass", #"{"elements":[]}"#)
      case ("router.project-osrm.org", _): ("osrm", "osrm", #"{"routes":[]}"#)
      case ("capture.invalid", "truck-stops"):
        ("truck-stops", "server-truck-stops", #"{"places":[]}"#)
      case ("capture.invalid", "route"): ("route", "server-route", #"{"routes":[]}"#)
      default: nil
      }
    }

    private func file(_ name: String) throws -> Data {
      try Data(contentsOf: folder.appending(path: "\(name).json"))
    }

    /// photon.json holds an answer for each typed text, in lower case.
    private func search(_ url: URL) throws -> Data {
      let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
      let typed = items?.first { $0.name == "q" }?.value?.lowercased() ?? ""
      let answers = try JSONSerialization.jsonObject(with: file("photon")) as? [String: Any]
      guard let answer = answers?[typed] else { return try file("photon-empty") }
      return try JSONSerialization.data(withJSONObject: answer)
    }
  }
#endif
