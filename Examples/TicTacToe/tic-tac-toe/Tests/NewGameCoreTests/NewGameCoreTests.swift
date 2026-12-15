import ComposableArchitecture
import GameCore
import NewGameCore
import Testing

@MainActor
struct NewGameCoreTests {
  @Test
  func integration() async {
    let store = TestStore(initialState: NewGame.State()) {
      NewGame()
    }
    await store.send(.binding(.set(\.oPlayerName, "Blob Sr."))) {
      $0.oPlayerName = "Blob Sr."
    }
    await store.send(.binding(.set(\.xPlayerName, "Blob Jr."))) {
      $0.xPlayerName = "Blob Jr."
    }
    await store.send(.letsPlayButtonTapped) {
      $0.game = Game.State(oPlayerName: "Blob Sr.", xPlayerName: "Blob Jr.")
    }
    await store.send(.game(.presented(.cellTapped(row: 0, column: 0)))) {
      $0.game!.board[0][0] = .x
      $0.game!.currentPlayer = .o
    }
    await store.send(.game(.presented(.quitButtonTapped)))
    await store.receive(\.game.dismiss) {
      $0.game = nil
    }
    await store.send(.letsPlayButtonTapped) {
      $0.game = Game.State(oPlayerName: "Blob Sr.", xPlayerName: "Blob Jr.")
    }
    await store.send(.game(.dismiss)) {
      $0.game = nil
    }
    await store.send(.logoutButtonTapped)
  }
}
