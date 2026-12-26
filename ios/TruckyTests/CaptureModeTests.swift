import Foundation
import Testing
@testable import Trucky

@Test func withoutOptionsNothingIsFaked() {
  let mode = CaptureMode(arguments: ["Trucky", "-AppleLanguages", "(nl)"])
  #expect(mode.fixtures == nil && mode.still == nil && mode.drivenKm == nil)
  #expect(mode.fail.isEmpty && mode.empty.isEmpty && mode.slow.isEmpty)
}

@Test func readsTheOptionsOfTheCaptures() {
  let mode = CaptureMode(arguments: [
    "Trucky", "-fixtures", "/tmp/some folder", "-still", "0.6", "-drivenKm", "999.0",
    "-empty", "photon", "-slow", "location",
  ])
  #expect(mode.fixtures?.path == "/tmp/some folder")
  #expect(mode.still == 0.6)
  #expect(mode.drivenKm == 999)
  #expect(mode.empty == ["photon"])
  #expect(mode.slow == ["location"])
}

// UserDefaults would keep only the last one.
@Test func aRepeatedOptionKeepsEveryService() {
  let mode = CaptureMode(arguments: ["Trucky", "-fail", "truck-stops", "-fail", "overpass"])
  #expect(mode.fail == ["truck-stops", "overpass"])
}

@Test func anOptionWithoutAValueIsIgnored() {
  let mode = CaptureMode(arguments: ["Trucky", "-still", "soon", "-fail"])
  #expect(mode.still == nil && mode.fail.isEmpty)
}

// MARK: - The fake services

/// A folder with its own small answers, as spike/screens/fixtures has them.
private func fixtureFolder() throws -> URL {
  let folder = FileManager.default.temporaryDirectory
    .appending(path: UUID().uuidString, directoryHint: .isDirectory)
  try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  let files = [
    "photon": #"{"domplein, utrecht": {"features": ["dom"]}}"#,
    "photon-empty": #"{"features": []}"#,
    "overpass": #"{"elements": ["overpass"]}"#,
    "osrm": #"{"routes": ["osrm"]}"#,
    "server-truck-stops": #"{"places": ["ours"]}"#,
    "server-route": #"{"routes": ["truck"]}"#,
  ]
  for (name, text) in files {
    try Data(text.utf8).write(to: folder.appending(path: "\(name).json"))
  }
  return folder
}

private let addresses = [
  "photon": "https://photon.komoot.io/api/?q=Domplein%2C%20Utrecht&limit=1",
  "overpass": "https://overpass.private.coffee/api/interpreter",
  "osrm": "https://router.project-osrm.org/route/v1/driving/5,52;5,53?overview=full",
  "truck-stops": "http://capture.invalid/truck-stops?lat=52&lon=5",
  "route": "http://capture.invalid/route",
]

private func ask(_ service: String, _ options: [String] = [], url: String? = nil) async throws
  -> String
{
  let folder = try fixtureFolder()
  defer { try? FileManager.default.removeItem(at: folder) }
  let mode = CaptureMode(arguments: ["Trucky", "-fixtures", folder.path] + options)
  let services = try #require(Services.capture(mode))
  let request = URLRequest(url: URL(string: url ?? addresses[service]!)!)
  return String(decoding: try await services.http.data(for: request), as: UTF8.self)
}

@Test(arguments: [
  ("photon", #"{"features":["dom"]}"#),
  ("overpass", #"{"elements": ["overpass"]}"#),
  ("osrm", #"{"routes": ["osrm"]}"#),
  ("truck-stops", #"{"places": ["ours"]}"#),
  ("route", #"{"routes": ["truck"]}"#),
]) func eachServiceAnswersFromItsFile(service: String, answer: String) async throws {
  #expect(try await ask(service) == answer)
}

@Test func anUnknownSearchFindsNothing() async throws {
  let answer = try await ask("photon", url: "https://photon.komoot.io/api/?q=Qzxvq%20999")
  #expect(answer == #"{"features": []}"#)
}

@Test(arguments: ["photon", "overpass", "osrm", "truck-stops", "route"])
func aFailingServiceThrows(service: String) async {
  await #expect(throws: HTTPStatusError(status: 503)) {
    try await ask(service, ["-fail", service])
  }
}

@Test(arguments: [
  ("photon", #"{"features": []}"#),
  ("overpass", #"{"elements":[]}"#),
  ("osrm", #"{"routes":[]}"#),
  ("truck-stops", #"{"places":[]}"#),
  ("route", #"{"routes":[]}"#),
]) func anEmptyServiceAnswersWithNothing(service: String, answer: String) async throws {
  #expect(try await ask(service, ["-empty", service]) == answer)
}

@Test(.timeLimit(.minutes(1)), arguments: ["overpass", "truck-stops"])
func aSlowServiceAnswersLateAndStopsWhenCancelled(service: String) async throws {
  let answer = Task { try await ask(service, ["-slow", service]) }
  try await Task.sleep(for: .milliseconds(100))
  answer.cancel()
  await #expect(throws: CancellationError.self) { try await answer.value }
}

@Test func theCapturesAskNoOneElse() async throws {
  let services = try #require(
    Services.capture(CaptureMode(arguments: ["Trucky", "-fixtures", "/tmp/nowhere"])))
  #expect(try await services.geocoder.find("Domplein, Utrecht") == nil)
  #expect(services.server?.url.absoluteString == "http://capture.invalid")
  await #expect(throws: (any Error).self) {
    try await services.http.data(for: URLRequest(url: URL(string: "https://example.com/")!))
  }
}

@MainActor @Test func withoutFixturesTheServicesAreReal() {
  #expect(Services.capture(CaptureMode(arguments: ["Trucky", "-still", "1"])) == nil)
  let services = Services.forApp()
  #expect(services.http is WebHTTP)
  #expect(services.geocoder is AppleGeocoder)
  #expect(services.suggester is AppleSuggester)
  #expect(services.server == Bundle.main.routingServer)
}
