import UIKit

/// Entry point for hosts: returns the walkthrough, ready to present modally.
@MainActor
public enum SharingWalkthrough {
    public static func makeViewController(
        onComplete: @escaping @MainActor () -> Void,
        onExit: @escaping @MainActor () -> Void
    ) -> UIViewController {
        let walkthrough = WalkthroughViewController(
            steps: SharingWalkthroughConfiguration.steps,
            onComplete: onComplete,
            onExit: onExit
        )
        let navigation = UINavigationController(rootViewController: walkthrough)
        navigation.isModalInPresentation = true
        navigation.modalPresentationStyle = .pageSheet
        navigation.sheetPresentationController?.detents = [.large()]
        return navigation
    }
}
