import DesignSystem
import UIKit

@testable import CredentialSharingUI

/// Counts the callbacks a walkthrough reports to its host.
final class WalkthroughCallbackRecorder {
    var completeCount = 0
    var exitCount = 0
}

@MainActor
enum WalkthroughTestHelpers {
    static let actionButtonIdentifier = "walkthrough-action-button"
    static let indicatorIdentifier = "walkthrough-step-indicator"

    /// A step context like the one the walkthrough builds.
    static func makeContext(indicator: String = "1 of 3", buttonTitle: String = "Next") -> WalkthroughStepContext {
        let indicatorModel = GDSTextViewModel(
            title: GDSLocalisedString(stringLiteral: indicator),
            accessibilityIdentifier: indicatorIdentifier
        )
        let button = GDSButtonViewModel(
            title: buttonTitle,
            style: .primary,
            buttonAction: .action {},
            accessibilityIdentifier: actionButtonIdentifier,
            enableState: true
        )
        return WalkthroughStepContext(stepIndicator: indicatorModel, footer: [button])
    }

    /// Steps whose view controllers read "Title n" / "Body n".
    static func makeSteps(count: Int) -> [WalkthroughStep] {
        (1...count).map { index in
            WalkthroughStep { context in
                GDSScreen(
                    viewModel: WalkthroughStepViewModel(
                        image: UIImage(),
                        imageDescription: GDSLocalisedString(stringLiteral: "Image \(index)"),
                        title: GDSLocalisedString(stringLiteral: "Title \(index)"),
                        text: GDSLocalisedString(stringLiteral: "Body \(index)"),
                        context: context
                    )
                )
            }
        }
    }

    // MARK: View lookups

    static func allLabelTexts(in view: UIView) -> [String] {
        var texts: [String] = []
        if let label = view as? UILabel, let text = label.text { texts.append(text) }
        view.subviews.forEach { texts += allLabelTexts(in: $0) }
        return texts
    }

    static func label(_ text: String, in view: UIView) -> UILabel? {
        if let label = view as? UILabel, label.text == text { return label }
        for sub in view.subviews {
            if let found = label(text, in: sub) { return found }
        }
        return nil
    }

    static func view(withIdentifier identifier: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == identifier { return view }
        for sub in view.subviews {
            if let found = Self.view(withIdentifier: identifier, in: sub) { return found }
        }
        return nil
    }

    static func button(_ identifier: String, in view: UIView) -> UIButton? {
        Self.view(withIdentifier: identifier, in: view) as? UIButton
    }

    static func buttonTitle(_ button: UIButton?) -> String? {
        button?.configuration?.title ?? button?.title(for: .normal)
    }

    // MARK: Interaction

    /// Performs a bar button item's primary action.
    static func tap(_ item: UIBarButtonItem?) {
        item?.primaryAction?.performWithSender(item, target: nil)
    }

    /// Polls until the condition holds or the timeout passes.
    static func waitUntil(
        timeout: Duration = .seconds(3),
        _ condition: @MainActor () -> Bool
    ) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }
}

/// A walkthrough hosted in a visible window, with helpers to drive and inspect it.
@MainActor
struct WalkthroughHarness {
    let sut: WalkthroughViewController
    let recorder = WalkthroughCallbackRecorder()
    private let window = UIWindow()

    var currentPage: UIViewController? {
        sut.viewControllers?.first
    }

    var actionButton: UIButton? {
        currentPage.flatMap { page in
            page.loadViewIfNeeded()
            return WalkthroughTestHelpers.button(WalkthroughTestHelpers.actionButtonIdentifier, in: page.view)
        }
    }

    var texts: [String] {
        currentPage.map { page in
            page.loadViewIfNeeded()
            return WalkthroughTestHelpers.allLabelTexts(in: page.view)
        } ?? []
    }

    var backItem: UIBarButtonItem? { sut.navigationItem.leftBarButtonItem }
    var closeItem: UIBarButtonItem? { sut.navigationItem.rightBarButtonItem }

    init(stepCount: Int = 3, titles: (final: String, exit: String)? = nil) {
        let steps = WalkthroughTestHelpers.makeSteps(count: stepCount)
        let recorder = recorder
        if let titles {
            sut = WalkthroughViewController(
                steps: steps,
                finalButtonTitle: titles.final,
                exitButtonTitle: titles.exit,
                onComplete: { recorder.completeCount += 1 },
                onExit: { recorder.exitCount += 1 }
            )
        } else {
            sut = WalkthroughViewController(
                steps: steps,
                onComplete: { recorder.completeCount += 1 },
                onExit: { recorder.exitCount += 1 }
            )
        }
        window.rootViewController = UINavigationController(rootViewController: sut)
        window.makeKeyAndVisible()
        sut.loadViewIfNeeded()
    }

    func tapAction() {
        actionButton?.sendActions(for: .touchUpInside)
    }

    func tapBack() {
        WalkthroughTestHelpers.tap(backItem)
    }

    func tapClose() {
        WalkthroughTestHelpers.tap(closeItem)
    }

    /// Waits until the action button is enabled again.
    func waitForSettle() async -> Bool {
        await WalkthroughTestHelpers.waitUntil { actionButton?.isEnabled == true }
    }

    /// Taps Next until the last page has settled.
    func goToLastPage(stepCount: Int = 3) async {
        for _ in 1..<stepCount {
            tapAction()
            _ = await waitForSettle()
        }
    }
}
