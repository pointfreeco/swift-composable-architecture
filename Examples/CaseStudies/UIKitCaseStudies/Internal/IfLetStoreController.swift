import ComposableArchitecture
import UIKit

final class IfLetStoreController<State, Action>: UIViewController {
  private let store: () -> Store<State, Action>?
  private let ifDestination: (Store<State, Action>) -> UIViewController
  private let elseDestination: () -> UIViewController

  private var viewController = UIViewController() {
    willSet {
      viewController.willMove(toParent: nil)
      viewController.view.removeFromSuperview()
      viewController.removeFromParent()
      addChild(newValue)
      view.addSubview(newValue.view)
      newValue.didMove(toParent: self)
    }
  }

  init(
    _ store: @escaping () -> Store<State, Action>?,
    then ifDestination: @escaping (Store<State, Action>) -> UIViewController,
    else elseDestination: @escaping () -> UIViewController
  ) {
    self.store = store
    self.ifDestination = ifDestination
    self.elseDestination = elseDestination
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()

    observe { [weak self] in
      guard let self else { return }
      if let store = store() {
        viewController = ifDestination(store)
      } else {
        viewController = elseDestination()
      }
    }
  }
}
