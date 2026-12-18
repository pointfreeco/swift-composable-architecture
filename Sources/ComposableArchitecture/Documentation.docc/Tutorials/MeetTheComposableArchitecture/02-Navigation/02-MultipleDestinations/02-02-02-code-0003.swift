extension ContactsFeature {
  @Reducer
  enum Destination {
    case addContact(AddContactFeature)
    @ReducerCaseIgnored case alert(AlertState<ContactsFeature.Action.Alert>)

    @CasePathable
    enum Action {
      case addContact(AddContactFeature.Action)
      case alert(ContactsFeature.Action.Alert)
    }
  }
}

extension ContactsFeature.Destination.State: Equatable {}
