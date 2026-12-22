import ComposableArchitecture
import SwiftUI
import XCTest

@available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
final class EnumScopeBindingTests: BaseTCATestCase {
  @MainActor
  func testDismissActiveCase() {
    @SwiftUI.Bindable var store = Store(
      initialState: Parent.State(destination: .sheet(Child.State()))
    ) {
      Parent()
    }

    $store.scope(\.$destination, action: \.destination).sheet.wrappedValue = nil
    XCTAssertNil(store.destination)
  }

  @MainActor
  func testDismissInactiveCase() {
    @SwiftUI.Bindable var store = Store(
      initialState: Parent.State(destination: .push(Child.State()))
    ) {
      Parent()
    }

    $store.scope(\.$destination, action: \.destination).sheet.wrappedValue = nil
    XCTAssertNotNil(store.destination?.push)
  }
}

@Reducer private struct Child {}

@Reducer private struct Parent {
  @Reducer enum Destination {
    case push(Child)
    case sheet(Child)
  }
  @ObservableState struct State {
    @Presents var destination: Destination.State?
  }
  enum Action {
    case destination(PresentationAction<Destination.Action>)
  }
  var body: some ReducerOf<Self> {
    EmptyReducer()
      .ifLet(\.$destination, action: \.destination)
  }
}
