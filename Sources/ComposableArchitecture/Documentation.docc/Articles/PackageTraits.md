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

The most common warnings you will encounter, and how to fix them, are:

| Deprecated                                                | Instead                                                              |
| --------------------------------------------------------- | -------------------------------------------------------------------- |
| `store.scope(state: \.child, action: \.child)`            | Omit the `state` label: `store.scope(\.child, action: \.child)`      |
| `Scope(state: \.child, action: \.child) { … }`            | Omit the `state` label: `Scope(\.child, action: \.child) { … }`      |
| `Effect.concatenate`                                      | Sequence the work in a single `.run` effect                          |
| `Effect.map`                                              | Construct the effect directly in the feature                         |
| `onChange(of:)` with a trailing reducer                   | Use the `onChange(of:)` that returns an effect                       |
| `store.send(_:animation:)`                                | `withAnimation { _ = store.send(action) }`                           |
| `store.publisher`                                         | Observe the store directly with `observe` or `Observations`          |
| Mutating a store's state directly, _e.g._ `store.x = y`   | Send an action, or derive a binding                                  |
| `for` loops in a reducer builder                          | [Let us know][new-discussion] about your use case                    |
| `testStore.send(\.path.to.action)`                        | Send the action directly: `testStore.send(.path(.to(.action)))`      |

> Important: Do not simply remove the `state` label when deriving a binding for navigation, such as
> `$store.scope(state: \.destination?.edit, …)`. You must also update its key path, as described in
> [the next section](#ComposableArchitecture2DeprecationOverloads).

This trait also enables the `CasePaths2Deprecations` trait of our [CasePaths][swift-case-paths]
library, which requires you to update any `enum.modify` call-sites to `try enum.modify`.

You can turn this trait off and on so that you can slowly work through the deprecation warnings, but
once all warnings are fixed leave it on so that you are notified of any new
deprecations in future 1.x releases. See <doc:MigratingTo1.25> for more information on many of these
changes.

## ComposableArchitecture2DeprecationOverloads

Some deprecations can only be surfaced by adding overloads to the library. This trait adds overloads
that help you update how you scope stores. It also enables
[`ComposableArchitecture2Deprecations`](#ComposableArchitecture2Deprecations), and so you will see
all of the warnings from that trait, too.

#### Navigation

The most common change is to the bindings that drive sheets, alerts, and other forms of navigation.
They must be scoped with the projected value of the `@Presents` state, using `$`:

```diff
-.sheet(item: $store.scope(state: \.child, action: \.child)) {
+.sheet(item: $store.scope(\.$child, action: \.child)) {
```

If the state is a `@Reducer enum`, scope to the entire enum and then chain onto the case:

```diff
-.sheet(item: $store.scope(state: \.destination?.edit, action: \.destination.edit)) {
+.sheet(item: $store.scope(\.$destination, action: \.destination).edit) {
```

Alerts and confirmation dialogs held in a destination enum require additional work. See
<doc:MigratingTo1.25#Enum-scopes> for more information.

> Important: If you have already removed the `state` label from one of these scopes without also
> adding the `$`, then you will get a compiler error instead of a warning when this trait is
> enabled:
>
> ```swift
> $store.scope(\.child, action: \.child)
> // 🛑 Cannot convert value of type 'WritableKeyPath<State, Child.State?>' to expected
> //    argument type 'WritableKeyPath<State, PresentationState<Child.State>>'
> ```

#### Computed state

Optional and collection state must be scoped with a writable key path, and so you will be warned if
you scope to a get-only computed property:

```swift
var favorites: IdentifiedArrayOf<Row.State> {
  rows.filter(\.isFavorite)
}

ForEach(store.scope(\.favorites, action: \.rows)) { store in
  // ⚠️ Scope using a writable key path, instead
}
```

To fix this, scope to a stored property instead.

#### Turn the trait off when you are done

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
  * [Subtleties](#Subtleties)
  * [Troubleshooting](#Troubleshooting)

### What the trait does

By default, when an action is sent to the store and an effect is returned, the effect's work is
scheduled to start at some later time on a background thread. That makes tests difficult to write,
because there is no way to know when the effect has actually started. ``TestStore`` hides this from
you by repeatedly yielding, in the hope that effects make enough progress before it performs its
assertions. This usually works, but it slows down tests and it can fail when a machine is under
heavy load.

When the trait is enabled:

  * Effects run on the main actor, and start immediately. By the time `store.send` returns, the
    effect has executed all the way up to the first place it truly suspends. This includes effects
    that are merged or made cancellable.
  * The closures handed to `.run` and `withTaskCancellation` are
    [`nonisolated(nonsending)`][se-0461], which means they run in the isolation of whoever called
    them instead of hopping to a background thread.
  * ``TestStore`` no longer yields on your behalf, and no longer overrides Swift's global executor
    to force all work onto the main thread.

The last point is why enabling the trait can require changes to your code. Anything that previously
worked only because the test store waited long enough now needs to be dealt with explicitly.

### Migrating your features

#### Step 1: Make dependencies nonsending

Historically, invoking a `nonisolated` async function or closure always hopped to a background
thread, even if it did no work that needed to be there. Each of these hops is a chance for work to
be interleaved in an order you do not expect. A dependency with a plain async closure has this
problem:

```swift
struct APIClient {
  var fetchUser: @Sendable (User.ID) async throws -> User
}
```

The best way to fix this is to enable Swift's `NonisolatedNonsendingByDefault` upcoming feature in
_every_ module that defines features or dependencies. No changes to the dependency are necessary:

```swift
.target(
  name: "APIClient",
  swiftSettings: [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault")
  ]
)
```

In Xcode, this is the "nonisolated(nonsending) By Default" build setting, and it is also included in
"Approachable Concurrency". This feature must be enabled in the module that _declares_ the
dependency. Enabling it only in your app target does not affect closures declared in other modules.

Alternatively, you can annotate individual endpoints:

```diff
 struct APIClient {
-  var fetchUser: @Sendable (User.ID) async throws -> User
+  var fetchUser: nonisolated(nonsending) @Sendable (User.ID) async throws -> User
 }
```

> Tip: If you are worried about enabling the feature in a large module, Swift comes with a tool that
> annotates your existing functions with `@concurrent` so that their behavior is preserved. You can
> then remove the annotations at your own pace:
>
> ```sh
> swift package migrate --to-feature NonisolatedNonsendingByDefault
> ```

#### Step 2: Move expensive work off the main actor

> Warning: This is the most important change to look out for in your application, because the
> compiler will not help you find it.

Without the trait, the body of a `.run` effect executes on a background thread. With the trait it
executes on the main actor. Awaiting a network request or a clock does not block the main thread,
but synchronous work, such as decoding a large payload or processing an image, does:

```swift
return .run { send in
  let data = try await apiClient.download(url)  // ✅ Suspends without blocking the main thread
  let image = process(data)                     // ⚠️ Blocks the main thread
  await send(.imageProcessed(image))
}
```

Move such work to a function that is explicitly marked as `@concurrent`:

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

The same is true of any dependency you made nonsending in the previous step. If its implementation
performs expensive work, move that work into a `@concurrent` function.

### Migrating your tests

#### Step 1: Isolate tests to the main actor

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

#### Step 2: Finish effects at the end of tests

When an effect is cancelled it does not disappear immediately. It must first be resumed so that it
can throw a cancellation error and clean up after itself. If a test ends by sending an action that
cancels an effect, then the test store can be deallocated before that happens, causing a test
failure:

> Failed: An effect returned for this action is still running. It must complete before the end of
> the test.

To fix this, explicitly wait for effects to finish at the end of the test:

```diff
 await store.send(.stopTimerButtonTapped)
+await store.finish()
```

#### Step 3: Update to Clocks 2

The trait works with both versions 1 and 2 of our [Clocks][swift-clocks] library, but version 1's
`TestClock` also yields repeatedly under the hood, which can hide problems. We recommend using
version 2 once your tests pass with the trait enabled. There are a few things to know about its
`TestClock`:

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

In an Xcode project, add the same URL to your project's package dependencies and choose the "Up to
Next Major Version" rule, starting from 1.0.0. When you are ready to use version 2, remove the
dependency or update its version.

### Subtleties

#### Actions can be processed before `send` returns

Since effects start immediately, an effect that does not need to suspend can send its actions back
into the system before `store.send` returns:

```swift
case .refreshButtonTapped:
  state.isLoading = true
  return .run { send in
    await send(.response(cache.value))
  }
case let .response(value):
  state.isLoading = false
  state.value = value
  return .none
```

```swift
store.send(.refreshButtonTapped)
store.isLoading  // false with the trait, true without it
```

Check for code that reads state right after sending an action, and for UI that depends on a brief
intermediate state being rendered.

#### Only the first part of an effect is immediate

An effect runs without interruption only until it first suspends. From then on it is resumed by
Swift's concurrency runtime like any other async work. Immediately starting an effect does not mean
it is immediately finished.

#### Child tasks do not stay on the main actor

Only the body of the effect, and the nonsending functions it calls, run on the main actor. The
following all start work on a background thread, just as they do without the trait:

  * `async let`
  * `withTaskGroup`, including the body of the group as well as `group.addTask`
  * `Task { }` and `Task.detached { }`
  * `@concurrent` functions, and async closures that are not `nonisolated(nonsending)`

This means that there is no guarantee of the order this work is performed in, and that a `TestClock`
from version 2 of Clocks cannot be used in it. If you are only using a task group to run a few units
of work at once, you can merge effects instead. Merged effects start on the main actor, in the order
they are listed:

```swift
return .merge(
  .run { send in
    try await clock.sleep(for: .seconds(1))
    await send(.first)
  },
  .run { send in
    try await clock.sleep(for: .seconds(2))
    await send(.second)
  }
)
```

If you do need a task group, you can explicitly isolate its children:

```swift
group.addTask { @MainActor in
  try await clock.sleep(for: .seconds(1))
}
```

Such children run on the main actor, but they do not start immediately.

#### A passing test does not mean there are no thread hops

The `receive` method on ``TestStore`` waits for a short amount of time for an action to be received,
and so it will usually succeed even if a dependency hops to a background thread. To prove that a
dependency is called on the main actor, assert it in the test:

```swift
let store = TestStore(initialState: Feature.State()) {
  Feature()
} withDependencies: {
  $0.apiClient.fetchUser = { _ in
    MainActor.assertIsolated()
    return .mock
  }
}
```

#### Test stores no longer use the main serial executor

Test stores no longer serialize all work to the main thread, and the `useMainSerialExecutor`
argument of ``TestStore``'s initializer is ignored. If your tests relied on this to order work in
task groups or unstructured tasks, use one of the approaches above to make the order explicit.

#### Cancellable work always runs on the main actor

With the trait enabled, `withTaskCancellation` always runs its operation on the main actor, even
when it is called from another actor. For this reason it no longer has an `isolation` parameter, and
so you must remove that argument if you specify it explicitly:

```diff
-await withTaskCancellation(id: CancelID.request, isolation: self) {
+await withTaskCancellation(id: CancelID.request) {
   // ...
 }
```

#### Combine schedulers still yield

The `TestScheduler` of our [Combine Schedulers][combine-schedulers] library still yields when it is
advanced, whether or not this trait is enabled. Composable Architecture 2.0 does not depend on this
library, and so we recommend using a clock in place of a scheduler, such as the `mainQueue`
dependency, in your effects.

#### Behavior depends on the operating system

| Platform                                        | Effects run on the main actor | Effects start immediately | ``TestStore`` is available |
| ----------------------------------------------- | ----------------------------- | ------------------------- | -------------------------- |
| iOS 17, macOS 14, tvOS 17, watchOS 10 and later | Yes                           | Yes                       | Yes                        |
| iOS 16, macOS 13, tvOS 16, watchOS 9            | Yes                           | No                        | No                         |

Older platforms do not provide a way to start a task immediately, and so effects start at the next
opportunity. Your application will still work on these platforms, but do not write application logic
that _requires_ effects to start immediately if you support them. If your test target supports older
platforms, raise its minimum deployment target or mark your tests as `@available(iOS 17, *)`.

### Troubleshooting

| Problem                                                                 | Solution                                                                                 |
| ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| "An effect returned for this action is still running"                   | [Finish effects](#Step-2-Finish-effects-at-the-end-of-tests) at the end of the test.     |
| "'TestClock' requires Swift 6.4"                                        | Update to Swift 6.4, or [go back to version 1](#Step-3-Update-to-Clocks-2) of Clocks.    |
| "'TestClock' cannot sleep in nonisolated contexts"                      | Make sure the trait is enabled, and that the clock is not used in a [child task](#Child-tasks-do-not-stay-on-the-main-actor). |
| Actions are received in a different order from one run to the next      | Look for [child tasks](#Child-tasks-do-not-stay-on-the-main-actor), and use `.merge` instead. |
| A test hangs when advancing a clock and then awaiting a task            | The work started after the clock was advanced. Run it in an effect using a ``TestStore`` instead of in a `Task`. |
| The UI stutters after enabling the trait                                | [Move expensive work](#Step-2-Move-expensive-work-off-the-main-actor) off the main actor. |
| "Extra argument 'isolation' in call" for `withTaskCancellation`          | Remove the [`isolation`](#Cancellable-work-always-runs-on-the-main-actor) argument.      |
| "'TestStore' is only available in iOS 17.0 or newer"                    | Raise the deployment target of your [test target](#Behavior-depends-on-the-operating-system). |

[combine-schedulers]: https://github.com/pointfreeco/combine-schedulers
[new-discussion]: https://github.com/pointfreeco/swift-composable-architecture/discussions/new
[se-0450]: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0450-swiftpm-package-traits.md
[se-0461]: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0461-async-function-isolation.md
[swift-case-paths]: https://github.com/pointfreeco/swift-case-paths
[swift-clocks]: https://github.com/pointfreeco/swift-clocks
