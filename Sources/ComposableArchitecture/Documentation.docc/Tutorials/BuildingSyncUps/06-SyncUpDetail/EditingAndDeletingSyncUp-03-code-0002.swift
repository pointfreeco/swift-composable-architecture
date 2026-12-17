import ComposableArchitecture
import SwiftUI

@Reducer
struct SyncUpDetail {
  @Reducer
  enum Destination {
    @ReducerCaseIgnored case alert(AlertState<Alert>)
    case edit(SyncUpForm)

    @CasePathable
    enum Action {
      case alert(Alert)
      case edit(SyncUpForm.Action)
    }

    @CasePathable
    enum Alert {
      case confirmButtonTapped
    }
  }
  // ...
}
extension SyncUpDetail.Destination.State: Equatable {}

struct SyncUpDetailView: View {
  // ...
}
