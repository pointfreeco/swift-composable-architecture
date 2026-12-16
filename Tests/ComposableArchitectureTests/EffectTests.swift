import Combine
@_spi(Canary) @_spi(Internals) import ComposableArchitecture
import XCTest

final class EffectTests: BaseTCATestCase {
  var cancellables: Set<AnyCancellable> = []
  let mainQueue = DispatchQueue.test

  func testConcatenate() async {
    await withMainSerialExecutor {
      let clock = TestClock()
      let values = LockIsolated<[Int]>([])

      let effect = Effect<Int>.concatenate(
        (1...3).map { count in
          .run { send in
            try await clock.sleep(for: .seconds(count))
            await send(count)
          }
        }
      )

      let task = Task {
        for await n in effect.actions {
          values.withValue { $0.append(n) }
        }
      }

      XCTAssertEqual(values.value, [])

      await clock.advance(by: .seconds(1))
      XCTAssertEqual(values.value, [1])

      await clock.advance(by: .seconds(2))
      XCTAssertEqual(values.value, [1, 2])

      await clock.advance(by: .seconds(3))
      XCTAssertEqual(values.value, [1, 2, 3])

      await clock.run()
      XCTAssertEqual(values.value, [1, 2, 3])

      await task.value
    }
  }

  func testConcatenateOneEffect() async {
    await withMainSerialExecutor { [mainQueue] in
      let values = LockIsolated<[Int]>([])

      let effect = Effect<Int>.concatenate(
        .publisher { Just(1).delay(for: 1, scheduler: mainQueue) }
      )

      let task = Task {
        for await n in effect.actions {
          values.withValue { $0.append(n) }
        }
      }

      XCTAssertEqual(values.value, [])

      await mainQueue.advance(by: 1)
      XCTAssertEqual(values.value, [1])

      await mainQueue.run()
      XCTAssertEqual(values.value, [1])

      await task.value
    }
  }

  func testMerge() async {
    await withMainSerialExecutor {
      let clock = TestClock()

      let effect = Effect<Int>.merge(
        (1...3).map { count in
          .run { send in
            try await clock.sleep(for: .seconds(count))
            await send(count)
          }
        }
      )

      let values = LockIsolated<[Int]>([])

      let task = Task {
        for await n in effect.actions {
          values.withValue { $0.append(n) }
        }
      }

      XCTAssertEqual(values.value, [])

      await clock.advance(by: .seconds(1))
      XCTAssertEqual(values.value, [1])

      await clock.advance(by: .seconds(1))
      XCTAssertEqual(values.value, [1, 2])

      await clock.advance(by: .seconds(1))
      XCTAssertEqual(values.value, [1, 2, 3])

      await task.value
    }
  }

  func testDoubleCancelInFlight() async {
    var result: Int?

    let effect = Effect.send(42)
      .cancellable(id: "id", cancelInFlight: true)
      .cancellable(id: "id", cancelInFlight: true)

    for await n in effect.actions {
      XCTAssertNil(result)
      result = n
    }

    XCTAssertEqual(result, 42)
  }

  @Reducer
  fileprivate struct Feature_testDependenciesTransferredToEffects_Task {
    enum Action: Equatable {
      case tap
      case response(Int)
    }
    @Dependency(\.date) var date
    var body: some Reducer<Int, Action> {
      Reduce { state, action in
        switch action {
        case .tap:
          return .run { send in
            await send(.response(Int(self.date.now.timeIntervalSinceReferenceDate)))
          }
        case .response(let value):
          state = value
          return .none
        }
      }
    }
  }
  func testDependenciesTransferredToEffects_Task() async {
    let store = await TestStore(initialState: 0) {
      Feature_testDependenciesTransferredToEffects_Task()
        .dependency(\.date, .constant(.init(timeIntervalSinceReferenceDate: 1_234_567_890)))
    }

    await store.send(.tap).finish(timeout: .seconds(1))
    await store.receive(.response(1_234_567_890)) {
      $0 = 1_234_567_890
    }
  }

  @Reducer
  fileprivate struct Feature_testDependenciesTransferredToEffects_Run {
    enum Action: Equatable {
      case tap
      case response(Int)
    }
    @Dependency(\.date) var date
    var body: some Reducer<Int, Action> {
      Reduce { state, action in
        switch action {
        case .tap:
          return .run { send in
            await send(.response(Int(self.date.now.timeIntervalSinceReferenceDate)))
          }
        case .response(let value):
          state = value
          return .none
        }
      }
    }
  }

  func testDependenciesTransferredToEffects_Run() async {
    let store = await TestStore(initialState: 0) {
      Feature_testDependenciesTransferredToEffects_Run()
        .dependency(\.date, .constant(.init(timeIntervalSinceReferenceDate: 1_234_567_890)))
    }

    await store.send(.tap).finish(timeout: .seconds(1))
    await store.receive(.response(1_234_567_890)) {
      $0 = 1_234_567_890
    }
  }

  func testMap() async {
    @Dependency(\.date) var date
    let effect = withDependencies {
      $0.date.now = Date(timeIntervalSince1970: 1_234_567_890)
    } operation: {
      Effect.send(()).map { date() }
    }
    var output: Date?
    for await date in effect.actions {
      XCTAssertNil(output)
      output = date
    }
    XCTAssertEqual(output, Date(timeIntervalSince1970: 1_234_567_890))

    do {
      let effect = withDependencies {
        $0.date.now = Date(timeIntervalSince1970: 1_234_567_890)
      } operation: {
        Effect<Void>.run { send in await send(()) }.map { date() }
      }
      output = nil
      for await date in effect.actions {
        XCTAssertNil(output)
        output = date
      }
      XCTAssertEqual(output, Date(timeIntervalSince1970: 1_234_567_890))
    }
  }

  @MainActor
  func testPublisher_CancelStoreTaskOnMainThread() async {
    let didCancel = LockIsolated(false)
    let store = storeWithLongLivingPublisher { didCancel.setValue(true) }
    let task = store.send(())
    await Task.yield()
    task.cancel()
    await task.finish()
    XCTAssertEqual(didCancel.value, true)
    XCTAssertEqual(store.effectCancellables.count, 0)
  }

  @MainActor
  func testPublisher_CancelStoreTaskOffMainThread() async {
    let didCancel = LockIsolated(false)
    let store = storeWithLongLivingPublisher { didCancel.setValue(true) }
    let task = store.send(())
    await Task.yield()
    await Task.detached {
      XCTAssertFalse(Thread.isMainThread)
      task.cancel()
    }
    .value
    await task.finish()
    XCTAssertEqual(didCancel.value, true)
    XCTAssertEqual(store.effectCancellables.count, 0)
  }

  @MainActor
  private func storeWithLongLivingPublisher(
    onCancel: @escaping @Sendable () -> Void
  ) -> Store<Int, Void> {
    Store(initialState: 0) {
      Reduce { _, _ in
        .publisher {
          Empty(completeImmediately: false).handleEvents(receiveCancel: onCancel)
        }
      }
    }
  }

  func testCanary1() async {
    for _ in 1...100 {
      let task = TestStoreTask(rawValue: Task {}, timeout: .seconds(1))
      await task.finish()
    }
  }
  func testCanary2() async {
    for _ in 1...100 {
      let task = TestStoreTask(rawValue: nil, timeout: .seconds(1))
      await task.finish()
    }
  }
}
