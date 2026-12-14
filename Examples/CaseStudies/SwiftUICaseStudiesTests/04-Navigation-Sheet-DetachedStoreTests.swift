import ComposableArchitecture
import Testing

@testable import SwiftUICaseStudies

@MainActor
struct DetachedStoreTests {
  @Test
  func composerInvokesDelegateCallback() async {
    let sentMessages = LockIsolated<[String]>([])
    let store = TestStore(initialState: MessageComposer.State()) {
      MessageComposer { message in
        sentMessages.withValue { $0.append(message) }
      }
    }

    await store.send(.sendButtonTapped)
    await store.finish()
    #expect(sentMessages.value == [])

    await store.send(\.binding.draft, "Hello!") {
      $0.draft = "Hello!"
    }
    await store.send(.sendButtonTapped)
    await store.finish()
    #expect(sentMessages.value == ["Hello!"])
  }

  @Test
  func parentReceivesMessage() async {
    let store = TestStore(initialState: DetachedStore.State()) {
      DetachedStore()
    }

    await store.send(.composeButtonTapped) {
      $0.isComposerPresented = true
    }
    await store.send(.composerSentMessage("Hello!")) {
      $0.isComposerPresented = false
      $0.messages = ["Hello!"]
    }
    await store.send(.composeButtonTapped) {
      $0.isComposerPresented = true
    }
    await store.send(\.binding.isComposerPresented, false) {
      $0.isComposerPresented = false
    }
  }
}
