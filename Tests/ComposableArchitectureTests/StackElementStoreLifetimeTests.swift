@_spi(Internals) import ComposableArchitecture
import XCTest

final class StackElementStoreLifetimeTests: BaseTCATestCase {
  // SwiftUI keeps the view of a popped element, and the store that view holds, until the pop
  // animation ends, and renders it again if anything it depends on changes in the meantime (the
  // colour scheme, say). Each render asks `scope(component:)` for the element's store with the
  // `Component` SwiftUI stored when it last read the path, whose copy of the element can be older
  // than the element's last state.
  @MainActor
  func testPoppedElementStore_StillHeldByView_IsVendedAgainAfterRemovalDelay() async throws {
    let store = Store(initialState: Parent.State()) {
      Parent()
    }
    let pathStore = store.scope(\.path, action: \.path)
    store.send(.push)
    let id = try XCTUnwrap(store.withState(\.path.ids.first))
    var component = StackState<Child.State>.Component(
      id: id, element: try XCTUnwrap(store.withState { $0.path[id: id] })
    )
    // `navigationDestination(for:)` scopes from one call site; the scope ID includes it.
    func render() -> Store<Child.State, Child.Action> {
      pathStore.scope(component: component)
    }
    // The store the pushed element's view holds.
    let pushed = render()

    store.send(.path(.element(id: id, action: .presentSheet)))
    // SwiftUI's copy of the element, taken while the sheet was up and not refreshed afterwards.
    component.element = try XCTUnwrap(store.withState { $0.path[id: id] })
    store.send(.path(.element(id: id, action: .dismissSheet)))
    XCTAssertNil(pushed.withState(\.sheet))

    store.send(.pop)
    try await Task.sleep(for: .milliseconds(500))

    // The outgoing view renders again and asks for its store with the component it has.
    let rendered = render()
    XCTAssertTrue(
      rendered === pushed,
      "A new store would be built from the component's copy, and `sheet(item:)` would present the sheet again from a view that is leaving."
    )
    XCTAssertNil(rendered.withState(\.sheet))
  }

  // The eviction still frees a popped element's store once no view holds it.
  @MainActor
  func testPoppedElementStore_NotHeld_IsReleased() async throws {
    let store = Store(initialState: Parent.State()) {
      Parent()
    }
    let pathStore = store.scope(\.path, action: \.path)
    store.send(.push)
    let id = try XCTUnwrap(store.withState(\.path.ids.first))
    let component = StackState<Child.State>.Component(
      id: id, element: try XCTUnwrap(store.withState { $0.path[id: id] })
    )
    weak var pushed: Store<Child.State, Child.Action>?
    do {
      let held = pathStore.scope(component: component)
      pushed = held
      store.send(.pop)
      try await Task.sleep(for: .milliseconds(500))
      XCTAssertNotNil(pushed)
      _ = held
    }
    XCTAssertNil(pushed)
  }

  // A store that is still held when its state comes back is not vended again: its observation
  // ended with the state (#3717), so the parent builds a fresh one, as it does today.
  @MainActor
  func testHeldStoreWhoseStateComesBack_IsReplaced() async throws {
    let store = Store(initialState: Child.State(sheet: Sheet.State())) {
      Child()
    }
    let presented = try XCTUnwrap(store.scope(state: \.sheet, action: \.sheet.presented))
    store.send(.dismissSheet)
    try await Task.sleep(for: .milliseconds(500))
    store.send(.presentSheet)
    let presentedAgain = try XCTUnwrap(store.scope(state: \.sheet, action: \.sheet.presented))
    XCTAssertFalse(presentedAgain === presented)
    store.send(.dismissSheet)
  }
}

@Reducer
private struct Parent {
  @ObservableState
  struct State: Equatable {
    var path = StackState<Child.State>()
  }
  enum Action {
    case path(StackActionOf<Child>)
    case pop
    case push
  }
  var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .path:
        return .none
      case .pop:
        _ = state.path.popLast()
        return .none
      case .push:
        state.path.append(Child.State())
        return .none
      }
    }
    .forEach(\.path, action: \.path) {
      Child()
    }
  }
}

@Reducer
private struct Child {
  @ObservableState
  struct State: Equatable {
    @Presents var sheet: Sheet.State?
  }
  enum Action {
    case dismissSheet
    case presentSheet
    case sheet(PresentationAction<Sheet.Action>)
  }
  var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .dismissSheet:
        state.sheet = nil
        return .none
      case .presentSheet:
        state.sheet = Sheet.State()
        return .none
      case .sheet:
        return .none
      }
    }
    .ifLet(\.$sheet, action: \.sheet) {
      Sheet()
    }
  }
}

@Reducer
private struct Sheet {
  @ObservableState
  struct State: Equatable {}
  enum Action {
    case tap
  }
  var body: some ReducerOf<Self> {
    EmptyReducer()
  }
}
