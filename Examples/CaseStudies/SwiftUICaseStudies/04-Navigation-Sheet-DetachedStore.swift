import ComposableArchitecture
import SwiftUI

private let readMe = """
  This screen demonstrates how to present a child feature that is powered by its own "detached" \
  store, rather than being integrated into the parent feature's domain.
  """

@Reducer
struct DetachedStore {
  @ObservableState
  struct State: Equatable {
    var isComposerPresented = false
    var messages: [String] = []
  }

  enum Action: BindableAction {
    case binding(BindingAction<State>)
    case composeButtonTapped
    case composerSentMessage(String)
  }

  var body: some Reducer<State, Action> {
    BindingReducer()
    Reduce { state, action in
      switch action {
      case .binding:
        return .none

      case .composeButtonTapped:
        state.isComposerPresented = true
        return .none

      case .composerSentMessage(let message):
        state.isComposerPresented = false
        state.messages.insert(message, at: 0)
        return .none
      }
    }
  }
}

@Reducer
struct MessageComposer {
  @ObservableState
  struct State: Equatable {
    var draft = ""
  }

  enum Action: BindableAction {
    case binding(BindingAction<State>)
    case sendButtonTapped
  }

  let onSend: @MainActor (String) -> Void

  var body: some Reducer<State, Action> {
    BindingReducer()
    Reduce { state, action in
      switch action {
      case .binding:
        return .none

      case .sendButtonTapped:
        guard !state.draft.isEmpty else { return .none }
        return .run { [draft = state.draft] _ in
          await onSend(draft)
        }
      }
    }
  }
}

struct DetachedStoreView: View {
  @Bindable var store: StoreOf<DetachedStore>

  var body: some View {
    Form {
      Section {
        AboutView(readMe: readMe)
      }
      Section {
        Button("Compose message") {
          store.send(.composeButtonTapped)
        }
      }
      Section {
        if store.messages.isEmpty {
          Text("No messages yet").foregroundStyle(.secondary)
        }
        ForEach(Array(store.messages.enumerated()), id: \.offset) { _, message in
          Text(message)
        }
      } header: {
        Text("Messages")
      }
    }
    .sheet(isPresented: $store.isComposerPresented) {
      MessageComposerView { message in
        store.send(.composerSentMessage(message))
      }
      .presentationDetents([.medium])
    }
    .navigationTitle("Detached store")
  }
}

struct MessageComposerView: View {
  @Environment(\.dismiss) private var dismiss
  @StateObject private var store: StoreOf<MessageComposer>

  init(onSend: @escaping @MainActor (String) -> Void) {
    _store = StateObject(
      wrappedValue: Store(initialState: MessageComposer.State()) {
        MessageComposer(onSend: onSend)
      }
    )
  }

  var body: some View {
    NavigationStack {
      Form {
        TextField("Message", text: $store.draft)
      }
      .navigationTitle("New message")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") {
            dismiss()
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Send") {
            store.send(.sendButtonTapped)
          }
          .disabled(store.draft.isEmpty)
        }
      }
    }
  }
}

#Preview {
  NavigationStack {
    DetachedStoreView(
      store: Store(initialState: DetachedStore.State()) {
        DetachedStore()
      }
    )
  }
}
