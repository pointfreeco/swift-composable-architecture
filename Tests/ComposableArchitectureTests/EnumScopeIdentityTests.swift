import ComposableArchitecture
import SwiftUI
import XCTest

@available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
final class EnumScopeIdentityTests: BaseTCATestCase {
  @MainActor
  func testAlertPresentsAnotherAlert() {
    @SwiftUI.Bindable var store = Store(
      initialState: Parent.State(destination: .alert(AlertState { TextState("1") }))
    ) {
      Parent()
    }

    let alert = $store.scope(\.$destination, action: \.destination).alert
    store.send(.destination(.presented(.alert(.anotherButtonTapped))))
    alert.wrappedValue = nil
    XCTAssertEqual(store.destination?.alert?.title, TextState("2"))

    $store.scope(\.$destination, action: \.destination).alert.wrappedValue = nil
    XCTAssertNil(store.destination)
  }
}

@Reducer private struct Parent {
  @Reducer enum Destination {
    case alert(AlertState<Alert>)
  }
  enum Alert {
    case anotherButtonTapped
  }
  @ObservableState struct State {
    @Presents var destination: Destination.State?
  }
  enum Action {
    case destination(PresentationAction<Destination.Action>)
  }
  var body: some ReducerOf<Self> {
    Reduce { state, action in
      switch action {
      case .destination(.presented(.alert(.anotherButtonTapped))):
        state.destination = .alert(AlertState { TextState("2") })
        return .none
      case .destination:
        return .none
      }
    }
    .ifLet(\.$destination, action: \.destination)
  }
}
