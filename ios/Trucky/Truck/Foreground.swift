/// iOS stops an app that uses the graphics chip in the background: waits while it is there.
@MainActor func waitForForeground(while inBackground: () -> Bool) async throws {
  while inBackground() { try await Task.sleep(for: .milliseconds(100)) }
}
