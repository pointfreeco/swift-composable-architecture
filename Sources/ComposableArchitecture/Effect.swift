@preconcurrency import Combine
import Foundation
import SwiftUI

#if ReliableConcurrency && compiler(>=6.2)
  public typealias EffectOperation<Action> =
    nonisolated(nonsending) @Sendable (_ send: Send<Action>) async -> Void
  public typealias EffectThrowingOperation<Action> =
    nonisolated(nonsending) @Sendable (_ send: Send<Action>) async throws -> Void
  public typealias EffectErrorHandler<Action> = (
    nonisolated(nonsending) @Sendable (_ error: any Error, _ send: Send<Action>) async -> Void
  )
#else
  public typealias EffectOperation<Action> = @Sendable (_ send: Send<Action>) async -> Void
  public typealias EffectThrowingOperation<Action> =
    @Sendable (_ send: Send<Action>) async throws -> Void
  public typealias EffectErrorHandler<Action> = (
    @Sendable (_ error: any Error, _ send: Send<Action>) async -> Void
  )
#endif

public struct Effect<Action>: Sendable {
  @usableFromInline
  enum Operation: Sendable {
    case none
    case publisher(AnyPublisher<Action, Never>)
    case run(
      name: String? = nil,
      priority: TaskPriority? = nil,
      operation: EffectOperation<Action>
    )
  }

  @usableFromInline
  let operation: Operation

  @usableFromInline
  init(operation: Operation) {
    self.operation = operation
  }
}

/// A convenience type alias for referring to an effect of a given reducer's domain.
///
/// Instead of specifying the action:
///
/// ```swift
/// let effect: Effect<Feature.Action>
/// ```
///
/// You can specify the reducer:
///
/// ```swift
/// let effect: EffectOf<Feature>
/// ```
public typealias EffectOf<R: Reducer> = Effect<R.Action>

// MARK: - Creating Effects

extension Effect {
  /// An effect that does nothing and completes immediately. Useful for situations where you must
  /// return an effect, but you don't need to do anything.
  @inlinable
  public static var none: Self {
    Self(operation: .none)
  }

  /// Wraps an asynchronous unit of work that can emit actions any number of times in an effect.
  ///
  /// For example, if you had an async sequence in a dependency client:
  ///
  /// ```swift
  /// struct EventsClient {
  ///   var events: () -> any AsyncSequence<Event, Never>
  /// }
  /// ```
  ///
  /// Then you could attach to it in a `run` effect by using `for await` and sending each action of
  /// the stream back into the system:
  ///
  /// ```swift
  /// case .startButtonTapped:
  ///   return .run { send in
  ///     for await event in self.events() {
  ///       send(.event(event))
  ///     }
  ///   }
  /// ```
  ///
  /// See ``Send`` for more information on how to use the `send` argument passed to `run`'s closure.
  ///
  /// The closure provided to ``run(priority:operation:catch:fileID:filePath:line:column:)`` is
  /// allowed to throw, but any non-cancellation errors thrown will cause a runtime warning when run
  /// in the simulator or on a device, and will cause a test failure in tests. To catch
  /// non-cancellation errors use the `catch` trailing closure.
  ///
  /// - Parameters:
  ///   - priority: Priority of the underlying task. If `nil`, the priority will come from
  ///     `Task.currentPriority`.
  ///   - name: An optional name to associate with the task that runs this effect.
  ///   - operation: The operation to execute.
  ///   - handler: An error handler, invoked if the operation throws an error other than
  ///     `CancellationError`.
  ///   - fileID: The fileID.
  ///   - filePath: The filePath.
  ///   - line: The line.
  ///   - column: The column.
  /// - Returns: An effect wrapping the given asynchronous work.
  public static func run(
    priority: TaskPriority? = nil,
    name: String? = nil,
    operation: @escaping EffectThrowingOperation<Action>,
    catch handler: EffectErrorHandler<Action>? = nil,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Self {
    withEscapedDependencies { escaped in
      Self(
        operation: .run(name: name, priority: priority) { send in
          await escaped.yield {
            do {
              try await operation(send)
            } catch is CancellationError {
              return
            } catch {
              guard !Task.isCancelled
              else { return }
              guard let handler else {
                reportIssue(
                  """
                  An "Effect.run" returned from "\(fileID):\(line)" threw an unhandled error.

                  \(String(customDumping: error).indent(by: 4))

                  All non-cancellation errors must be explicitly handled via the "catch" parameter \
                  on "Effect.run", or via a "do" block.
                  """,
                  fileID: fileID,
                  filePath: filePath,
                  line: line,
                  column: column
                )
                return
              }
              await handler(error, send)
            }
          }
        }
      )
    }
  }

  /// Initializes an effect that immediately emits the action passed in.
  ///
  /// > Note: We do not recommend using `Effect.send` to share logic. Instead, limit usage to
  /// > child-parent communication, where a child may want to emit a "delegate" action for a parent
  /// > to listen to.
  /// >
  /// > For more information, see <doc:Performance#Sharing-logic-with-actions>.
  ///
  /// - Parameter action: The action that is immediately emitted by the effect.
  public static func send(_ action: Action) -> Self {
    Self(operation: .publisher(Just(action).eraseToAnyPublisher()))
  }
}

/// A type that can send actions back into the system when used from
/// ``Effect/run(priority:operation:catch:fileID:filePath:line:column:)``.
///
/// This type implements [`callAsFunction`][callAsFunction] so that you invoke it as a function
/// rather than calling methods on it:
///
/// ```swift
/// return .run { send in
///   await send(.started)
///   for await event in self.events {
///     send(.event(event))
///   }
///   await send(.finished)
/// }
/// ```
///
/// You can also send actions with animation and transaction:
///
/// ```swift
/// await send(.started, animation: .spring())
/// await send(.finished, transaction: .init(animation: .default))
/// ```
///
/// See ``Effect/run(priority:operation:catch:fileID:filePath:line:column:)`` for more information on how to
/// use this value to construct effects that can emit any number of times in an asynchronous
/// context.
///
/// [callAsFunction]: https://docs.swift.org/swift-book/ReferenceManual/Declarations.html#ID622
@MainActor
public struct Send<Action>: Sendable {
  let send: @MainActor @Sendable (Action) -> Void

  public init(send: @escaping @MainActor @Sendable (Action) -> Void) {
    self.send = send
  }

  /// Sends an action back into the system from an effect.
  ///
  /// - Parameter action: An action.
  public func callAsFunction(_ action: Action) {
    guard !Task.isCancelled else { return }
    self.send(action)
  }

  /// Sends an action back into the system from an effect with animation.
  ///
  /// - Parameters:
  ///   - action: An action.
  ///   - animation: An animation.
  public func callAsFunction(_ action: Action, animation: Animation?) {
    callAsFunction(action, transaction: Transaction(animation: animation))
  }

  /// Sends an action back into the system from an effect with transaction.
  ///
  /// - Parameters:
  ///   - action: An action.
  ///   - transaction: A transaction.
  public func callAsFunction(_ action: Action, transaction: Transaction) {
    guard !Task.isCancelled else { return }
    withTransaction(transaction) {
      self(action)
    }
  }
}

public typealias SendOf<R: Reducer> = Send<R.Action>

// MARK: - Composing Effects

extension Effect {
  /// Merges a variadic list of effects together into a single effect, which runs the effects at the
  /// same time.
  ///
  /// - Parameter effects: A variadic list of effects.
  /// - Returns: A new effect
  @inlinable
  public static func merge(_ effects: Self...) -> Self {
    Self.merge(effects)
  }

  /// Merges a sequence of effects together into a single effect, which runs the effects at the same
  /// time.
  ///
  /// - Parameter effects: A sequence of effects.
  /// - Returns: A new effect
  @inlinable
  public static func merge(_ effects: some Sequence<Self>) -> Self {
    effects.reduce(.none) { $0.merge(with: $1) }
  }

  /// Merges this effect and another into a single effect that runs both at the same time.
  ///
  /// - Parameter other: Another effect.
  /// - Returns: An effect that runs this effect and the other at the same time.
  @inlinable
  public func merge(with other: Self) -> Self {
    switch (self.operation, other.operation) {
    case (_, .none):
      return self
    case (.none, _):
      return other
    case (.publisher, .publisher), (.run, .publisher), (.publisher, .run):
      return Self(
        operation: .publisher(
          Publishers.Merge(
            _EffectPublisher(self),
            _EffectPublisher(other)
          )
          .eraseToAnyPublisher()
        )
      )
    case (
      .run(let lhsName, let lhsPriority, let lhsOperation),
      .run(let rhsName, let rhsPriority, let rhsOperation)
    ):
      return Self(
        operation: .run { send in
          #if ReliableConcurrency && compiler(>=6.2)
            let lhs = await _runEffect(
              name: lhsName,
              priority: lhsPriority,
              operation: lhsOperation,
              send: send
            )
            let rhs = await _runEffect(
              name: rhsName,
              priority: rhsPriority,
              operation: rhsOperation,
              send: send
            )
            await lhs.cancellableValue
            await rhs.cancellableValue
          #else
            await withTaskGroup(of: Void.self) { group in
              group.addTask(name: lhsName, priority: lhsPriority) {
                await lhsOperation(send)
              }
              group.addTask(name: rhsName, priority: rhsPriority) {
                await rhsOperation(send)
              }
            }
          #endif
        }
      )
    }
  }

  /// Concatenates a variadic list of effects together into a single effect, which runs the effects
  /// one after the other.
  ///
  /// - Parameter effects: A variadic list of effects.
  /// - Returns: A new effect
  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Sequence work directly in a '.run' instead")
  #else
    @available(
      iOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      macOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      tvOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      watchOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
  #endif
  @inlinable
  public static func concatenate(_ effects: Self...) -> Self {
    Self.concatenate(effects)
  }

  /// Concatenates a collection of effects together into a single effect, which runs the effects one
  /// after the other.
  ///
  /// - Parameter effects: A collection of effects.
  /// - Returns: A new effect
  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Sequence work directly in a '.run' instead")
  #else
    @available(
      iOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      macOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      tvOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      watchOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
  #endif
  @inlinable
  public static func concatenate(_ effects: some Collection<Self>) -> Self {
    effects.reduce(.none) { $0.concatenate(with: $1) }
  }

  /// Concatenates this effect and another into a single effect that first runs this effect, and
  /// after it completes or is cancelled, runs the other.
  ///
  /// - Parameter other: Another effect.
  /// - Returns: An effect that runs this effect, and after it completes or is cancelled, runs the
  ///   other.
  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Sequence work directly in a '.run' instead")
  #else
    @available(
      iOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      macOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      tvOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
    @available(
      watchOS,
      deprecated: 9999,
      message: "Sequence work directly in a '.run' instead"
    )
  #endif
  @inlinable
  @_disfavoredOverload
  public func concatenate(with other: Self) -> Self {
    switch (self.operation, other.operation) {
    case (_, .none):
      return self
    case (.none, _):
      return other
    case (.publisher, .publisher), (.run, .publisher), (.publisher, .run):
      return Self(
        operation: .publisher(
          Publishers.Concatenate(
            prefix: _EffectPublisher(self),
            suffix: _EffectPublisher(other)
          )
          .eraseToAnyPublisher()
        )
      )
    case (
      .run(let lhsName, let lhsPriority, let lhsOperation),
      .run(let rhsName, let rhsPriority, let rhsOperation)
    ):
      return Self(
        operation: .run { send in
          if let lhsPriority {
            #if ReliableConcurrency && compiler(>=6.2)
              await _runEffect(
                name: lhsName,
                priority: lhsPriority,
                operation: lhsOperation,
                send: send
              )
              .cancellableValue
            #else
              await Task(name: lhsName, priority: lhsPriority) { await lhsOperation(send) }
                .cancellableValue
            #endif
          } else {
            await lhsOperation(send)
          }
          if let rhsPriority {
            #if ReliableConcurrency && compiler(>=6.2)
              await _runEffect(
                name: rhsName,
                priority: rhsPriority,
                operation: rhsOperation,
                send: send
              )
              .cancellableValue
            #else
              await Task(name: rhsName, priority: rhsPriority) { await rhsOperation(send) }
                .cancellableValue
            #endif
          } else {
            await rhsOperation(send)
          }
        }
      )
    }
  }

  /// Transforms all elements from the upstream effect with a provided closure.
  ///
  /// - Parameter transform: A closure that transforms the upstream effect's action to a new action.
  /// - Returns: A publisher that uses the provided closure to map elements from the upstream effect
  ///   to new elements that it then publishes.
  #if ComposableArchitecture2Deprecations
    @available(
      *,
      deprecated,
      message: "Avoid transforming effects; construct them directly in a feature instead"
    )
  #else
    @available(
      iOS,
      deprecated: 9999,
      message: "Avoid transforming effects; construct them directly in a feature instead"
    )
    @available(
      macOS,
      deprecated: 9999,
      message: "Avoid transforming effects; construct them directly in a feature instead"
    )
    @available(
      tvOS,
      deprecated: 9999,
      message: "Avoid transforming effects; construct them directly in a feature instead"
    )
    @available(
      watchOS,
      deprecated: 9999,
      message: "Avoid transforming effects; construct them directly in a feature instead"
    )
  #endif
  @inlinable
  public func map<T>(_ transform: @escaping @Sendable (Action) -> T) -> Effect<T> {
    switch self.operation {
    case .none:
      return .none
    case .publisher(let publisher):
      return .init(
        operation: .publisher(
          publisher
            .map(
              withEscapedDependencies { escaped in
                { action in
                  escaped.yield {
                    transform(action)
                  }
                }
              }
            )
            .eraseToAnyPublisher()
        )
      )
    case .run(let name, let priority, let operation):
      return withEscapedDependencies { escaped in
        .init(
          operation: .run(name: name, priority: priority) { send in
            await escaped.yield {
              await operation(
                Send { action in
                  send(transform(action))
                }
              )
            }
          }
        )
      }
    }
  }
}

#if swift(<6.2)
  // NB: Backwards-compatible shims.
  extension Task {
    @discardableResult
    @usableFromInline
    init(
      name: String?,
      priority: TaskPriority? = nil,
      operation: @escaping @Sendable () async -> Success
    ) where Failure == Never {
      self.init(priority: priority, operation: operation)
    }

    @discardableResult
    @usableFromInline
    init(
      name: String?,
      priority: TaskPriority? = nil,
      operation: @escaping @Sendable () async throws -> Success
    ) where Failure == any Error {
      self.init(priority: priority, operation: operation)
    }
  }

  extension TaskGroup {
    @usableFromInline
    mutating func addTask(
      name: String?,
      priority: TaskPriority? = nil,
      operation: @escaping @Sendable () async -> ChildTaskResult
    ) {
      addTask(priority: priority, operation: operation)
    }
  }
#endif

#if ReliableConcurrency && compiler(>=6.2)
  @MainActor
  @usableFromInline
  func _runEffect<Action>(
    name: String?,
    priority: TaskPriority?,
    operation: @escaping EffectOperation<Action>,
    send: Send<Action>
  ) -> Task<Void, Never> {
    let isCancelled = Task.isCancelled
    return Task.immediateOnMainActorIfReliable(name: name, priority: priority) {
      if isCancelled {
        withUnsafeCurrentTask { $0?.cancel() }
      }
      await operation(send)
    }
  }
#endif
