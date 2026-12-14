import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("SharingWalkthrough Tests")
struct SharingWalkthroughTests {
    private typealias Helpers = WalkthroughTestHelpers

    private let recorder = WalkthroughCallbackRecorder()

    private func makeSUT() -> UIViewController {
        SharingWalkthrough.makeViewController(
            onComplete: { [recorder] in recorder.completeCount += 1 },
            onExit: { [recorder] in recorder.exitCount += 1 }
        )
    }

    private func makeHostedSUT() throws -> (walkthrough: WalkthroughViewController, window: UIWindow) {
        let navigation = try #require(makeSUT() as? UINavigationController)
        let walkthrough = try #require(navigation.viewControllers.first as? WalkthroughViewController)
        let window = UIWindow()
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        walkthrough.loadViewIfNeeded()
        return (walkthrough, window)
    }

    private func texts(_ walkthrough: WalkthroughViewController) -> [String] {
        walkthrough.viewControllers?.first.map { page in
            page.loadViewIfNeeded()
            return Helpers.allLabelTexts(in: page.view)
        } ?? []
    }

    private func actionButton(_ walkthrough: WalkthroughViewController) -> UIButton? {
        walkthrough.viewControllers?.first.flatMap { page in
            page.loadViewIfNeeded()
            return Helpers.button(Helpers.actionButtonIdentifier, in: page.view)
        }
    }

    // MARK: - Presentation

    @Test("Returns a navigation controller whose root is the walkthrough")
    func returnsNavigationController() throws {
        let navigation = try #require(makeSUT() as? UINavigationController)
        #expect(navigation.viewControllers.first is WalkthroughViewController)
    }

    @Test("Is presented as a large sheet that cannot be dismissed by swiping down")
    func sheetConfiguration() throws {
        let navigation = try #require(makeSUT() as? UINavigationController)

        #expect(navigation.modalPresentationStyle == .pageSheet)
        #expect(navigation.isModalInPresentation)
        #expect(navigation.sheetPresentationController?.detents == [.large()])
    }

    // MARK: - Content

    @Test("Opens on the first of three educational pages")
    func opensOnFirstPage() throws {
        let (walkthrough, window) = try makeHostedSUT()
        withExtendedLifetime(window) {
            #expect(texts(walkthrough).contains("1 of 3"))
            #expect(texts(walkthrough).contains("Share your licence, do not show it"))
        }
    }

    @Test("Shows the default Close and Next controls")
    func defaultControls() throws {
        let (walkthrough, window) = try makeHostedSUT()
        withExtendedLifetime(window) {
            #expect(walkthrough.navigationItem.rightBarButtonItem?.title == "Close")
            #expect(Helpers.buttonTitle(actionButton(walkthrough)) == "Next")
        }
    }

    // MARK: - Host callbacks

    @Test("Close reports onExit to the host once and never onComplete")
    func closeReportsExit() throws {
        let (walkthrough, window) = try makeHostedSUT()
        withExtendedLifetime(window) {
            Helpers.tap(walkthrough.navigationItem.rightBarButtonItem)
            Helpers.tap(walkthrough.navigationItem.rightBarButtonItem)

            #expect(recorder.exitCount == 1)
            #expect(recorder.completeCount == 0)
        }
    }

    @Test("Done on the last page reports onComplete to the host")
    func doneReportsComplete() async throws {
        let (walkthrough, window) = try makeHostedSUT()
        for _ in 1...2 {
            actionButton(walkthrough)?.sendActions(for: .touchUpInside)
            _ = await Helpers.waitUntil { actionButton(walkthrough)?.isEnabled == true }
        }

        #expect(Helpers.buttonTitle(actionButton(walkthrough)) == "Done")
        actionButton(walkthrough)?.sendActions(for: .touchUpInside)

        #expect(recorder.completeCount == 1)
        #expect(recorder.exitCount == 0)
        withExtendedLifetime(window) {}
    }
}
