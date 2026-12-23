import ComposableArchitecture

@Reducer
public struct TestReducer_PublicExtensionAccess {
  public struct State: Equatable {}
  public enum Action {
    case child(Child.Action)
  }
}

public extension TestReducer_PublicExtensionAccess {
  @Reducer
  enum Child {
    case child1(TestReducer_PublicExtensionChild)
  }

  @Reducer
  struct EmptyChild {}
}

@Reducer
public struct TestReducer_PublicExtensionChild {}

@Reducer
package struct TestReducer_PackageExtensionAccess {
  package struct State: Equatable {}
  package enum Action {
    case child(Child.Action)
  }
}

package extension TestReducer_PackageExtensionAccess {
  @Reducer
  enum Child {
    case child1(TestReducer_PackageExtensionChild)
  }

  @Reducer
  struct EmptyChild {}
}

@Reducer
package struct TestReducer_PackageExtensionChild {}

public extension TestReducer_PublicExtensionAccess {
  @Reducer
  internal enum InternalChild {
    case child1(TestReducer_PublicExtensionChild)
  }

  enum Namespace {
    @Reducer
    enum NestedChild {
      case child1(TestReducer_PublicExtensionChild)
    }
  }
}
