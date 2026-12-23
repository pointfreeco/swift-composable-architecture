#if canImport(ComposableArchitectureMacros)
  import ComposableArchitectureMacros
  import MacroTesting
  import XCTest

  final class ReducerMacroTests: XCTestCase {
    override func invokeTest() {
      withMacroTesting(
        //         record: .failed,
        macros: [ReducerMacro.self]
      ) {
        super.invokeTest()
      }
    }

    func testBasics() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          struct State {
          }
          enum Action {
          }
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }
        """
      } expansion: {
        """
        struct Feature {
          struct State {
          }
          @CasePathable
          enum Action {
          }
          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testEnumState() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          enum State {
          }
          enum Action {
          }
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }
        """
      } expansion: {
        """
        struct Feature {
          @CasePathable @dynamicMemberLookup
          enum State {
          }
          @CasePathable
          enum Action {
          }
          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testAlreadyApplied() {
      assertMacro {
        """
        @Reducer
        struct Feature: Reducer, Sendable {
          @CasePathable
          @dynamicMemberLookup
          enum State {
          }
          @CasePathable
          enum Action {
          }
          @ReducerBuilder<State, Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }
        """
      } expansion: {
        """
        struct Feature: Reducer, Sendable {
          @CasePathable
          @dynamicMemberLookup
          enum State {
          }
          @CasePathable
          enum Action {
          }
          @ReducerBuilder<State, Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }
        """
      }
    }

    func testExistingCasePathableConformance() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          enum State: CasePathable {
            struct AllCasePaths {}
            static var allCasePaths: AllCasePaths { AllCasePaths() }
          }
          enum Action: CasePathable {
            struct AllCasePaths {}
            static var allCasePaths: AllCasePaths { AllCasePaths() }
          }
          @ReducerBuilder<State, Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }
        """
      } expansion: {
        """
        struct Feature {
          @dynamicMemberLookup
          enum State: CasePathable {
            struct AllCasePaths {}
            static var allCasePaths: AllCasePaths { AllCasePaths() }
          }
          enum Action: CasePathable {
            struct AllCasePaths {}
            static var allCasePaths: AllCasePaths { AllCasePaths() }
          }
          @ReducerBuilder<State, Action>
          var body: some ReducerOf<Self> {
            EmptyReducer()
          }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testReduceMethodDiagnostic() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          struct State {
          }
          enum Action {
          }
          func reduce(into state: inout State, action: Action) -> EffectOf<Self> {
            .none
          }
        }
        """
      } diagnostics: {
        """
        @Reducer
        struct Feature {
          struct State {
          }
          enum Action {
          }
          func reduce(into state: inout State, action: Action) -> EffectOf<Self> {
               ┬─────
               ╰─ ⚠️ 'reduce(into:action:)' is deprecated: Reducers should be defined using the 'body' property and a 'Reduce'.
                  ✏️ Use 'body' instead
            .none
          }
        }
        """
      } fixes: {
        """
        @Reducer
        struct Feature {
          struct State {
          }
          enum Action {
          }
          var body: some Reducer<State, Action> {
        Reduce { state, action in
        .none
        }
        }
        }
        """
      } expansion: {
        """
        struct Feature {
          struct State {
          }
          @CasePathable
          enum Action {
          }
          @ComposableArchitecture.ReducerBuilder<State, Action>
          var body: some Reducer<State, Action> {
        Reduce { state, action in
        .none
        }
        }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testEmptyEnum() {
      assertMacro {
        """
        @Reducer
        enum Destination {}
        """
      } expansion: {
        #"""
        enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState
            enum State: ComposableArchitecture.CaseReducerState {
                typealias StateReducer = Destination

            }

            @CasePathable
            enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
            static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup
            enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {

                struct AllCasePaths {

                }
                static var allCasePaths: AllCasePaths {
                    AllCasePaths()
                }
                var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                    return \.never
                }
                static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                    []
                }
            }

            @preconcurrency @MainActor
            static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
                switch store.state {

                }
            }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case activity(Activity)
          case timeline(Timeline)
          case tweet(Tweet)
          case alert(AlertState<Alert>)

          enum Alert {
            case ok
          }
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case activity(Activity)
          case timeline(Timeline)
          case tweet(Tweet)
          @ReducerCaseEphemeral
          case alert(AlertState<Alert>)

          enum Alert {
            case ok
          }

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case activity(Activity.State)
            case timeline(Timeline.State)
            case tweet(Tweet.State)
            case alert(AlertState<Alert>)
          }

          @CasePathable
          enum Action {
            case activity(Activity.Action)
            case timeline(Timeline.Action)
            case tweet(Tweet.Action)
            case alert(Alert)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.activity, action: \Self.Action.Cases.activity) {
                Activity()
              }
              .ifCaseLet(\Self.State.Cases.timeline, action: \Self.Action.Cases.timeline) {
                Timeline()
              }
              .ifCaseLet(\Self.State.Cases.tweet, action: \Self.Action.Cases.tweet) {
                Tweet()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case activity(ComposableArchitecture.StoreOf<Activity>)
            case timeline(ComposableArchitecture.StoreOf<Timeline>)
            case tweet(ComposableArchitecture.StoreOf<Tweet>)
            case alert(AlertState<Alert>)
            struct AllCasePaths {
              var activity: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Activity>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.activity,
                  extract: {
                    guard case let .activity(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var timeline: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Timeline>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.timeline,
                  extract: {
                    guard case let .timeline(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var tweet: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Tweet>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.tweet,
                  extract: {
                    guard case let .tweet(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var alert: CasePaths.AnyCasePath<CaseScope, AlertState<Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .activity = self {
                return \.activity
              }
              if case .timeline = self {
                return \.timeline
              }
              if case .tweet = self {
                return \.tweet
              }
              if case .alert = self {
                return \.alert
              }
              return \.never
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.activity)
              allCaseKeyPaths.append(\.timeline)
              allCaseKeyPaths.append(\.tweet)
              allCaseKeyPaths.append(\.alert)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .activity:
              return .activity(store._scope(\.activity, action: \.activity)!)
            case .timeline:
              return .timeline(store._scope(\.timeline, action: \.timeline)!)
            case .tweet:
              return .tweet(store._scope(\.tweet, action: \.tweet)!)
            case let .alert(v0):
              return .alert(v0)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_DefaultInitializer() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case timeline(Timeline)
          case meeting(Meeting = Meeting(context: .sheet))
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case timeline(Timeline)
          case meeting(Meeting = Meeting(context: .sheet))

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case timeline(Timeline.State)
            case meeting(Meeting.State)
          }

          @CasePathable
          enum Action {
            case timeline(Timeline.Action)
            case meeting(Meeting.Action)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.timeline, action: \Self.Action.Cases.timeline) {
                Timeline()
              }
              .ifCaseLet(\Self.State.Cases.meeting, action: \Self.Action.Cases.meeting) {
                Meeting(context: .sheet)
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case timeline(ComposableArchitecture.StoreOf<Timeline>)
            case meeting(ComposableArchitecture.StoreOf<Meeting>)
            struct AllCasePaths {
              var timeline: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Timeline>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.timeline,
                  extract: {
                    guard case let .timeline(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var meeting: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Meeting>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.meeting,
                  extract: {
                    guard case let .meeting(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .timeline = self {
                return \.timeline
              }
              if case .meeting = self {
                return \.meeting
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.timeline)
              allCaseKeyPaths.append(\.meeting)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .timeline:
              return .timeline(store._scope(\.timeline, action: \.timeline)!)
            case .meeting:
              return .meeting(store._scope(\.meeting, action: \.meeting)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Empty() {
      assertMacro {
        """
        @Reducer
        enum Destination {
        }
        """
      } expansion: {
        #"""
        enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState
            enum State: ComposableArchitecture.CaseReducerState {
                typealias StateReducer = Destination

            }

            @CasePathable
            enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
            static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup
            enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {

                struct AllCasePaths {

                }
                static var allCasePaths: AllCasePaths {
                    AllCasePaths()
                }
                var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                    return \.never
                }
                static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                    []
                }
            }

            @preconcurrency @MainActor
            static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
                switch store.state {

                }
            }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Empty_AccessControl_Package() {
      assertMacro {
        """
        @Reducer
        package enum Destination {
        }
        """
      } expansion: {
        #"""
        package enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState

            package enum State: ComposableArchitecture.CaseReducerState {

                package typealias StateReducer = Destination

            }

            @CasePathable

            package enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>

            package static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup

            package enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {


                package struct AllCasePaths {

                }

                package static var allCasePaths: AllCasePaths {
                    AllCasePaths()
                }

                package var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                    return \.never
                }

                package static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                    []
                }
            }

            @preconcurrency @MainActor

            package static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
                switch store.state {

                }
            }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Empty_AccessControl_Public() {
      assertMacro {
        """
        @Reducer
        public enum Destination {
        }
        """
      } expansion: {
        #"""
        public enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState

            public enum State: ComposableArchitecture.CaseReducerState {

                public typealias StateReducer = Destination

            }

            @CasePathable

            public enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>

            public static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup

            public enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {


                public struct AllCasePaths {

                }

                public static var allCasePaths: AllCasePaths {
                    AllCasePaths()
                }

                public var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                    return \.never
                }

                public static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                    []
                }
            }

            @preconcurrency @MainActor

            public static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
                switch store.state {

                }
            }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_OneAlertCase() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case alert(AlertState<Never>)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          @ReducerCaseEphemeral
          case alert(AlertState<Never>)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case alert(AlertState<Never>)
          }

          @CasePathable
          enum Action {
            case alert(Never)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case alert(AlertState<Never>)
            struct AllCasePaths {
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var alert: CasePaths.AnyCasePath<CaseScope, AlertState<Never>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .alert = self {
                return \.alert
              }
              return \.never
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.alert)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case let .alert(v0):
              return .alert(v0)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    #if ComposableArchitecture2Deprecations
      func testEnum_EphemeralCase_Deprecations() {
        assertMacro {
          """
          @Reducer
          public enum Destination {
            #if DEBUG
              case alert(AlertState<Never>)
            #endif
          }
          """
        } expansion: {
          #"""
          public enum Destination {
            #if DEBUG
              case alert(AlertState<Never>)
            #endif

            @CasePathable
            @dynamicMemberLookup
            @ObservableState

            public enum State: ComposableArchitecture.CaseReducerState {

              public typealias StateReducer = Destination
              #if DEBUG
              case alert(AlertState<Never>)
              #endif

            }

            @CasePathable

            public enum Action {
              #if DEBUG
              case alert(Never)
              #endif

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>

            public static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup

            public enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
              #if DEBUG
              case alert(AlertState<Never>)
              #endif


              public struct AllCasePaths {
                #if DEBUG
                @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
                public var alert: CasePaths.AnyCasePath<CaseScope, AlertState<Never>> {
                  CasePaths.AnyCasePath(
                    embed: CaseScope.alert,
                    extract: {
                      guard case let .alert(v0) = $0 else {
                        return nil
                      };
                      return v0
                    }
                  )
                }
                #endif

              }

              public static var allCasePaths: AllCasePaths {
                AllCasePaths()
              }
              @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")

              public var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                #if DEBUG
                if case .alert = self {
                  return \.alert
                }
                #endif

                return \.never
              }
              @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")

              public static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
                #if DEBUG
                allCaseKeyPaths.append(\.alert)
                #endif

                return allCaseKeyPaths
              }
            }

            @preconcurrency @MainActor

            public static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
              switch store.state {
              #if DEBUG
              case let .alert(v0):
                return .alert(v0)
              #endif

              }
            }
          }

          extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
          }
          """#
        }
      }
    #endif

    func testEnum_TwoCases() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case activity(Activity)
          case timeline(Timeline)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case activity(Activity)
          case timeline(Timeline)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case activity(Activity.State)
            case timeline(Timeline.State)
          }

          @CasePathable
          enum Action {
            case activity(Activity.Action)
            case timeline(Timeline.Action)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.activity, action: \Self.Action.Cases.activity) {
                Activity()
              }
              .ifCaseLet(\Self.State.Cases.timeline, action: \Self.Action.Cases.timeline) {
                Timeline()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case activity(ComposableArchitecture.StoreOf<Activity>)
            case timeline(ComposableArchitecture.StoreOf<Timeline>)
            struct AllCasePaths {
              var activity: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Activity>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.activity,
                  extract: {
                    guard case let .activity(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var timeline: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Timeline>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.timeline,
                  extract: {
                    guard case let .timeline(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .activity = self {
                return \.activity
              }
              if case .timeline = self {
                return \.timeline
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.activity)
              allCaseKeyPaths.append(\.timeline)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .activity:
              return .activity(store._scope(\.activity, action: \.activity)!)
            case .timeline:
              return .timeline(store._scope(\.timeline, action: \.timeline)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_TwoCases_AccessControl_Public() {
      assertMacro {
        """
        @Reducer
        public enum Destination {
          case activity(Activity)
          case timeline(Timeline)
        }
        """
      } expansion: {
        #"""
        public enum Destination {
          case activity(Activity)
          case timeline(Timeline)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState

          public enum State: ComposableArchitecture.CaseReducerState {

            public typealias StateReducer = Destination
            case activity(Activity.State)
            case timeline(Timeline.State)
          }

          @CasePathable

          public enum Action {
            case activity(Activity.Action)
            case timeline(Timeline.Action)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>

          public static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.activity, action: \Self.Action.Cases.activity) {
                Activity()
              }
              .ifCaseLet(\Self.State.Cases.timeline, action: \Self.Action.Cases.timeline) {
                Timeline()
              }
            )
          }

          @dynamicMemberLookup

          public enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case activity(ComposableArchitecture.StoreOf<Activity>)
            case timeline(ComposableArchitecture.StoreOf<Timeline>)

            public struct AllCasePaths {
              public var activity: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Activity>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.activity,
                  extract: {
                    guard case let .activity(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              public var timeline: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Timeline>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.timeline,
                  extract: {
                    guard case let .timeline(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }

            public static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }

            public var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .activity = self {
                return \.activity
              }
              if case .timeline = self {
                return \.timeline
              }
              return \.never
            }

            public static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.activity)
              allCaseKeyPaths.append(\.timeline)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor

          public static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .activity:
              return .activity(store._scope(\.activity, action: \.activity)!)
            case .timeline:
              return .timeline(store._scope(\.timeline, action: \.timeline)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_CaseIgnored() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case timeline(Timeline)
          @ReducerCaseIgnored
          case meeting(Meeting)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case timeline(Timeline)
          @ReducerCaseIgnored
          case meeting(Meeting)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case timeline(Timeline.State)
            case meeting(Meeting)
          }

          @CasePathable
          enum Action {
            case timeline(Timeline.Action)
            case meeting(Swift.Never)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.timeline, action: \Self.Action.Cases.timeline) {
                Timeline()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case timeline(ComposableArchitecture.StoreOf<Timeline>)
            case meeting(Meeting)
            struct AllCasePaths {
              var timeline: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Timeline>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.timeline,
                  extract: {
                    guard case let .timeline(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var meeting: CasePaths.AnyCasePath<CaseScope, Meeting> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.meeting,
                  extract: {
                    guard case let .meeting(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .timeline = self {
                return \.timeline
              }
              if case .meeting = self {
                return \.meeting
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.timeline)
              allCaseKeyPaths.append(\.meeting)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .timeline:
              return .timeline(store._scope(\.timeline, action: \.timeline)!)
            case let .meeting(v0):
              return .meeting(v0)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_CaseIgnoredExplicitActions() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          @ReducerCaseIgnored case alert(AlertState<Alert>)
          case settings(Settings)

          enum Action {
            case alert(Alert)
            case settings(Settings.Action)
          }
        }
        """
      } expansion: {
        #"""
        enum Destination {
          @ReducerCaseIgnored
          @ReducerCaseEphemeral case alert(AlertState<Alert>)
          case settings(Settings)
          @CasePathable

          enum Action {
            case alert(Alert)
            case settings(Settings.Action)
          }

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case alert(AlertState<Alert>)
            case settings(Settings.State)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.settings, action: \Self.Action.Cases.settings) {
                Settings()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case alert(ComposableArchitecture.Store<AlertState<Alert>, Alert>)
            case settings(ComposableArchitecture.StoreOf<Settings>)
            struct AllCasePaths {
              var alert: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.Store<AlertState<Alert>, Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var settings: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Settings>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.settings,
                  extract: {
                    guard case let .settings(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .alert = self {
                return \.alert
              }
              if case .settings = self {
                return \.settings
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.alert)
              allCaseKeyPaths.append(\.settings)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .alert:
              return .alert(store._scope(\.alert, action: \.alert)!)
            case .settings:
              return .settings(store._scope(\.settings, action: \.settings)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_CaseIgnoredExplicitActions_AccessControl_Public() {
      assertMacro {
        """
        @Reducer
        public enum Destination {
          @ReducerCaseIgnored case alert(AlertState<Alert>)
          case settings(Settings)

          public enum Action {
            case alert(Alert)
            case settings(Settings.Action)
          }
        }
        """
      } expansion: {
        #"""
        public enum Destination {
          @ReducerCaseIgnored
          @ReducerCaseEphemeral case alert(AlertState<Alert>)
          case settings(Settings)
          @CasePathable

          public enum Action {
            case alert(Alert)
            case settings(Settings.Action)
          }

          @CasePathable
          @dynamicMemberLookup
          @ObservableState

          public enum State: ComposableArchitecture.CaseReducerState {

            public typealias StateReducer = Destination
            case alert(AlertState<Alert>)
            case settings(Settings.State)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>

          public static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.settings, action: \Self.Action.Cases.settings) {
                Settings()
              }
            )
          }

          @dynamicMemberLookup

          public enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case alert(ComposableArchitecture.Store<AlertState<Alert>, Alert>)
            case settings(ComposableArchitecture.StoreOf<Settings>)

            public struct AllCasePaths {
              public var alert: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.Store<AlertState<Alert>, Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              public var settings: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Settings>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.settings,
                  extract: {
                    guard case let .settings(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }

            public static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }

            public var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .alert = self {
                return \.alert
              }
              if case .settings = self {
                return \.settings
              }
              return \.never
            }

            public static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.alert)
              allCaseKeyPaths.append(\.settings)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor

          public static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .alert:
              return .alert(store._scope(\.alert, action: \.alert)!)
            case .settings:
              return .settings(store._scope(\.settings, action: \.settings)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_CaseIgnoredExplicitActions_IfConfig() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          #if DEBUG
            @ReducerCaseIgnored case alert(AlertState<DebugAlert>)
          #else
            @ReducerCaseIgnored case alert(AlertState<Alert>)
          #endif

          enum Action {
            #if DEBUG
              case alert(DebugAlert)
            #else
              case alert(Alert)
            #endif
          }
        }
        """
      } expansion: {
        #"""
        enum Destination {
          #if DEBUG
            @ReducerCaseIgnored case alert(AlertState<DebugAlert>)
          #else
            @ReducerCaseIgnored case alert(AlertState<Alert>)
          #endif
          @CasePathable

          enum Action {
            #if DEBUG
              case alert(DebugAlert)
            #else
              case alert(Alert)
            #endif
          }

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            #if DEBUG
            case alert(AlertState<DebugAlert>)
            #else
            case alert(AlertState<Alert>)
            #endif

          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            #if DEBUG
            case alert(ComposableArchitecture.Store<AlertState<DebugAlert>, DebugAlert>)
            #else
            case alert(ComposableArchitecture.Store<AlertState<Alert>, Alert>)
            #endif

            struct AllCasePaths {
              #if DEBUG
              var alert: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.Store<AlertState<DebugAlert>, DebugAlert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #else
              var alert: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.Store<AlertState<Alert>, Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #endif

            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              #if DEBUG
              if case .alert = self {
                return \.alert
              }
              #else
              if case .alert = self {
                return \.alert
              }
              #endif

              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              #if DEBUG
              allCaseKeyPaths.append(\.alert)
              #else
              allCaseKeyPaths.append(\.alert)
              #endif

              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            #if DEBUG
            case .alert:
              return .alert(store._scope(\.alert, action: \.alert)!)
            #else
            case .alert:
              return .alert(store._scope(\.alert, action: \.alert)!)
            #endif

            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_CaseIgnoredExplicitActions_IfConfig_ActionOnly() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          @ReducerCaseIgnored case alert(AlertState<Alert>)

          enum Action {
            #if DEBUG
              case alert(Alert)
            #endif
          }
        }
        """
      } expansion: {
        #"""
        enum Destination {
          @ReducerCaseIgnored
          @ReducerCaseEphemeral case alert(AlertState<Alert>)
          @CasePathable

          enum Action {
            #if DEBUG
              case alert(Alert)
            #endif
          }

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case alert(AlertState<Alert>)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case alert(AlertState<Alert>)
            struct AllCasePaths {
              var alert: CasePaths.AnyCasePath<CaseScope, AlertState<Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .alert = self {
                return \.alert
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.alert)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case let .alert(v0):
              return .alert(v0)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Attributes() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case alert(AlertState<Alert>)
          case dialog(ConfirmationDialogState<Dialog>)
          case meeting(Meeting, syncUp: SyncUp)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          @ReducerCaseEphemeral
          case alert(AlertState<Alert>)
          @ReducerCaseEphemeral
          case dialog(ConfirmationDialogState<Dialog>)
          @ReducerCaseIgnored
          case meeting(Meeting, syncUp: SyncUp)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case alert(AlertState<Alert>)
            case dialog(ConfirmationDialogState<Dialog>)
            case meeting(Meeting, syncUp: SyncUp)
          }

          @CasePathable
          enum Action {
            case alert(Alert)
            case dialog(Dialog)
            case meeting(Swift.Never)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
            ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case alert(AlertState<Alert>)
            case dialog(ConfirmationDialogState<Dialog>)
            case meeting(Meeting, syncUp: SyncUp)
            struct AllCasePaths {
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var alert: CasePaths.AnyCasePath<CaseScope, AlertState<Alert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.alert,
                  extract: {
                    guard case let .alert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var dialog: CasePaths.AnyCasePath<CaseScope, ConfirmationDialogState<Dialog>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.dialog,
                  extract: {
                    guard case let .dialog(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }

            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .alert = self {
                return \.alert
              }
              if case .dialog = self {
                return \.dialog
              }
              return \.never
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.alert)
              allCaseKeyPaths.append(\.dialog)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case let .alert(v0):
              return .alert(v0)
            case let .dialog(v0):
              return .dialog(v0)
            case let .meeting(v0, v1):
              return .meeting(v0, syncUp: v1)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Conformances() {
      assertMacro {
        """
        @Reducer(state: .equatable)
        enum Destination {
          case drillDown(Counter)
          case popover(Counter)
          case sheet(Counter)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case drillDown(Counter)
          case popover(Counter)
          case sheet(Counter)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState, Equatable {
            typealias StateReducer = Destination
            case drillDown(Counter.State)
            case popover(Counter.State)
            case sheet(Counter.State)
          }

          @CasePathable
          enum Action {
            case drillDown(Counter.Action)
            case popover(Counter.Action)
            case sheet(Counter.Action)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.drillDown, action: \Self.Action.Cases.drillDown) {
                Counter()
              }
              .ifCaseLet(\Self.State.Cases.popover, action: \Self.Action.Cases.popover) {
                Counter()
              }
              .ifCaseLet(\Self.State.Cases.sheet, action: \Self.Action.Cases.sheet) {
                Counter()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case drillDown(ComposableArchitecture.StoreOf<Counter>)
            case popover(ComposableArchitecture.StoreOf<Counter>)
            case sheet(ComposableArchitecture.StoreOf<Counter>)
            struct AllCasePaths {
              var drillDown: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Counter>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.drillDown,
                  extract: {
                    guard case let .drillDown(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var popover: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Counter>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.popover,
                  extract: {
                    guard case let .popover(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var sheet: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Counter>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.sheet,
                  extract: {
                    guard case let .sheet(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .drillDown = self {
                return \.drillDown
              }
              if case .popover = self {
                return \.popover
              }
              if case .sheet = self {
                return \.sheet
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.drillDown)
              allCaseKeyPaths.append(\.popover)
              allCaseKeyPaths.append(\.sheet)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .drillDown:
              return .drillDown(store._scope(\.drillDown, action: \.drillDown)!)
            case .popover:
              return .popover(store._scope(\.popover, action: \.popover)!)
            case .sheet:
              return .sheet(store._scope(\.sheet, action: \.sheet)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_Nested() {
      assertMacro {
        """
        @Reducer
        enum Destination {
          case feature(Nested.Feature)
        }
        """
      } expansion: {
        #"""
        enum Destination {
          case feature(Nested.Feature)

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Destination
            case feature(Nested.Feature.State)
          }

          @CasePathable
          enum Action {
            case feature(Nested.Feature.Action)
          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.feature, action: \Self.Action.Cases.feature) {
                Nested.Feature()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case feature(ComposableArchitecture.StoreOf<Nested.Feature>)
            struct AllCasePaths {
              var feature: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Nested.Feature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.feature,
                  extract: {
                    guard case let .feature(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .feature = self {
                return \.feature
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.feature)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .feature:
              return .feature(store._scope(\.feature, action: \.feature)!)
            }
          }
        }

        extension Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testStructWithNoRequirements() {
      assertMacro {
        """
        @Reducer
        struct Feature {
        }
        """
      } expansion: {
        """
        struct Feature {

            @ObservableState
            struct State: Codable, Equatable, Hashable, Sendable {
                init() {
                }
            }

            enum Action: Equatable, Hashable, Sendable {
            }

            let body = ComposableArchitecture.EmptyReducer<State, Action>()
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testStructWithNoRequirements_AccessControl() {
      assertMacro {
        """
        @Reducer
        public struct Feature {
        }
        """
      } expansion: {
        """
        public struct Feature {

            @ObservableState

            public struct State: Codable, Equatable, Hashable, Sendable {

                public init() {
                }
            }

            public enum Action: Equatable, Hashable, Sendable {
            }

            public let body = ComposableArchitecture.EmptyReducer<State, Action>()
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testFilledRequirements_Typealias() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          typealias State = Int
          typealias Action = Bool
        }
        """
      } expansion: {
        """
        struct Feature {
          typealias State = Int
          typealias Action = Bool

          let body = ComposableArchitecture.EmptyReducer<State, Action>()
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testFilledRequirements_BodyWithTypes() {
      assertMacro {
        """
        @Reducer
        struct Feature {
          var body: some Reducer<Int, Bool> { EmptyReducer() }
        }
        """
      } expansion: {
        """
        struct Feature {
          @ComposableArchitecture.ReducerBuilder<Int, Bool>
          var body: some Reducer<Int, Bool> { EmptyReducer() }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testFilledRequirements_ReducerOf() {
      assertMacro {
        #"""
        @Reducer
        struct Feature {
          var body: some ReducerOf<Base> { EmptyReducer() }
        }
        """#
      } expansion: {
        """
        struct Feature {
          @ComposableArchitecture.ReducerBuilder<Base.State, Base.Action>
          var body: some ReducerOf<Base> { EmptyReducer() }
        }

        extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testFilledRequirements_LetBody() {
      assertMacro {
        """
        @Reducer
        struct Empty {
          let body = EmptyReducer<State, Action>()
        }
        """
      } expansion: {
        """
        struct Empty {
          let body = EmptyReducer<State, Action>()
        }

        extension Empty: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testAvailability() {
      assertMacro {
        """
        @available(iOS, unavailable)
        @Reducer
        struct Feature {}
        """
      } expansion: {
        """
        @available(iOS, unavailable)
        struct Feature {

            @ObservableState
            struct State: Codable, Equatable, Hashable, Sendable {
                init() {
                }
            }

            enum Action: Equatable, Hashable, Sendable {
            }

            let body = ComposableArchitecture.EmptyReducer<State, Action>()
        }

        @available(iOS, unavailable) extension Feature: ComposableArchitecture.Reducer {
        }
        """
      }
    }

    func testEnum_IfConfig() {
      assertMacro {
        """
        @Reducer
        enum Feature {
          case child(ChildFeature)

          #if os(macOS)
            case mac(MacFeature)
            case macAlert(AlertState<MacAlert>)
          #elseif os(iOS)
            case phone(PhoneFeature)
          #else
            case other(OtherFeature)
            case another
          #endif

          #if DEBUG
            #if INNER
              case inner(InnerFeature)
              case innerDialog(ConfirmationDialogState<InnerDialog>)
            #endif
          #endif
        }
        """
      } expansion: {
        #"""
        enum Feature {
          case child(ChildFeature)

          #if os(macOS)
            case mac(MacFeature)
            case macAlert(AlertState<MacAlert>)
          #elseif os(iOS)
            case phone(PhoneFeature)
          #else
            case other(OtherFeature)
            case another
          #endif

          #if DEBUG
            #if INNER
              case inner(InnerFeature)
              case innerDialog(ConfirmationDialogState<InnerDialog>)
            #endif
          #endif

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Feature
            case child(ChildFeature.State)
            #if os(macOS)
            case mac(MacFeature.State)
            case macAlert(AlertState<MacAlert>)
            #elseif os(iOS)
            case phone(PhoneFeature.State)
            #else
            case other(OtherFeature.State)
            case another
            #endif

            #if DEBUG
            #if INNER
            case inner(InnerFeature.State)
            case innerDialog(ConfirmationDialogState<InnerDialog>)
            #endif
            #endif

          }

          @CasePathable
          enum Action {
            case child(ChildFeature.Action)
            #if os(macOS)
            case mac(MacFeature.Action)
            case macAlert(MacAlert)
            #elseif os(iOS)
            case phone(PhoneFeature.Action)
            #else
            case other(OtherFeature.Action)
            case another(Swift.Never)
            #endif

            #if DEBUG
            #if INNER
            case inner(InnerFeature.Action)
            case innerDialog(InnerDialog)
            #endif
            #endif

          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.child, action: \Self.Action.Cases.child) {
                ChildFeature()
              }
              #if os(macOS)
              .ifCaseLet(\Self.State.Cases.mac, action: \Self.Action.Cases.mac) {
                MacFeature()
              }
              #elseif os(iOS)
              .ifCaseLet(\Self.State.Cases.phone, action: \Self.Action.Cases.phone) {
                PhoneFeature()
              }
              #else
              .ifCaseLet(\Self.State.Cases.other, action: \Self.Action.Cases.other) {
                OtherFeature()
              }
              #endif

              #if DEBUG
              #if INNER
              .ifCaseLet(\Self.State.Cases.inner, action: \Self.Action.Cases.inner) {
                InnerFeature()
              }
              #endif
              #endif

            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case child(ComposableArchitecture.StoreOf<ChildFeature>)
            #if os(macOS)
            case mac(ComposableArchitecture.StoreOf<MacFeature>)
            case macAlert(AlertState<MacAlert>)
            #elseif os(iOS)
            case phone(ComposableArchitecture.StoreOf<PhoneFeature>)
            #else
            case other(ComposableArchitecture.StoreOf<OtherFeature>)
            case another
            #endif

            #if DEBUG
            #if INNER
            case inner(ComposableArchitecture.StoreOf<InnerFeature>)
            case innerDialog(ConfirmationDialogState<InnerDialog>)
            #endif
            #endif

            struct AllCasePaths {
              var child: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<ChildFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.child,
                  extract: {
                    guard case let .child(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #if os(macOS)
              var mac: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<MacFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.mac,
                  extract: {
                    guard case let .mac(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var macAlert: CasePaths.AnyCasePath<CaseScope, AlertState<MacAlert>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.macAlert,
                  extract: {
                    guard case let .macAlert(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #elseif os(iOS)
              var phone: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<PhoneFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.phone,
                  extract: {
                    guard case let .phone(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #else
              var other: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<OtherFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.other,
                  extract: {
                    guard case let .other(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              var another: CasePaths.AnyCasePath<CaseScope, Void> {
                CasePaths.AnyCasePath(
                  embed: {
                    CaseScope.another
                  },
                  extract: {
                    guard case .another = $0 else {
                      return nil
                    };
                    return ()
                  }
                )
              }
              #endif

              #if DEBUG
              #if INNER
              var inner: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<InnerFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.inner,
                  extract: {
                    guard case let .inner(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              @available(*, deprecated, message: "Mark this case '@ReducerCaseIgnored' and declare its action in an explicit 'Action' enum to scope to a store. See the migration guide for more details: https://swiftpackageindex.com/pointfreeco/swift-composable-architecture/main/documentation/composablearchitecture/migratingto1.25#Enum-scopes")
              var innerDialog: CasePaths.AnyCasePath<CaseScope, ConfirmationDialogState<InnerDialog>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.innerDialog,
                  extract: {
                    guard case let .innerDialog(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #endif
              #endif

            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .child = self {
                return \.child
              }
              #if os(macOS)
              if case .mac = self {
                return \.mac
              }
              if case .macAlert = self {
                return \.macAlert
              }
              #elseif os(iOS)
              if case .phone = self {
                return \.phone
              }
              #else
              if case .other = self {
                return \.other
              }
              if case .another = self {
                return \.another
              }
              #endif

              #if DEBUG
              #if INNER
              if case .inner = self {
                return \.inner
              }
              if case .innerDialog = self {
                return \.innerDialog
              }
              #endif
              #endif

              return \.never
            }
            @available(*, deprecated, message: "Mark alert and dialog cases '@ReducerCaseIgnored' and declare their actions in an explicit 'Action' enum")
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.child)
              #if os(macOS)
              allCaseKeyPaths.append(\.mac)
              allCaseKeyPaths.append(\.macAlert)
              #elseif os(iOS)
              allCaseKeyPaths.append(\.phone)
              #else
              allCaseKeyPaths.append(\.other)
              allCaseKeyPaths.append(\.another)
              #endif

              #if DEBUG
              #if INNER
              allCaseKeyPaths.append(\.inner)
              allCaseKeyPaths.append(\.innerDialog)
              #endif
              #endif

              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .child:
              return .child(store._scope(\.child, action: \.child)!)
            #if os(macOS)
            case .mac:
              return .mac(store._scope(\.mac, action: \.mac)!)
            case let .macAlert(v0):
              return .macAlert(v0)
            #elseif os(iOS)
            case .phone:
              return .phone(store._scope(\.phone, action: \.phone)!)
            #else
            case .other:
              return .other(store._scope(\.other, action: \.other)!)
            case .another:
              return .another
            #endif

            #if DEBUG
            #if INNER
            case .inner:
              return .inner(store._scope(\.inner, action: \.inner)!)
            case let .innerDialog(v0):
              return .innerDialog(v0)
            #endif
            #endif

            }
          }
        }

        extension Feature: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_IfConfigPrunesEmptyBranches() {
      assertMacro {
        """
        @Reducer
        enum Feature {
          case child(ChildFeature)

          #if DEBUG
            case value(Int, String)
          #endif
        }
        """
      } expansion: {
        #"""
        enum Feature {
          case child(ChildFeature)

          #if DEBUG
            case value(Int, String)
          #endif

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Feature
            case child(ChildFeature.State)
            #if DEBUG
            case value(Int, String)
            #endif

          }

          @CasePathable
          enum Action {
            case child(ChildFeature.Action)
            #if DEBUG
            case value(Swift.Never)
            #endif

          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              .ifCaseLet(\Self.State.Cases.child, action: \Self.Action.Cases.child) {
                ChildFeature()
              }
            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            case child(ComposableArchitecture.StoreOf<ChildFeature>)
            #if DEBUG
            case value(Int, String)
            #endif

            struct AllCasePaths {
              var child: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<ChildFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.child,
                  extract: {
                    guard case let .child(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }

            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              if case .child = self {
                return \.child
              }
              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              allCaseKeyPaths.append(\.child)
              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            case .child:
              return .child(store._scope(\.child, action: \.child)!)
            #if DEBUG
            case let .value(v0, v1):
              return .value(v0, v1)
            #endif

            }
          }
        }

        extension Feature: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_IfConfigPrunesEmptyBranches_Else() {
      assertMacro {
        """
        @Reducer
        enum Feature {
          #if os(macOS)
            case loading
          #elseif os(iOS) || os(tvOS)
            case child(ChildFeature)
          #elseif DEBUG
            case empty
          #else
            case other(OtherFeature)
          #endif
        }
        """
      } expansion: {
        #"""
        enum Feature {
          #if os(macOS)
            case loading
          #elseif os(iOS) || os(tvOS)
            case child(ChildFeature)
          #elseif DEBUG
            case empty
          #else
            case other(OtherFeature)
          #endif

          @CasePathable
          @dynamicMemberLookup
          @ObservableState
          enum State: ComposableArchitecture.CaseReducerState {
            typealias StateReducer = Feature
            #if os(macOS)
            case loading
            #elseif os(iOS) || os(tvOS)
            case child(ChildFeature.State)
            #elseif DEBUG
            case empty
            #else
            case other(OtherFeature.State)
            #endif

          }

          @CasePathable
          enum Action {
            #if os(macOS)
            case loading(Swift.Never)
            #elseif os(iOS) || os(tvOS)
            case child(ChildFeature.Action)
            #elseif DEBUG
            case empty(Swift.Never)
            #else
            case other(OtherFeature.Action)
            #endif

          }

          @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
          static var body: Reduce<Self.State, Self.Action> {
            ComposableArchitecture.Reduce(
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              #if !(os(macOS)) && (os(iOS) || os(tvOS))
              .ifCaseLet(\Self.State.Cases.child, action: \Self.Action.Cases.child) {
                ChildFeature()
              }
              #elseif !(os(macOS)) && !(DEBUG)
              .ifCaseLet(\Self.State.Cases.other, action: \Self.Action.Cases.other) {
                OtherFeature()
              }
              #endif

            )
          }

          @dynamicMemberLookup
          enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
            #if os(macOS)
            case loading
            #elseif os(iOS) || os(tvOS)
            case child(ComposableArchitecture.StoreOf<ChildFeature>)
            #elseif DEBUG
            case empty
            #else
            case other(ComposableArchitecture.StoreOf<OtherFeature>)
            #endif

            struct AllCasePaths {
              #if os(macOS)
              var loading: CasePaths.AnyCasePath<CaseScope, Void> {
                CasePaths.AnyCasePath(
                  embed: {
                    CaseScope.loading
                  },
                  extract: {
                    guard case .loading = $0 else {
                      return nil
                    };
                    return ()
                  }
                )
              }
              #elseif os(iOS) || os(tvOS)
              var child: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<ChildFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.child,
                  extract: {
                    guard case let .child(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #elseif DEBUG
              var empty: CasePaths.AnyCasePath<CaseScope, Void> {
                CasePaths.AnyCasePath(
                  embed: {
                    CaseScope.empty
                  },
                  extract: {
                    guard case .empty = $0 else {
                      return nil
                    };
                    return ()
                  }
                )
              }
              #else
              var other: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<OtherFeature>> {
                CasePaths.AnyCasePath(
                  embed: CaseScope.other,
                  extract: {
                    guard case let .other(v0) = $0 else {
                      return nil
                    };
                    return v0
                  }
                )
              }
              #endif

            }
            static var allCasePaths: AllCasePaths {
              AllCasePaths()
            }
            var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
              #if os(macOS)
              if case .loading = self {
                return \.loading
              }
              #elseif os(iOS) || os(tvOS)
              if case .child = self {
                return \.child
              }
              #elseif DEBUG
              if case .empty = self {
                return \.empty
              }
              #else
              if case .other = self {
                return \.other
              }
              #endif

              return \.never
            }
            static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
              var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
              #if os(macOS)
              allCaseKeyPaths.append(\.loading)
              #elseif os(iOS) || os(tvOS)
              allCaseKeyPaths.append(\.child)
              #elseif DEBUG
              allCaseKeyPaths.append(\.empty)
              #else
              allCaseKeyPaths.append(\.other)
              #endif

              return allCaseKeyPaths
            }
          }

          @preconcurrency @MainActor
          static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
            switch store.state {
            #if os(macOS)
            case .loading:
              return .loading
            #elseif os(iOS) || os(tvOS)
            case .child:
              return .child(store._scope(\.child, action: \.child)!)
            #elseif DEBUG
            case .empty:
              return .empty
            #else
            case .other:
              return .other(store._scope(\.other, action: \.other)!)
            #endif

            }
          }
        }

        extension Feature: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_ExtensionAccessControl_Public() {
      assertMacro {
        """
        public extension Feature {
          @Reducer
          enum Destination {
            case child(Child)
          }
        }
        """
      } expansion: {
        #"""
        public extension Feature {
          enum Destination {
            case child(Child)

            @CasePathable
            @dynamicMemberLookup
            @ObservableState
            public enum State: ComposableArchitecture.CaseReducerState {
              public typealias StateReducer = Destination
              case child(Child.State)
            }

            @CasePathable
            public enum Action {
              case child(Child.Action)
            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
            public static var body: Reduce<Self.State, Self.Action> {
              ComposableArchitecture.Reduce(
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
                .ifCaseLet(\Self.State.Cases.child, action: \Self.Action.Cases.child) {
                  Child()
                }
              )
            }

            @dynamicMemberLookup
            public enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {
              case child(ComposableArchitecture.StoreOf<Child>)
              public struct AllCasePaths {
                public var child: CasePaths.AnyCasePath<CaseScope, ComposableArchitecture.StoreOf<Child>> {
                  CasePaths.AnyCasePath(
                    embed: CaseScope.child,
                    extract: {
                      guard case let .child(v0) = $0 else {
                        return nil
                      };
                      return v0
                    }
                  )
                }
              }
              public static var allCasePaths: AllCasePaths {
                AllCasePaths()
              }
              public var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                if case .child = self {
                  return \.child
                }
                return \.never
              }
              public static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                var allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] = []
                allCaseKeyPaths.append(\.child)
                return allCaseKeyPaths
              }
            }

            @preconcurrency @MainActor
            public static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
              switch store.state {
              case .child:
                return .child(store._scope(\.child, action: \.child)!)
              }
            }
          }
        }

        extension Feature.Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_ExtensionAccessControl_Package() {
      assertMacro {
        """
        package extension Feature {
          @Reducer
          enum Destination {
          }
        }
        """
      } expansion: {
        #"""
        package extension Feature {
          enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState
            package enum State: ComposableArchitecture.CaseReducerState {
              package typealias StateReducer = Destination

            }

            @CasePathable
            package enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
            package static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup
            package enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {

              package struct AllCasePaths {

              }
              package static var allCasePaths: AllCasePaths {
                AllCasePaths()
              }
              package var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                return \.never
              }
              package static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                []
              }
            }

            @preconcurrency @MainActor
            package static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
              switch store.state {

              }
            }
          }
        }

        extension Feature.Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_ExtensionAccessControl_ExplicitInternalOverride() {
      assertMacro {
        """
        public extension Feature {
          @Reducer
          internal enum Destination {
          }
        }
        """
      } expansion: {
        #"""
        public extension Feature {
          internal enum Destination {

            @CasePathable
            @dynamicMemberLookup
            @ObservableState
            enum State: ComposableArchitecture.CaseReducerState {
              typealias StateReducer = Destination

            }

            @CasePathable
            enum Action {

            }

            @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
            static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
              ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
            }

            @dynamicMemberLookup
            enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {

              struct AllCasePaths {

              }
              static var allCasePaths: AllCasePaths {
                AllCasePaths()
              }
              var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                return \.never
              }
              static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                []
              }
            }

            @preconcurrency @MainActor
            static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
              switch store.state {

              }
            }
          }
        }

        extension Feature.Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testEnum_ExtensionAccessControl_NestedTypeDoesNotInherit() {
      assertMacro {
        """
        public extension Feature {
          enum Namespace {
            @Reducer
            enum Destination {
            }
          }
        }
        """
      } expansion: {
        #"""
        public extension Feature {
          enum Namespace {
            enum Destination {

              @CasePathable
              @dynamicMemberLookup
              @ObservableState
              enum State: ComposableArchitecture.CaseReducerState {
                typealias StateReducer = Destination

              }

              @CasePathable
              enum Action {

              }

              @ComposableArchitecture.ReducerBuilder<Self.State, Self.Action>
              static var body: ComposableArchitecture.EmptyReducer<Self.State, Self.Action> {
                ComposableArchitecture.EmptyReducer<Self.State, Self.Action>()
              }

              @dynamicMemberLookup
              enum CaseScope: ComposableArchitecture._CaseScopeProtocol, CasePaths.CasePathable {

                struct AllCasePaths {

                }
                static var allCasePaths: AllCasePaths {
                  AllCasePaths()
                }
                var `case`: CasePaths.PartialCaseKeyPath<CaseScope> {
                  return \.never
                }
                static var _allCaseKeyPaths: [CasePaths.PartialCaseKeyPath<CaseScope>] {
                  []
                }
              }

              @preconcurrency @MainActor
              static func scope(_ store: ComposableArchitecture.Store<Self.State, Self.Action>) -> CaseScope {
                switch store.state {

                }
              }
            }
          }
        }

        extension Feature.Namespace.Destination: ComposableArchitecture.CaseReducer, ComposableArchitecture.Reducer {
        }
        """#
      }
    }

    func testStruct_ExtensionAccessControl_Public() {
      assertMacro {
        """
        public extension Feature {
          @Reducer
          struct Child {
          }
        }
        """
      } expansion: {
        #"""
        public extension Feature {
          struct Child {

            @ObservableState
            public struct State: Codable, Equatable, Hashable, Sendable {
              public init() {
              }
            }

            public enum Action: Equatable, Hashable, Sendable {
            }

            public let body = ComposableArchitecture.EmptyReducer<State, Action>()
          }
        }

        extension Feature.Child: ComposableArchitecture.Reducer {
        }
        """#
      }
    }
  }
#endif
