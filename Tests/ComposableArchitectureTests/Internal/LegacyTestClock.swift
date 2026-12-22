#if !ReliableConcurrency
  import Clocks
  import ComposableArchitecture
  import Foundation

  final class TestClock<Duration: DurationProtocol & Hashable>: _Clock, @unchecked Sendable {
    typealias Instant = Clocks.TestClock<Duration>.Instant
    private typealias Sleep = (
      id: UUID, deadline: Instant, continuation: AsyncThrowingStream<Never, any Error>.Continuation
    )

    var minimumResolution: Duration { .zero }
    private let state: LockIsolated<(now: Instant, sleeps: [Sleep])>
    init(now: Instant) { state = LockIsolated((now, [])) }

    var now: Instant { state.withValue { $0.now } }

    func sleep(until deadline: Instant, tolerance: Duration? = nil) async throws {
      try Task.checkCancellation()
      let id = UUID()
      let stream: AsyncThrowingStream<Never, any Error>? = state.withValue { state in
        guard deadline >= state.now else { return nil }
        let (stream, continuation) = AsyncThrowingStream<Never, any Error>.makeStream()
        state.sleeps.append((id, deadline, continuation))
        return stream
      }
      guard let stream else { return }
      defer { state.withValue { $0.sleeps.removeAll { $0.id == id } } }
      for try await _ in stream {}
      try Task.checkCancellation()
    }

    func advance(by duration: Duration = .zero) async {
      let deadline = now.advanced(by: duration)
      while true {
        await Task.megaYield()
        let next: Sleep? = state.withValue { state in
          guard
            let index = state.sleeps.indices.min(by: {
              state.sleeps[$0].deadline < state.sleeps[$1].deadline
            }),
            state.sleeps[index].deadline <= deadline
          else {
            state.now = deadline
            return nil
          }
          state.now = state.sleeps[index].deadline
          return state.sleeps.remove(at: index)
        }
        guard let next else { break }
        next.continuation.finish()
      }
      await Task.megaYield()
    }

    func run() async throws {
      await Task.megaYield()
      while let deadline = state.withValue({ $0.sleeps.map(\.deadline).min() }) {
        try Task.checkCancellation()
        await advance(by: now.duration(to: deadline))
      }
    }
  }

  extension TestClock where Duration == Swift.Duration {
    convenience init() { self.init(now: Instant()) }
  }

  #if compiler(>=6.2)
    typealias _Clock = NonsendingClock
  #else
    // NB: 'NonsendingClock' requires Clocks 2, which the package only depends on in Swift 6.2+.
    typealias _Clock = Clock
  #endif
#endif
