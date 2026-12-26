import UIKit

/// The refreshes of the screen, for what moves with every one of them.
@MainActor final class ScreenClock: NSObject {
  private let times: AsyncStream<Double>.Continuation

  private init(_ times: AsyncStream<Double>.Continuation) { self.times = times }

  /// The time of each refresh in seconds, until who listens stops. Of the refreshes missed
  /// meanwhile only the last one comes.
  static func times() -> AsyncStream<Double> {
    let (stream, continuation) = AsyncStream<Double>.makeStream(
      bufferingPolicy: .bufferingNewest(1))
    nonisolated(unsafe) let link = CADisplayLink(
      target: ScreenClock(continuation), selector: #selector(refresh))
    link.add(to: .main, forMode: .common)
    continuation.onTermination = { _ in Task { @MainActor in link.invalidate() } }
    return stream
  }

  @objc private func refresh(_ link: CADisplayLink) { times.yield(link.targetTimestamp) }
}
