import os

/// Ends the wait for one drawing, once. RealityKit lets go of the completion of a drawing
/// it gives up without calling it: held by that completion, this goes with it and ends the
/// wait as failed. No time limit is needed.
final class DrawingEnd: Sendable {
  private let end: OSAllocatedUnfairLock<(@Sendable (Result<Void, any Error>) -> Void)?>

  init(_ end: @escaping @Sendable (Result<Void, any Error>) -> Void) {
    self.end = OSAllocatedUnfairLock(initialState: end)
  }

  /// Only the first call counts, from any thread.
  func callAsFunction(_ result: Result<Void, any Error>) {
    let first = end.withLock { end in
      defer { end = nil }
      return end
    }
    first?(result)
  }

  deinit { self(.failure(TruckError.notDrawn)) }
}

/// Waits for one drawing, and has it made again when it fails: three times in all, as one
/// failure is not the end. `before` is awaited ahead of each try, and what it throws ends
/// it at once. `draw` hands `onComplete` to what draws.
@MainActor func awaitDrawing(
  before: @MainActor () async throws -> Void,
  draw: @MainActor (_ onComplete: @escaping @Sendable () -> Void) throws -> Void
) async throws {
  var tries = 0
  while true {
    try await before()
    do {
      return try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
        let end = DrawingEnd { done.resume(with: $0) }
        do {
          try draw { end(.success(())) }
        } catch {
          end(.failure(error))
        }
      }
    } catch {
      // A drawing nobody waits for any more is not made again.
      try Task.checkCancellation()
      tries += 1
      if tries == 3 { throw error }
    }
  }
}
