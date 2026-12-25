import Foundation
import Testing
import os

@testable import Trucky

/// What the ends of a wait were: nil for drawn.
private final class Ends: Sendable {
  private let seen = OSAllocatedUnfairLock<[TruckError?]>(initialState: [])
  var all: [TruckError?] { seen.withLock { $0 } }

  func end() -> DrawingEnd {
    DrawingEnd { [seen] result in
      let error: TruckError? = if case .failure(let e) = result { e as? TruckError } else { nil }
      seen.withLock { $0.append(error) }
    }
  }
}

struct DrawingEndTests {
  @Test func calledItEndsOnce() {
    let ends = Ends()
    let end = ends.end()
    end(.success(()))
    end(.success(()))
    #expect(ends.all == [nil])
  }

  @Test func letGoWithoutACallItEndsAsNotDrawn() {
    let ends = Ends()
    var closure: (@Sendable () -> Void)?
    do {
      let end = ends.end()
      closure = { end(.success(())) }
    }
    #expect(ends.all == [] && closure != nil)
    closure = nil
    #expect(ends.all == [.notDrawn])
  }

  @Test func calledAndThenLetGoItEndsOnce() {
    let ends = Ends()
    do {
      let end = ends.end()
      end(.success(()))
    }
    #expect(ends.all == [nil])
  }

  @Test func calledFromManyThreadsItEndsOnce() {
    for _ in 0..<100 {
      let ends = Ends()
      do {
        let end = ends.end()
        DispatchQueue.concurrentPerform(iterations: 8) { _ in end(.success(())) }
      }
      #expect(ends.all == [nil])
    }
  }
}

/// A `draw` that does with each drawing what the test says: the last one for all after it.
@MainActor private final class Draws {
  enum Outcome { case drawn, dropped, droppedLater, thrown }
  private let outcomes: [Outcome]
  private(set) var tries = 0
  private(set) var asked = 0
  private(set) var result: Result<Void, any Error>?

  init(_ outcomes: Outcome...) { self.outcomes = outcomes }

  /// Not awaited by the test itself: a wait that never ends would not stop at its time limit.
  func start(before: @escaping @MainActor (Int) throws -> Void = { _ in }) async throws {
    Task {
      do {
        try await awaitDrawing {
          asked += 1
          try before(asked)
        } draw: { onComplete in
          let outcome = outcomes[min(tries, outcomes.count - 1)]
          tries += 1
          switch outcome {
          case .drawn: onComplete()
          case .dropped: break
          case .droppedLater:
            Task.detached {
              try? await Task.sleep(for: .milliseconds(20))
              _ = onComplete
            }
          case .thrown: throw Down()
          }
        }
        result = .success(())
      } catch {
        result = .failure(error)
      }
    }
    while result == nil { try await Task.sleep(for: .milliseconds(1)) }
  }

  var failure: (any Error)? {
    if case .failure(let error) = result { error } else { nil }
  }
}

@MainActor @Suite(.timeLimit(.minutes(1))) struct AwaitDrawingTests {
  @Test func aDrawingThatIsThereIsNotMadeAgain() async throws {
    let draws = Draws(.drawn)
    try await draws.start()
    #expect(draws.failure == nil && draws.tries == 1 && draws.asked == 1)
  }

  @Test(arguments: [false, true])
  func aDrawingThatIsGivenUpIsMadeAgain(later: Bool) async throws {
    let gone: Draws.Outcome = later ? .droppedLater : .dropped
    let draws = Draws(gone, gone, .drawn)
    try await draws.start()
    #expect(draws.failure == nil && draws.tries == 3 && draws.asked == 3)
  }

  @Test(arguments: [false, true])
  func afterThreeGivenUpItFails(later: Bool) async throws {
    let draws = Draws(later ? .droppedLater : .dropped)
    try await draws.start()
    #expect(draws.failure as? TruckError == .notDrawn && draws.tries == 3 && draws.asked == 3)
  }

  @Test func aDrawingThatThrowsIsMadeAgain() async throws {
    let draws = Draws(.thrown, .drawn)
    try await draws.start()
    #expect(draws.failure == nil && draws.tries == 2)
    let never = Draws(.thrown)
    try await never.start()
    #expect(never.failure is Down && never.tries == 3)
  }

  @Test func aCancelledDrawingIsNotTriedAgain() async throws {
    var tries = 0
    let drawing = Task {
      try await awaitDrawing {
      } draw: { onComplete in
        tries += 1
        // Cancelled while RealityKit draws, which then gives the drawing up.
        withUnsafeCurrentTask { $0?.cancel() }
      }
    }
    await #expect(throws: CancellationError.self) { try await drawing.value }
    #expect(tries == 1)
  }

  // Also ahead of another try: not in the background, not after leaving.
  @Test func noTryWithoutLeave() async throws {
    let draws = Draws(.dropped)
    try await draws.start { if $0 == 2 { throw CancellationError() } }
    #expect(draws.failure is CancellationError && draws.tries == 1 && draws.asked == 2)
  }
}
