extension Task where Failure == Never {
  @discardableResult
  @MainActor
  static func immediateOnMainActorIfReliable(
    name: String? = nil,
    priority: TaskPriority? = nil,
    @_implicitSelfCapture operation: @escaping @MainActor @Sendable () async -> Success
  ) -> Task<Success, Never> {
    #if ReliableConcurrency
      #if compiler(>=6.2)
        if #available(iOS 26, macOS 26, tvOS 26, visionOS 26, watchOS 26, *) {
          return Task.immediate(name: name, priority: priority, operation: operation)
        }
      #endif
      if #available(iOS 17, macOS 14, tvOS 17, watchOS 10, *) {
        return Task.startOnMainActor(priority: priority, operation)
      } else {
        return Task(name: name, priority: priority, operation: operation)
      }
    #else
      return Task(name: name, priority: priority, operation: operation)
    #endif
  }
}

extension Task where Failure == any Error {
  @discardableResult
  @MainActor
  static func immediateOnMainActorIfReliable(
    name: String? = nil,
    priority: TaskPriority? = nil,
    @_implicitSelfCapture operation: @escaping @MainActor @Sendable () async throws -> Success
  ) -> Task<Success, any Error> {
    #if ReliableConcurrency
      #if compiler(>=6.2)
        if #available(iOS 26, macOS 26, tvOS 26, visionOS 26, watchOS 26, *) {
          return Task.immediate(name: name, priority: priority, operation: operation)
        }
      #endif
      if #available(iOS 17, macOS 14, tvOS 17, watchOS 10, *) {
        return Task.startOnMainActor(priority: priority, operation)
      } else {
        return Task(name: name, priority: priority, operation: operation)
      }
    #else
      return Task(name: name, priority: priority, operation: operation)
    #endif
  }
}

#if ReliableConcurrency
  extension Task where Failure == Never {
    @_silgen_name("$sScTss5NeverORs_rlE16startOnMainActor8priority_ScTyxABGScPSg_xyYaYbScMYccntFZ")
    @available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
    @discardableResult
    @MainActor
    package static func startOnMainActor(
      priority: TaskPriority? = nil,
      @_inheritActorContext @_implicitSelfCapture _ work:
        consuming @Sendable @escaping @MainActor () async -> Success
    ) -> Task<Success, Never>
  }

  extension Task where Failure == any Error {
    @_silgen_name(
      "$sScTss5Error_pRs_rlE16startOnMainActor8priority_ScTyxsAA_pGScPSg_xyYaYbKScMYccntFZ"
    )
    @available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
    @discardableResult
    @MainActor
    package static func startOnMainActor(
      priority: TaskPriority? = nil,
      @_inheritActorContext @_implicitSelfCapture _ work:
        consuming @Sendable @escaping @MainActor () async throws -> Success
    ) -> Task<Success, any Error>
  }
#endif
