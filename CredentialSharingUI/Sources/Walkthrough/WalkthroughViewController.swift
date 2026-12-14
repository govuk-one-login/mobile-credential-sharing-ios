import DesignSystem
import UIKit

/// Pages through the steps, owning Back, Close and the Next/final button.
@MainActor
final class WalkthroughViewController: UIPageViewController {
    private var pages: [UIViewController] = []
    private var buttonStates: [EnableState] = []
    private let exitButtonTitle: String
    private let onExit: () -> Void

    private var currentIndex = 0
    private var hasExited = false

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
                        self?.move(by: 1)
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
                titleFont: DesignSystem.Font.Base.subheadline,
                textColor: DesignSystem.Color.Text.secondary,
                alignment: .natural,
                accessibilityIdentifier: "walkthrough-step-indicator",
                verticalPadding: .vertical(DesignSystem.Spacing.default)
            )
            pages.append(step.makePage(WalkthroughPageContext(stepIndicator: indicator, footer: [button])))
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        dataSource = self
        delegate = self
        isModalInPresentation = true

        setViewControllers([pages[0]], direction: .forward, animated: false)
        updateControls(isTransitioning: false)
    }

    private func updateControls(isTransitioning: Bool) {
        for state in buttonStates {
            state.isEnabled = !isTransitioning
        }

        if currentIndex > 0 {
            let back = UIBarButtonItem(
                title: nil,
                image: UIImage(systemName: "chevron.backward"),
                primaryAction: UIAction { [weak self] _ in self?.move(by: -1) },
                menu: nil
            )
            back.accessibilityLabel = GDSLocalisedString(stringKey: "walkthroughBack", bundle: .module).value
            back.accessibilityIdentifier = "walkthrough-back-button"
            back.isEnabled = !isTransitioning
            navigationItem.leftBarButtonItem = back
        } else {
            navigationItem.leftBarButtonItem = nil
        }

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: exitButtonTitle,
            primaryAction: UIAction { [weak self] _ in self?.exit() }
        )
    }

    private func move(by delta: Int) {
        let target = currentIndex + delta
        guard pages.indices.contains(target) else { return }
        updateControls(isTransitioning: true)
        setViewControllers(
            [pages[target]],
            direction: delta > 0 ? .forward : .reverse,
            animated: true
        ) { [weak self] _ in
            guard let self else { return }
            self.currentIndex = target
            self.updateControls(isTransitioning: false)
        }
    }

    private func exit() {
        guard !hasExited else { return }
        hasExited = true
        onExit()
    }
}

// MARK: - UIPageViewControllerDataSource

extension WalkthroughViewController: UIPageViewControllerDataSource {
    func pageViewController(_ pvc: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(of: viewController), index > 0 else { return nil }
        return pages[index - 1]
    }

    func pageViewController(_ pvc: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(of: viewController), index < pages.count - 1 else { return nil }
        return pages[index + 1]
    }
}

// MARK: - UIPageViewControllerDelegate

extension WalkthroughViewController: UIPageViewControllerDelegate {
    func pageViewController(_ pvc: UIPageViewController, willTransitionTo pendingViewControllers: [UIViewController]) {
        updateControls(isTransitioning: true)
    }

    func pageViewController(
        _ pvc: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        // A cancelled swipe (completed == false) stays on the old page.
        if completed, let visible = pvc.viewControllers?.first, let index = pages.firstIndex(of: visible) {
            currentIndex = index
        }
        updateControls(isTransitioning: false)
    }
}
