# Package traits

Learn how to use the library's package traits to prepare your code base for Composable Architecture
2.0, one step at a time.

## Overview

Composable Architecture 2.0 will remove a number of APIs and will change how effects are executed.
To ease the transition, the 1.x series of the library ships with [package traits][se-0450] that let
you opt into these changes early, and migrate at your own pace.

You can adopt the traits in any order, but we recommend starting with
`ComposableArchitecture2Deprecations` since it only emits warnings.

  * [Enabling traits](#Enabling-traits)
  * [ComposableArchitecture2Deprecations](#ComposableArchitecture2Deprecations)
  * [ComposableArchitecture2DeprecationOverloads](#ComposableArchitecture2DeprecationOverloads)
  * [ReliableConcurrency](#ReliableConcurrency)
  * [RethrowingTestStore](#RethrowingTestStore)

## Enabling traits

In a package, specify the traits on your dependency on the Composable Architecture in your
Package.swift:

```swift
.package(
  url: "https://github.com/pointfreeco/swift-composable-architecture",
  from: "1.28.0",
  traits: [
    "ComposableArchitecture2Deprecations",
    "ReliableConcurrency",
    "RethrowingTestStore",
  ]
)
```

In an Xcode project, starting from Xcode 26.4, traits can be enabled from the "Package Dependencies"
tab of your project's settings.

## ComposableArchitecture2Deprecations

APIs that will be changed or removed in 2.0 are soft-deprecated in 1.x, which means they are treated
as deprecated in Xcode autocomplete and documentation, but they do not emit warnings. Enable this 
trait to turn the soft deprecations into compiler warnings. It has no effect on how your features 
behave.

You can turn this trait off and on so that you can slowly work through the deprecation warnings, but
once all warnings are fixed leave it on so that you are notified of any new
deprecations in future 1.x releases. See <doc:MigratingTo1.25> for more information on many of these
changes.

The most common warnings you will encounter, and how to fix them, are:

##### Store scoping

The first argument label, `state`, has been removed from `Store.scope`:

```diff
-store.scope(state: \.child, action: \.child)
+store.scope(\.child, action: \.child)
```

And from ``Scope``:

```diff
-Scope(state: \.child, action: \.child) { … }
+Scope(\.child, action: \.child) { … }
```

##### Store binding scopes

When scoping on bindable stores you will drop the `state` argument as described above, _and_ scope
through the projected value of state:

```diff
-$store.scope(state: \.child, action: \.child)
+$store.scope(\.$child, action: \.child)
```

When deriving bindings for a case on an enum you will further make the following change:

```diff
-$store.scope(state: \.destination?.sheet, action: \.destination.sheet)
+$store.scope(\.$destination, action: \.destination).sheet
```

##### Effect.concatenate

This API will be removed in 2.0, and instead perform all work serially in a single `.run`:

```swift
return .run { send in
  let response1 = try await client.fetch()
  await send(.response(response1))
  let response2 = try await client.fetch()
  await send(.response(response2))
}
```

##### Effect.map

This API will be removed in 2.0, and instead perform all work in 
 [`Effect.run`](<doc:Effect/run(priority:name:operation:catch:fileID:filePath:line:column:)>):

```swift
return .run { send in
  let data = try await client.fetch()
  let transformedData = transform(data)
  await send(.response(transformedData))
}
```

##### Reducer.onChange

``Reducer/onChange(of:_:)`` now returns an ``Effect`` instead of a ``Reducer``:

```diff
 .onChange(of: …) { oldValue, state in
-  Reduce { state, action in
     .run { send in … }
-  }
 }
```

##### Store.send(_:animation:), Store.send(_:transaction:)

The `send` method on ``Store`` no longer takes an `animation` or `transaction` argument. Instead,
wrap `send` in `withAnimation` or `withTransaction`:

```diff
-store.send(.tap, animation: .default)
+withAnimation {
+  store.send(.tap)
+}
```

##### Store.publisher

This API will not exist in 2.0, instead observe state changes in the store using `observe`:

```diff
-store.publisher
-  .sink { print("State changed: \($0)") }
-  .store(in: …)
+observe { [weak store] in 
+  guard let store else { return }
+  print("State changed: \(store.state)")
+}
```

##### Direct mutations to store when using BindingAction

Direct mutation to store state is technically allowed when using `BindingAction`s, but that will 
no longer be allowed in 2.0. Instead, send an action:

```diff
-store.isOn = true
+store.send(.set(\.isOn, true)) 
```

##### Sending TestStore actions with case paths

```diff
-testStore.send(\.path.to.action)
+testStore.send(.path(.to(.action)))
```

##### CasePath.modify

The `ComposableArchitecture2Deprecations` trait also enables the `CasePaths2Deprecations` trait of
our [CasePaths][swift-case-paths] library, which requires you to update any `enum.modify`
call-sites to `try enum.modify`:

```diff
-state.modify(\.loaded) { $0.name += "!" }
+try state.modify(\.loaded) { $0.name += "!" }
```

## ComposableArchitecture2DeprecationOverloads

Some deprecations can only be surfaced by adding overloads to the library. This trait adds overloads
that help you update how you scope stores. It also enables
[`ComposableArchitecture2Deprecations`](#ComposableArchitecture2Deprecations), and so you will see
all of the warnings from that trait, too.

The additional overloads can slow down compilation, and can even prevent existing code from
compiling. Enable the trait, fix the warnings and errors, and then replace it with
`ComposableArchitecture2Deprecations` so that you continue to be notified of other deprecations:

```diff
 traits: [
-  "ComposableArchitecture2DeprecationOverloads",
+  "ComposableArchitecture2Deprecations",
 ]
```

## ReliableConcurrency

This trait changes how the library executes effects so that they run in a predictable order on the
main actor, rather than being scheduled on a background thread. This is how effects work in
Composable Architecture 2.0, and adopting it now will make the transition to 2.0 much smoother. It
requires Swift 6.2 or later.

  * [What the trait does](#What-the-trait-does)
  * [Migrating your features](#Migrating-your-features)
  * [Migrating your tests](#Migrating-your-tests)

### What the trait does

The trait turns my async APIs in the libary into `nonisolated(nonsending)`, which helps alleviate
unnecessary thread hops and context switches, making app code more predicatable and tests more
deterministic.

When the trait is enabled:

  * Effects run on the main actor, and start immediately. By the time `store.send` returns, the
    effect has executed all the way up to the first place it truly suspends. This includes effects
    that are merged or made cancellable.
  * The closures handed to `.run` and `withTaskCancellation` are
    [`nonisolated(nonsending)`][se-0461], which means they run in the isolation of whoever called
    them instead of hopping to a background thread.
  * ``TestStore`` no longer yields on your behalf, and no longer overrides Swift's global executor
    to force all work onto the main thread.
  * ``Store`` and ``TestStore`` are strictly isolated to the main actor. Using them from
    synchronous, nonisolated code is a compiler error instead of a warning.

You may need to make some changes to your code in order to keep your tests passes due to the fact
that the ``TestStore`` no longer proactively yields on your behalf.

### Migrating your features

##### Step 1: Make dependencies nonsending

All async APIs in your dependencies should become `nonisolated(nonsending)` in order for synchronous
mock implementations to not incur thread hops during tests. The easiest way to do this is to 
enable `NonisolatedNonsendingByDefault` in your SwiftPM package or Xcode project.

Alternatively, you can annotate individual endpoints as `nonisolated(nonsending)`:

```diff
 struct APIClient {
-  var fetchUser: @Sendable (User.ID) async throws -> User
+  var fetchUser: nonisolated(nonsending) @Sendable (User.ID) async throws -> User
 }
```

##### Step 2: Move expensive work off the main actor

When the trait is on the body of `.run` effects will be run on the main thread. Typically this is 
not a problem because one very rarely performs heavy work in the effect, and instead suspends to
call out to other APIs, and those APIs will still operate on the global executor.

But, on the off chance that you are performing heavy work in `.run`, such as decoding a lot of data,
you can move that work to a `@concurrent` function to force it onto the global executor:

```swift
@concurrent
func process(_ data: Data) async -> UIImage {
  // ...
}

return .run { send in
  let data = try await apiClient.download(url)
  let image = await process(data)  // ✅ Runs on a background thread
  await send(.imageProcessed(image))
}
```

##### Step 3: Interact with stores on the main actor

``Store`` has always been isolated to the main actor, but it was marked as `@preconcurrency`, which
allowed it to be used from synchronous, nonisolated code with at most a warning. When the trait is
on this leniency is removed, and such code no longer compiles:

```swift
final class Coordinator {
  let store: StoreOf<Feature>

  func refresh() {
    store.send(.refreshButtonTapped)
    // 🛑 Call to main actor-isolated instance method 'send' in a synchronous nonisolated context
  }
}
```

This applies to creating a store, accessing its state, sending it actions, and scoping it. You will
now be responsible for providing a `@MainActor` context to interact with the store.

### Migrating your tests

##### Isolate tests to the main actor

Mark your tests, or an entire suite, as `@MainActor`. Otherwise the test itself runs on a background
thread, and effects can make progress in between the lines of your test:

```diff
+@MainActor
 struct FeatureTests {
   @Test func basics() async {
-    let store = await TestStore(initialState: Feature.State()) {
+    let store = TestStore(initialState: Feature.State()) {
       Feature()
     }
     // ...
   }
 }
```

##### Finish effects at the end of tests

For any tests that cancel effects at the end, you may need to add 
[`finish()`](<doc:TestStore/finish(timeout:fileID:file:line:column:)>) at the end of the test:

```diff
 await store.send(.stopTimerButtonTapped)
+await store.finish()
```

##### Update to Clocks 2

The trait works with both versions 1 and 2 of our [Clocks][swift-clocks] library, but version 1's
`TestClock` also yields repeatedly under the hood, which can hide problems. We recommend using
Clocks 2.0 when enabling this trait.

Things to keep in mind:

  * It requires Swift 6.4.
  * It can only sleep in actor-isolated code, which is the case for effects _only_ when this trait
    is enabled.
  * `TestClock.run()` is now a throwing function, and so must be invoked with `try await`.
  * `TestClock.checkSuspension()` has been replaced by `checkSleeps()`, which is synchronous.

Swift packages resolve to the newest version of a dependency that is allowed, and so you may already
be using version 2. If you use an older version of Swift, or are not ready to enable the trait, you
can go back to the previous `TestClock` by adding an explicit dependency on version 1 of Clocks:

```swift
.package(url: "https://github.com/pointfreeco/swift-clocks", from: "1.0.0")
```

When you are ready to use version 2, remove the dependency or update its version.

##### Test stores no longer use the main serial executor

Test stores no longer serialize all work to the main thread, and the `useMainSerialExecutor`
argument of ``TestStore``'s initializer is ignored. If your tests relied on this to order work in
task groups or unstructured tasks, you may need to do more work to get a deterministically passing
test suite.

## RethrowingTestStore

By default, an error thrown from the trailing closure of a ``TestStore`` assertion, such as
`send`, `receive`, or `assert`, is caught and reported as a test failure. In Composable
Architecture 2.0 these errors are instead rethrown, and so the assertion must be marked with `try`
and the test must be marked `throws`. Enable this trait to adopt this behavior today:

```diff
-@Test func increment() async {
+@Test func increment() async throws {
   let store = TestStore(initialState: Feature.State(child: .loaded(Child.State()))) {
     Feature()
   }
-  await store.send(.child(.loaded(.incrementButtonTapped))) {
+  try await store.send(.child(.loaded(.incrementButtonTapped))) {
     try $0.child.modify(\.loaded) { $0.count = 1 }
   }
 }
```

Non-throwing assertions are unaffected. Errors thrown while exhaustivity is off and the assertion
is skipped are still reported as test failures, rather than rethrown.

[combine-schedulers]: https://github.com/pointfreeco/combine-schedulers
[new-discussion]: https://github.com/pointfreeco/swift-composable-architecture/discussions/new
[se-0450]: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0450-swiftpm-package-traits.md
[se-0461]: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md
[swift-case-paths]: https://github.com/pointfreeco/swift-case-paths
[swift-clocks]: https://github.com/pointfreeco/swift-clocks
