import DesignSystem
import UIKit

/// Pages through the steps, owning Back, Close and the Next/final button.
@MainActor
final class WalkthroughViewController: UIPageViewController {
    private var stepViewControllers: [UIViewController] = []
    private var buttonStates: [EnableState] = []
    private let exitButtonTitle: String
    private let onExit: () -> Void

    private var currentIndex = 0
    private var isTransitioning = false

    private lazy var backButton: UIBarButtonItem = {
        let item = UIBarButtonItem(
            title: nil,
            image: UIImage(systemName: "chevron.backward"),
            primaryAction: UIAction { [weak self] _ in self?.goToStep(offsetBy: -1) },
            menu: nil
        )
        item.accessibilityLabel = GDSLocalisedString(stringKey: "walkthroughBack", bundle: .module).value
        item.accessibilityIdentifier = "walkthrough-back-button"
        return item
    }()

    private lazy var closeButton = UIBarButtonItem(
        title: exitButtonTitle,
        primaryAction: UIAction { [weak self] _ in self?.exit() }
    )

    init(
        steps: [WalkthroughStep],
        finalButtonTitle: String = GDSLocalisedString(stringKey: "walkthroughDone", bundle: .module).value,
        exitButtonTitle: String = GDSLocalisedString(stringKey: "close", bundle: .module).value,
        onComplete: @escaping () -> Void,
        onExit: @escaping () -> Void
    ) {
        precondition(!steps.isEmpty, "Walkthrough requires at least one step")
        self.exitButtonTitle = exitButtonTitle
        self.onExit = onExit
        super.init(
            transitionStyle: .scroll,
            navigationOrientation: .horizontal,
            options: [.interPageSpacing: 0]
        )

        // After super.init so the button actions can capture self.
        for (index, step) in steps.enumerated() {
            let isLast = index == steps.count - 1
            let button = GDSButtonViewModel(
                title: isLast
                    ? finalButtonTitle
                    : GDSLocalisedString(stringKey: "walkthroughNext", bundle: .module).value,
                style: .primary,
                buttonAction: .action { [weak self] in
                    if isLast {
                        onComplete()
                    } else {
                        self?.goToStep(offsetBy: 1)
                    }
                },
                accessibilityIdentifier: "walkthrough-action-button",
                enableState: true,
                verticalPadding: .vertical(DesignSystem.Spacing.default),
                horizontalPadding: .horizontal(DesignSystem.Spacing.default)
            )
            if let state = button.enableState {
                buttonStates.append(state)
            }

            let indicator = GDSTextViewModel(
                title: GDSLocalisedString(
                    stringLiteral: NSLocalizedString(
                        key: "walkthroughStepIndicator",
                        index + 1,
                        steps.count,
                        bundle: .module
                    )
                ),
                titleFont: DesignSystem.Font.Base.bodySemiBold,
                textColor: DesignSystem.Color.Text.secondary,
                alignment: .natural,
                accessibilityIdentifier: "walkthrough-step-indicator",
                verticalPadding: .vertical(DesignSystem.Spacing.default)
            )
            stepViewControllers.append(step.makeViewController(WalkthroughStepContext(stepIndicator: indicator, footer: [button])))
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        dataSource = self
        delegate = self
        isModalInPresentation = true

        navigationItem.rightBarButtonItem = closeButton
        setViewControllers([stepViewControllers[0]], direction: .forward, animated: false)
        updateControls()
    }

    private func beginTransition() {
        isTransitioning = true
        updateControls()
    }

    /// Syncs to the visible step and re-enables the controls.
    private func endTransition() {
        if let visible = viewControllers?.first, let index = stepViewControllers.firstIndex(of: visible) {
            currentIndex = index
        }
        isTransitioning = false
        updateControls()
    }

    private func updateControls() {
        for state in buttonStates {
            state.isEnabled = !isTransitioning
        }

        backButton.isEnabled = !isTransitioning
        let leftItem = currentIndex > 0 ? backButton : nil
        // Reassign only on change so the Back button stays
        if navigationItem.leftBarButtonItem !== leftItem {
            navigationItem.leftBarButtonItem = leftItem
        }
    }

    private func goToStep(offsetBy delta: Int) {
        // Ignore repeat taps mid-transition.
        guard !isTransitioning else { return }
        let target = currentIndex + delta
        guard stepViewControllers.indices.contains(target) else { return }
        let direction: UIPageViewController.NavigationDirection = delta > 0 ? .forward : .reverse
        beginTransition()
        // Touches mid-animation halt the scroll and desync the pager, so block them.
        view.isUserInteractionEnabled = false
        setViewControllers([stepViewControllers[target]], direction: direction, animated: true) { [weak self] finished in
            guard let self else { return }
            if !finished {
                // Interrupted: snap to the target so the screen matches the pager's state.
                self.setViewControllers([self.stepViewControllers[target]], direction: direction, animated: false)
            }
            self.view.isUserInteractionEnabled = true
            self.endTransition()
        }
    }

    private func exit() {
        onExit()
    }
}

// MARK: - UIPageViewControllerDataSource

extension WalkthroughViewController: UIPageViewControllerDataSource {
    func pageViewController(_: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let index = stepViewControllers.firstIndex(of: viewController), index > 0 else { return nil }
        return stepViewControllers[index - 1]
    }

    func pageViewController(_: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let index = stepViewControllers.firstIndex(of: viewController), index < stepViewControllers.count - 1 else { return nil }
        return stepViewControllers[index + 1]
    }
}

// MARK: - UIPageViewControllerDelegate

extension WalkthroughViewController: UIPageViewControllerDelegate {
    func pageViewController(_: UIPageViewController, willTransitionTo _: [UIViewController]) {
        beginTransition()
    }

    func pageViewController(
        _: UIPageViewController,
        didFinishAnimating _: Bool,
        previousViewControllers _: [UIViewController],
        transitionCompleted _: Bool
    ) {
        endTransition()
    }
}
