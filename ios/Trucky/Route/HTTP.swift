import Foundation

/// The network as the services see it, so tests and captures can answer in its place.
protocol HTTP: Sendable {
  /// Throws unless the status is 200–299.
  func data(for request: URLRequest) async throws -> Data
}

struct HTTPStatusError: Error, Equatable {
  let status: Int
}

/// An answer that can be read but holds nothing to use.
struct BadAnswer: Error {}

struct WebHTTP: HTTP {
  /// Ephemeral: addresses and positions are not kept in a cache on the phone.
  var session = URLSession(configuration: .ephemeral)

  func data(for request: URLRequest) async throws -> Data {
    // `timeoutInterval` only counts silence. The original stops after that time in all.
    try await withDeadline(request.timeoutInterval) { [session] in
      let (data, response) = try await session.data(for: request)
      // 0 for an answer that is not HTTP.
      let status = (response as? HTTPURLResponse)?.statusCode ?? 0
      guard 200...299 ~= status else { throw HTTPStatusError(status: status) }
      return data
    }
  }
}

/// Cancels the work and throws when it takes longer than this.
func withDeadline<T: Sendable>(
  _ seconds: TimeInterval, _ work: @escaping @Sendable () async throws -> T
) async throws -> T {
  try await withThrowingTaskGroup(of: T.self) { group in
    group.addTask(operation: work)
    group.addTask {
      try await Task.sleep(for: .seconds(seconds))
      throw URLError(.timedOut)
    }
    defer { group.cancelAll() }
    return try await group.next()!
  }
}

/// Our own server for truck routes and truck stops.
struct OwnServer: Equatable, Sendable {
  var url: URL
  /// Lets this app in on a server on the internet. No other service gets to see it.
  var key: String?

  func request(_ path: String, query: [URLQueryItem] = [], timeout: TimeInterval) -> URLRequest {
    var address = url.appending(path: path)
    // Without the check an empty list still adds a "?".
    if !query.isEmpty { address.append(queryItems: query) }
    var request = URLRequest(service: address, timeout: timeout)
    if let key { request.setValue(key, forHTTPHeaderField: "X-Api-Key") }
    return request
  }
}

extension URLRequest {
  /// A request to one of the services. The map services ask apps to say who they are.
  init(service url: URL, timeout: TimeInterval) {
    self.init(url: url, timeoutInterval: timeout)
    setValue("TruckersApp/0.1 (prototype)", forHTTPHeaderField: "User-Agent")
  }
}

/// A number in an address or a query as the original writes it: 52 and not 52.0.
func plain(_ number: Double) -> String {
  number.formatted(
    .number.precision(.fractionLength(0...15)).grouping(.never)
      .locale(Locale(identifier: "en_US_POSIX")))
}
