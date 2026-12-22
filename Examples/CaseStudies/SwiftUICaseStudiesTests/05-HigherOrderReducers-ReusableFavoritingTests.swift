import ComposableArchitecture
import Foundation
import Testing

@testable import SwiftUICaseStudies

@MainActor
struct ReusableComponentsFavoritingTests {
  @Test
  func happyPath() async {
    let clock = TestClock()

    let episodes: IdentifiedArrayOf<Episode.State> = [
      Episode.State(
        id: UUID(0),
        isFavorite: false,
        title: "Functions"
      ),
      Episode.State(
        id: UUID(1),
        isFavorite: false,
        title: "Functions"
      ),
      Episode.State(
        id: UUID(2),
        isFavorite: false,
        title: "Functions"
      ),
    ]
    let store = TestStore(initialState: Episodes.State(episodes: episodes)) {
      Episodes(
        favorite: { @MainActor _, isFavorite in
          try await clock.sleep(for: .seconds(1))
          return isFavorite
        }
      )
    }

    await store.send(.episodes(.element(id: UUID(0), action: .favorite(.buttonTapped)))) {
      $0.episodes[id: UUID(0)]?.isFavorite = true
    }
    await clock.advance(by: .seconds(1))
    await store.receive(\.episodes[id: episodes[0].id].favorite.response.success)

    await store.send(.episodes(.element(id: episodes[1].id, action: .favorite(.buttonTapped)))) {
      $0.episodes[id: UUID(1)]?.isFavorite = true
    }
    await store.send(.episodes(.element(id: episodes[1].id, action: .favorite(.buttonTapped)))) {
      $0.episodes[id: UUID(1)]?.isFavorite = false
    }
    await clock.advance(by: .seconds(1))
    await store.receive(\.episodes[id: episodes[1].id].favorite.response.success)
  }

  @Test
  func unhappyPath() async {
    let episodes: IdentifiedArrayOf<Episode.State> = [
      Episode.State(
        id: UUID(0),
        isFavorite: false,
        title: "Functions"
      )
    ]
    let store = TestStore(initialState: Episodes.State(episodes: episodes)) {
      Episodes(favorite: { _, _ in throw FavoriteError() })
    }

    await store.send(.episodes(.element(id: UUID(0), action: .favorite(.buttonTapped)))) {
      $0.episodes[id: UUID(0)]?.isFavorite = true
    }

    await store.receive(\.episodes[id: episodes[0].id].favorite.response.failure) {
      $0.episodes[id: UUID(0)]?.alert = AlertState {
        TextState("Favoriting failed.")
      }
    }

    await store.send(.episodes(.element(id: UUID(0), action: .favorite(.alert(.dismiss))))) {
      $0.episodes[id: UUID(0)]?.alert = nil
      $0.episodes[id: UUID(0)]?.isFavorite = false
    }
  }
}
