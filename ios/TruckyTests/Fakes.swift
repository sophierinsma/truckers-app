import Foundation
import Testing
import UIKit
@testable import Trucky

// Stand-ins for the services, shared by the tests.

struct Down: Error {}

/// Defaults of their own for one test, so tests do not see each other's. `remove` takes them
/// off the disk again.
func scratchDefaults() -> (defaults: UserDefaults, remove: () -> Void) {
  let name = "tests-\(UUID().uuidString)"
  return (UserDefaults(suiteName: name)!, { UserDefaults.standard.removePersistentDomain(forName: name) })
}

/// Answers every request at once and remembers it.
actor FakeHTTP: HTTP {
  private(set) var requests: [URLRequest] = []
  private let answer: @Sendable (URLRequest) throws -> Data

  init(_ answer: @escaping @Sendable (URLRequest) throws -> Data) {
    self.answer = answer
  }

  func data(for request: URLRequest) async throws -> Data {
    requests.append(request)
    return try answer(request)
  }

  var urls: [String] { requests.map { $0.url!.absoluteString } }
}

/// Holds every caller until the test lets it go, so no test depends on real time.
actor Held<Item: Sendable, Value: Sendable> {
  /// False for a service that answers although its caller has given up.
  private let cancellable: Bool
  private(set) var items: [Item] = []
  private(set) var cancelled: Set<Int> = []
  private var waiting: [Int: CheckedContinuation<Value, any Error>] = [:]

  init(cancellable: Bool = true) {
    self.cancellable = cancellable
  }

  func hold(_ item: Item) async throws -> Value {
    let index = items.count
    items.append(item)
    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        if Task.isCancelled && cancellable {
          cancelled.insert(index)
          continuation.resume(throwing: CancellationError())
        } else {
          waiting[index] = continuation
        }
      }
    } onCancel: {
      Task { await self.cancel(index) }
    }
  }

  func release(_ index: Int, _ result: Result<Value, any Error>) {
    waiting.removeValue(forKey: index)?.resume(with: result)
  }

  /// Waits until this many callers have arrived.
  func reach(_ count: Int) async throws {
    while items.count < count { try await Task.sleep(for: .milliseconds(5)) }
  }

  /// Waits until the caller with this number has been cancelled.
  func reachCancelled(_ index: Int) async throws {
    while !cancelled.contains(index) { try await Task.sleep(for: .milliseconds(5)) }
  }

  private func cancel(_ index: Int) {
    guard cancellable, let continuation = waiting.removeValue(forKey: index) else { return }
    cancelled.insert(index)
    continuation.resume(throwing: CancellationError())
  }
}

struct HeldHTTP: HTTP {
  var held = Held<URLRequest, Data>()

  func data(for request: URLRequest) async throws -> Data {
    try await held.hold(request)
  }
}

actor FakeGeocoder: Geocoder {
  private(set) var asked: [String] = []
  private let place: Place?
  private let error: (any Error)?

  init(_ place: Place? = nil, error: (any Error)? = nil) {
    self.place = place
    self.error = error
  }

  func find(_ text: String) async throws -> Place? {
    asked.append(text)
    if let error { throw error }
    return place
  }
}

func json(_ text: String) -> Data { Data(text.utf8) }

/// A window of this size on the screen of the app the tests run in.
@MainActor func testWindow(_ size: CGSize) throws -> UIWindow {
  let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
  let window = UIWindow(windowScene: scene)
  window.frame = CGRect(origin: .zero, size: size)
  return window
}
