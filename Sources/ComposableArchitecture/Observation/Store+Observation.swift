import SwiftUI

#if canImport(Observation)
  import Observation
#endif

#if !os(visionOS)
  extension Store: Perceptible {}
#endif

extension PresentationState: _ScopableState {
  public static func _scopeKeyPath<Root>(
    _ keyPath: KeyPath<Root, Self>
  ) -> KeyPath<Root, State?> {
    keyPath.appending(path: \.wrappedValue)
  }
  public var _scopeID: AnyHashable? {
    wrappedValue.flatMap(_identifiableID)
  }
}

extension Store where State: ObservableState {
  var observableState: State {
    self._$observationRegistrar.access(self, keyPath: \.currentState)
    return self.currentState
  }

  /// Direct access to state in the store when `State` conforms to ``ObservableState``.
  public var state: State {
    self.observableState
  }

  public subscript<Value>(dynamicMember keyPath: KeyPath<State, Value>) -> Value {
    self.state[keyPath: keyPath]
  }
}

extension Store: Equatable {
  public static nonisolated func == (lhs: Store, rhs: Store) -> Bool {
    lhs === rhs
  }
}

extension Store: Hashable {
  public nonisolated func hash(into hasher: inout Hasher) {
    hasher.combine(ObjectIdentifier(self))
  }
}

extension Store: Identifiable {}

extension Store where State: ObservableState {
  #if ComposableArchitecture2DeprecationOverloads
    public func scope<ChildState, ChildAction>(
      _ stateKeyPath: WritableKeyPath<State, ChildState?>,
      action actionKeyPath: CaseKeyPath<Action, ChildAction>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Store<ChildState, ChildAction>? {
      if !core.canStoreCacheChildren {
        reportIssue(
          uncachedStoreWarning(self),
          fileID: fileID,
          filePath: filePath,
          line: line,
          column: column
        )
      }
      let id = id(state: stateKeyPath, action: actionKeyPath)
      guard let childState = state[keyPath: stateKeyPath]
      else {
        children[id] = nil  // TODO: Eager?
        return nil
      }
      func open(_ core: some Core<State, Action>) -> any Core<ChildState, ChildAction> {
        IfLetCore(
          base: core,
          cachedState: childState,
          stateKeyPath: stateKeyPath,
          actionKeyPath: actionKeyPath
        )
      }
      return scope(id: id, childCore: open(core))
    }
  #endif

  /// Scopes the store to optional child state and actions.
  ///
  /// If your feature holds onto a child feature as an optional:
  ///
  /// ```swift
  /// @Reducer
  /// struct Feature {
  ///   @ObservableState
  ///   struct State {
  ///     var child: Child.State?
  ///     // ...
  ///   }
  ///   enum Action {
  ///     case child(Child.Action)
  ///     // ...
  ///   }
  ///   // ...
  /// }
  /// ```
  ///
  /// …then you can use this `scope` operator in order to transform a store of your feature into
  /// a non-optional store of the child domain:
  ///
  /// ```swift
  /// if let childStore = store.scope(\.child, action: \.child) {
  ///   ChildView(store: childStore)
  /// }
  /// ```
  ///
  /// > Important: This operation should only be used from within a SwiftUI view or within
  /// > `withPerceptionTracking` in order for changes of the optional state to be properly
  /// > observed.
  ///
  /// - Parameters:
  ///   - stateKeyPath: A key path to optional child state.
  ///   - actionKeyPath: A case key path to child actions.
  ///   - fileID: The source `#fileID` associated with the scoping.
  ///   - filePath: The source `#filePath` associated with the scoping.
  ///   - line: The source `#line` associated with the scoping.
  ///   - column: The source `#column` associated with the scoping.
  /// - Returns: An optional store of non-optional child state and actions.
  #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Scope using a writable key path, instead")
  #elseif ComposableArchitecture2DeprecationOverloads
    @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
  #endif
  public func scope<ChildState, ChildAction>(
    _ stateKeyPath: KeyPath<State, ChildState?>,
    action actionKeyPath: CaseKeyPath<Action, ChildAction>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Store<ChildState, ChildAction>? {
    _scope(
      stateKeyPath,
      action: actionKeyPath,
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }

  public func _scope<ChildState, ChildAction>(
    _ stateKeyPath: KeyPath<State, ChildState?>,
    action actionKeyPath: CaseKeyPath<Action, ChildAction>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Store<ChildState, ChildAction>? {
    if !core.canStoreCacheChildren {
      reportIssue(
        uncachedStoreWarning(self),
        fileID: fileID,
        filePath: filePath,
        line: line,
        column: column
      )
    }
    let id = id(state: stateKeyPath, action: actionKeyPath)
    guard let childState = state[keyPath: stateKeyPath]
    else {
      children[id] = nil  // TODO: Eager?
      return nil
    }
    func open(_ core: some Core<State, Action>) -> any Core<ChildState, ChildAction> {
      IfLetCore(
        base: core,
        cachedState: childState,
        stateKeyPath: stateKeyPath,
        actionKeyPath: actionKeyPath
      )
    }
    return scope(id: id, childCore: open(core))
  }

  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #else
    @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #endif
  public func scope<ChildState, ChildAction>(
    state stateKeyPath: KeyPath<State, ChildState?>,
    action actionKeyPath: CaseKeyPath<Action, ChildAction>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Store<ChildState, ChildAction>? {
    scope(
      stateKeyPath,
      action: actionKeyPath,
      fileID: fileID,
      filePath: filePath,
      line: line,
      column: column
    )
  }
}

extension Binding {
  #if ComposableArchitecture2DeprecationOverloads
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: WritableKeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #endif

  /// Scopes the binding of a store to a binding of an optional presentation store.
  ///
  /// Use this operator to derive a binding that can be handed to SwiftUI's various navigation
  /// view modifiers, such as `sheet(item:)`, `popover(item:)`, etc.
  ///
  ///
  /// For example, suppose your feature can present a child feature in a sheet. Then your feature's
  /// domain would hold onto the child's domain using the library's presentation tools (see
  /// <doc:TreeBasedNavigation> for more information on these tools):
  ///
  /// ```swift
  /// @Reducer
  /// struct Feature {
  ///   @ObservableState
  ///   struct State {
  ///     @Presents var child: Child.State?
  ///     // ...
  ///   }
  ///   enum Action {
  ///     case child(PresentationActionOf<Child>)
  ///     // ...
  ///   }
  ///   // ...
  /// }
  /// ```
  ///
  /// Then you can derive a binding to the child domain that can be handed to the `sheet(item:)`
  /// view modifier:
  ///
  /// ```swift
  /// struct FeatureView: View {
  ///   @Bindable var store: StoreOf<Feature>
  ///
  ///   var body: some View {
  ///     // ...
  ///     .sheet(item: $store.scope(\.child, action: \.child)) { store in
  ///       ChildView(store: store)
  ///     }
  ///   }
  /// }
  /// ```
  ///
  /// - Parameters:
  ///   - state: A key path to optional child state.
  ///   - action: A case key path to presentation child actions.
  ///   - fileID: The fileID.
  ///   - filePath: The filePath.
  ///   - line: The line.
  ///   - column: The column.
  /// - Returns: A binding of an optional child store.
  #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Scope using a writable key path, instead")
  #elseif ComposableArchitecture2DeprecationOverloads
    @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
  #endif
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
    _ state: KeyPath<State, Container>,
    action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
  where Value == Store<State, Action> {
    self[
      id: wrappedValue.currentState[keyPath: state]._scopeID,
      state: Container._scopeKeyPath(state),
      action: action,
      isInViewBody: _isInPerceptionTracking,
      fileID: _HashableStaticString(rawValue: fileID),
      filePath: _HashableStaticString(rawValue: filePath),
      line: line,
      column: column
    ]
  }

  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #else
    @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #endif
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
    state: KeyPath<State, Container>,
    action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
  where Value == Store<State, Action> {
    self[
      id: wrappedValue.currentState[keyPath: state]._scopeID,
      state: Container._scopeKeyPath(state),
      action: action,
      isInViewBody: _isInPerceptionTracking,
      fileID: _HashableStaticString(rawValue: fileID),
      filePath: _HashableStaticString(rawValue: filePath),
      line: line,
      column: column
    ]
  }
}

extension ObservedObject.Wrapper {
  #if ComposableArchitecture2DeprecationOverloads
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: WritableKeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where ObjectType == Store<State, Action> {
      let scopedState = Container._scopeKeyPath(state)
      let id = self[dynamicMember: \._currentState].wrappedValue[keyPath: state]._scopeID
      return self[
        dynamicMember:
          \.[
            id: id,
            state: scopedState,
            action: action,
            isInViewBody: _isInPerceptionTracking,
            fileID: _HashableStaticString(rawValue: fileID),
            filePath: _HashableStaticString(rawValue: filePath),
            line: line,
            column: column
          ]
      ]
    }
  #endif

  #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
    @available(*, deprecated, message: "Scope using a writable key path, instead")
  #elseif ComposableArchitecture2DeprecationOverloads
    @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
  #endif
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
    _ state: KeyPath<State, Container>,
    action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
  where ObjectType == Store<State, Action> {
    let scopedState = Container._scopeKeyPath(state)
    let id = self[dynamicMember: \._currentState].wrappedValue[keyPath: state]._scopeID
    return self[
      dynamicMember:
        \.[
          id: id,
          state: scopedState,
          action: action,
          isInViewBody: _isInPerceptionTracking,
          fileID: _HashableStaticString(rawValue: fileID),
          filePath: _HashableStaticString(rawValue: filePath),
          line: line,
          column: column
        ]
    ]
  }

  #if ComposableArchitecture2Deprecations
    @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #else
    @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
  #endif
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
    state: KeyPath<State, Container>,
    action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
    fileID: StaticString = #fileID,
    filePath: StaticString = #filePath,
    line: UInt = #line,
    column: UInt = #column
  ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
  where ObjectType == Store<State, Action> {
    let scopedState = Container._scopeKeyPath(state)
    let id = self[dynamicMember: \._currentState].wrappedValue[keyPath: state]._scopeID
    return self[
      dynamicMember:
        \.[
          id: id,
          state: scopedState,
          action: action,
          isInViewBody: _isInPerceptionTracking,
          fileID: _HashableStaticString(rawValue: fileID),
          filePath: _HashableStaticString(rawValue: filePath),
          line: line,
          column: column
        ]
    ]
  }
}

extension Store {
  fileprivate var _currentState: State {
    get { currentState }
    set {}
  }
}

@available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
extension SwiftUI.Bindable {
  #if ComposableArchitecture2DeprecationOverloads
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      _ state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      return self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      return self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    @available(
      *,
      deprecated,
      message: """
        Use '$store.scope(\\.$destination, action: \\.destination)' (and optional trailing dot syntax '.sheet') instead. For alert or confirmation cases, additional work is needed. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/1.25.5/documentation/composablearchitecture/migratingto1.25#Enum-scopes
        """
    )
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    @available(
      *,
      deprecated,
      message: """
        Use '$store.scope(\\.$destination, action: \\.destination)' (and optional trailing dot syntax '.sheet') instead. For alert or confirmation cases, additional work is needed. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/1.25.5/documentation/composablearchitecture/migratingto1.25#Enum-scopes
        """
    )
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #else
    #if ComposableArchitecture2DeprecationOverloads
      #if ReliableConcurrency && compiler(>=6.2)
        @MainActor
      #else
        @preconcurrency @MainActor
      #endif
      public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
        _ state: WritableKeyPath<State, Container>,
        action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
      ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
      where Value == Store<State, Action> {
        self[
          id: wrappedValue.currentState[keyPath: state]._scopeID,
          state: Container._scopeKeyPath(state),
          action: action,
          isInViewBody: _isInPerceptionTracking,
          fileID: _HashableStaticString(rawValue: fileID),
          filePath: _HashableStaticString(rawValue: filePath),
          line: line,
          column: column
        ]
      }
    #endif

    /// Scopes the binding of a store to a binding of an optional presentation store.
    ///
    /// Use this operator to derive a binding that can be handed to SwiftUI's various navigation
    /// view modifiers, such as `sheet(item:)`, `popover(item:)`, etc.
    ///
    ///
    /// For example, suppose your feature can present a child feature in a sheet. Then your
    /// feature's domain would hold onto the child's domain using the library's presentation tools
    /// (see <doc:TreeBasedNavigation> for more information on these tools):
    ///
    /// ```swift
    /// @Reducer
    /// struct Feature {
    ///   @ObservableState
    ///   struct State {
    ///     @Presents var child: Child.State?
    ///     // ...
    ///   }
    ///   enum Action {
    ///     case child(PresentationActionOf<Child>)
    ///     // ...
    ///   }
    ///   // ...
    /// }
    /// ```
    ///
    /// Then you can derive a binding to the child domain that can be handed to the `sheet(item:)`
    /// view modifier:
    ///
    /// ```swift
    /// struct FeatureView: View {
    ///   @Bindable var store: StoreOf<Feature>
    ///
    ///   var body: some View {
    ///     // ...
    ///     .sheet(item: $store.scope(\.child, action: \.child)) { store in
    ///       ChildView(store: store)
    ///     }
    ///   }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - state: A key path to optional child state.
    ///   - action: A case key path to presentation child actions.
    ///   - fileID: The fileID.
    ///   - filePath: The filePath.
    ///   - line: The line.
    ///   - column: The column.
    /// - Returns: A binding of an optional child store.
    #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
      @available(*, deprecated, message: "Scope using a writable key path, instead")
    #elseif ComposableArchitecture2DeprecationOverloads
      @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #endif
}

@available(iOS, introduced: 13, obsoleted: 17)
@available(macOS, introduced: 10.15, obsoleted: 14)
@available(tvOS, introduced: 13, obsoleted: 17)
@available(watchOS, introduced: 6, obsoleted: 10)
extension Perception.Bindable {
  #if ComposableArchitecture2DeprecationOverloads
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      _ state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    @available(
      *,
      deprecated,
      message: """
        Use '$store.scope(\\.$destination, action: \\.destination)' (and optional trailing dot syntax '.sheet') instead. For alert or confirmation cases, additional work is needed. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/1.25.5/documentation/composablearchitecture/migratingto1.25#Enum-scopes
        """
    )
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #else
    #if ComposableArchitecture2DeprecationOverloads
      public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
        _ state: WritableKeyPath<State, Container>,
        action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
      ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
      where Value == Store<State, Action> {
        self[
          id: wrappedValue.currentState[keyPath: state]._scopeID,
          state: Container._scopeKeyPath(state),
          action: action,
          isInViewBody: _isInPerceptionTracking,
          fileID: _HashableStaticString(rawValue: fileID),
          filePath: _HashableStaticString(rawValue: filePath),
          line: line,
          column: column
        ]
      }
    #endif

    /// Scopes the binding of a store to a binding of an optional presentation store.
    ///
    /// Use this operator to derive a binding that can be handed to SwiftUI's various navigation
    /// view modifiers, such as `sheet(item:)`, `popover(item:)`, etc.
    ///
    ///
    /// For example, suppose your feature can present a child feature in a sheet. Then your
    /// feature's domain would hold onto the child's domain using the library's presentation tools
    /// (see <doc:TreeBasedNavigation> for more information on these tools):
    ///
    /// ```swift
    /// @Reducer
    /// struct Feature {
    ///   @ObservableState
    ///   struct State {
    ///     @Presents var child: Child.State?
    ///     // ...
    ///   }
    ///   enum Action {
    ///     case child(PresentationActionOf<Child>)
    ///     // ...
    ///   }
    ///   // ...
    /// }
    /// ```
    ///
    /// Then you can derive a binding to the child domain that can be handed to the `sheet(item:)`
    /// view modifier:
    ///
    /// ```swift
    /// struct FeatureView: View {
    ///   @Bindable var store: StoreOf<Feature>
    ///
    ///   var body: some View {
    ///     // ...
    ///     .sheet(item: $store.scope(\.child, action: \.child)) { store in
    ///       ChildView(store: store)
    ///     }
    ///   }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - state: A key path to optional child state.
    ///   - action: A case key path to presentation child actions.
    ///   - fileID: The fileID.
    ///   - filePath: The filePath.
    ///   - line: The line.
    ///   - column: The column.
    /// - Returns: A binding of an optional child store.
    #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
      @available(*, deprecated, message: "Scope using a writable key path, instead")
    #elseif ComposableArchitecture2DeprecationOverloads
      @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> Binding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      self[
        id: wrappedValue.currentState[keyPath: state]._scopeID,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: _isInPerceptionTracking,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #endif
}

extension UIBindable {
  #if ComposableArchitecture2DeprecationOverloads
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      _ state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> UIBinding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      #if DEBUG && canImport(SwiftUI)
        let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
          wrappedValue.currentState[keyPath: state]._scopeID
        }
      #else
        let id = wrappedValue.currentState[keyPath: state]._scopeID
      #endif
      return self[
        id: id,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: true,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, ChildState, ChildAction>(
      state: WritableKeyPath<State, PresentationState<ChildState>>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> UIBinding<Store<ChildState, ChildAction>?>
    where Value == Store<State, Action> {
      #if DEBUG && canImport(SwiftUI)
        let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
          wrappedValue.currentState[keyPath: state]._scopeID
        }
      #else
        let id = wrappedValue.currentState[keyPath: state]._scopeID
      #endif
      return self[
        id: id,
        state: state.appending(path: \.wrappedValue),
        action: action,
        isInViewBody: true,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    @available(
      *,
      deprecated,
      message: """
        Use '$store.scope(\\.$destination, action: \\.destination)' (and optional trailing dot syntax '.sheet') instead. For alert or confirmation cases, additional work is needed. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/1.25.5/documentation/composablearchitecture/migratingto1.25#Enum-scopes
        """
    )
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> UIBinding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      #if DEBUG && canImport(SwiftUI)
        let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
          wrappedValue.currentState[keyPath: state]._scopeID
        }
      #else
        let id = wrappedValue.currentState[keyPath: state]._scopeID
      #endif
      return self[
        id: id,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: true,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #else
    #if ComposableArchitecture2DeprecationOverloads
      #if ReliableConcurrency && compiler(>=6.2)
        @MainActor
      #else
        @preconcurrency @MainActor
      #endif
      public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
        _ state: WritableKeyPath<State, Container>,
        action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
      ) -> UIBinding<Store<Container.Unwrapped, ChildAction>?>
      where Value == Store<State, Action> {
        #if DEBUG && canImport(SwiftUI)
          let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
            wrappedValue.currentState[keyPath: state]._scopeID
          }
        #else
          let id = wrappedValue.currentState[keyPath: state]._scopeID
        #endif
        return self[
          id: id,
          state: Container._scopeKeyPath(state),
          action: action,
          isInViewBody: true,
          fileID: _HashableStaticString(rawValue: fileID),
          filePath: _HashableStaticString(rawValue: filePath),
          line: line,
          column: column
        ]
      }
    #endif

    #if ComposableArchitecture2DeprecationOverloads && ComposableArchitecture2Deprecations
      @available(*, deprecated, message: "Scope using a writable key path, instead")
    #elseif ComposableArchitecture2DeprecationOverloads
      @available(iOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(macOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(tvOS, deprecated: 9999, message: "Scope using a writable key path, instead")
      @available(watchOS, deprecated: 9999, message: "Scope using a writable key path, instead")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      _ state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> UIBinding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      #if DEBUG && canImport(SwiftUI)
        let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
          wrappedValue.currentState[keyPath: state]._scopeID
        }
      #else
        let id = wrappedValue.currentState[keyPath: state]._scopeID
      #endif
      return self[
        id: id,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: true,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }

    #if ComposableArchitecture2Deprecations
      @available(*, deprecated, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #else
      @available(iOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(macOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(tvOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
      @available(watchOS, deprecated: 9999, renamed: "scope(_:action:fileID:filePath:line:column:)")
    #endif
    #if ReliableConcurrency && compiler(>=6.2)
      @MainActor
    #else
      @preconcurrency @MainActor
    #endif
    public func scope<State: ObservableState, Action, Container: _ScopableState, ChildAction>(
      state: KeyPath<State, Container>,
      action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
      fileID: StaticString = #fileID,
      filePath: StaticString = #filePath,
      line: UInt = #line,
      column: UInt = #column
    ) -> UIBinding<Store<Container.Unwrapped, ChildAction>?>
    where Value == Store<State, Action> {
      #if DEBUG && canImport(SwiftUI)
        let id = _PerceptionLocals.$skipPerceptionChecking.withValue(true) {
          wrappedValue.currentState[keyPath: state]._scopeID
        }
      #else
        let id = wrappedValue.currentState[keyPath: state]._scopeID
      #endif
      return self[
        id: id,
        state: Container._scopeKeyPath(state),
        action: action,
        isInViewBody: true,
        fileID: _HashableStaticString(rawValue: fileID),
        filePath: _HashableStaticString(rawValue: filePath),
        line: line,
        column: column
      ]
    }
  #endif
}

extension Store where State: ObservableState {
  @_spi(Internals)
  public subscript<ChildState, ChildAction>(
    id id: AnyHashable?,
    state state: KeyPath<State, ChildState?>,
    action action: CaseKeyPath<Action, PresentationAction<ChildAction>>,
    isInViewBody isInViewBody: Bool,
    fileID fileID: _HashableStaticString,
    filePath filePath: _HashableStaticString,
    line line: UInt,
    column column: UInt
  ) -> Store<ChildState, ChildAction>? {
    get {
      #if DEBUG && !os(visionOS)
        _PerceptionLocals.$isInPerceptionTracking.withValue(isInViewBody) {
          self.scope(
            state,
            action: action.appending(path: \.presented),
            fileID: fileID.rawValue,
            filePath: filePath.rawValue,
            line: line,
            column: column
          )
        }
      #else
        self.scope(
          state,
          action: action.appending(path: \.presented),
          fileID: fileID.rawValue,
          filePath: filePath.rawValue,
          line: line,
          column: column
        )
      #endif
    }
    set {
      if newValue == nil,
        let childState = self.state[keyPath: state],
        id == _identifiableID(childState),
        !self.core.isInvalid
      {
        self.send(action(.dismiss))
        if self.state[keyPath: state] != nil {
          reportIssue(
            """
            A binding at "\(fileID):\(line)" was set to "nil", but the store destination wasn't \
            nil'd out.

            This usually means an "ifLet" has not been integrated with the reducer powering the \
            store, and this reducer is responsible for handling presentation actions.

            To fix this, ensure that "ifLet" is invoked from the reducer's "body":

                Reduce { state, action in
                  // ...
                }
                .ifLet(\\.destination, action: \\.destination) {
                  Destination()
                }

            And ensure that every parent reducer is integrated into the root reducer that powers \
            the store.
            """,
            fileID: fileID.rawValue,
            filePath: filePath.rawValue,
            line: line,
            column: column
          )
          return
        }
      }
    }
  }
}

extension Binding where Value: _OptionalStoreWithCaseScope {
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public subscript<Case>(
    dynamicMember keyPath: KeyPath<
      Value._CaseScope.AllCasePaths, AnyCasePath<Value._CaseScope, Case>
    >
  ) -> Binding<Case?> {
    self[dynamicMember: \.[_caseScope: keyPath]]
  }
}

extension UIBinding where Value: _OptionalStoreWithCaseScope {
  #if ReliableConcurrency && compiler(>=6.2)
    @MainActor
  #else
    @preconcurrency @MainActor
  #endif
  public subscript<Case>(
    dynamicMember keyPath: KeyPath<
      Value._CaseScope.AllCasePaths, AnyCasePath<Value._CaseScope, Case>
    >
  ) -> UIBinding<Case?> {
    self[dynamicMember: \.[_caseScope: keyPath]]
  }
}

func uncachedStoreWarning<State, Action>(_ store: Store<State, Action>) -> String {
  """
  Scoping from uncached '\(store)' is not compatible with observation.

  This can happen for one of two reasons:

  1. A parent view scopes on a store using transform functions, which has been \
  deprecated, instead of with key paths and case paths. Read the migration guide for 1.5 \
  to update these scopes: \
  https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.5

  2. A parent feature is using deprecated navigation APIs, such as 'IfLetStore', \
  'SwitchStore', 'ForEachStore', or any navigation view modifiers taking stores instead of \
  bindings. Read the migration guide for 1.7 to update those APIs: \
  https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.7
  """
}

public protocol _ScopableState<Unwrapped> {
  associatedtype Unwrapped
  static func _scopeKeyPath<Root>(_ keyPath: KeyPath<Root, Self>) -> KeyPath<Root, Unwrapped?>
  var _scopeID: AnyHashable? { get }
}

extension Optional: _ScopableState {
  public static func _scopeKeyPath<Root>(_ keyPath: KeyPath<Root, Self>) -> KeyPath<Root, Wrapped?>
  {
    keyPath
  }
  public var _scopeID: AnyHashable? {
    flatMap(_identifiableID)
  }
}
