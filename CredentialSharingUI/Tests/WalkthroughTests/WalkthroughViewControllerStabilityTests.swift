import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("WalkthroughViewController Stability And Actions Tests")
struct WalkthroughViewControllerStabilityTests {
    private typealias Helpers = WalkthroughTestHelpers

    // MARK: - AC5: Stability during transitions and cancelled swipes

    @Test("Buttons are disabled while a swipe is in progress and re-enabled when it is cancelled")
    func cancelledSwipe() throws {
        let harness = WalkthroughHarness()
        let sut = harness.sut
        let first = try #require(harness.currentPage)
        let second = try #require(sut.pageViewController(sut, viewControllerAfter: first))

        sut.pageViewController(sut, willTransitionTo: [second])
        #expect(harness.actionButton?.isEnabled == false)

        sut.pageViewController(
            sut,
            didFinishAnimating: true,
            previousViewControllers: [first],
            transitionCompleted: false
        )

        #expect(harness.actionButton?.isEnabled == true)
        #expect(harness.texts.contains("1 of 3"))
        #expect(harness.backItem == nil)
        #expect(Helpers.buttonTitle(harness.actionButton) == "Next")
    }

    @Test("Next and Back are disabled while a swipe is in progress and re-enabled when it is cancelled")
    func swipeInProgressDisablesNextAndBack() async throws {
        let harness = WalkthroughHarness()
        harness.tapAction()
        #expect(await harness.waitForSettle())
        let sut = harness.sut
        let current = try #require(harness.currentPage)
        let pending = try #require(sut.pageViewController(sut, viewControllerAfter: current))

        sut.pageViewController(sut, willTransitionTo: [pending])

        #expect(harness.actionButton?.isEnabled == false)
        #expect(harness.backItem?.isEnabled == false)

        sut.pageViewController(
            sut,
            didFinishAnimating: true,
            previousViewControllers: [current],
            transitionCompleted: false
        )

        #expect(harness.actionButton?.isEnabled == true)
        #expect(harness.backItem?.isEnabled == true)
    }

    @Test("Controls only change once the new page has settled")
    func controlsUpdateOnlyAfterSettle() throws {
        let harness = WalkthroughHarness()
        let sut = harness.sut
        let first = try #require(harness.currentPage)
        let second = try #require(sut.pageViewController(sut, viewControllerAfter: first))

        sut.pageViewController(sut, willTransitionTo: [second])

        #expect(harness.backItem == nil)
        #expect(Helpers.buttonTitle(harness.actionButton) == "Next")

        sut.setViewControllers([second], direction: .forward, animated: false)
        sut.pageViewController(
            sut,
            didFinishAnimating: true,
            previousViewControllers: [first],
            transitionCompleted: true
        )

        #expect(harness.backItem?.accessibilityLabel == "Back")
        #expect(harness.texts.contains("2 of 3"))
    }

    @Test("Controls are enabled again once a transition settles")
    func controlsEnabledAfterSettle() async {
        let harness = WalkthroughHarness()

        harness.tapAction()
        #expect(await harness.waitForSettle())

        #expect(harness.actionButton?.isEnabled == true)
        #expect(harness.backItem?.isEnabled == true)
    }

    // MARK: - AC4: Final action and single-fire exit

    @Test("Each accepted tap of the final button calls onComplete")
    func finalButtonCallsCompleteEachTime() async {
        let harness = WalkthroughHarness()
        await harness.goToLastPage()

        harness.tapAction()
        harness.tapAction()

        #expect(harness.recorder.completeCount == 2)
        #expect(harness.recorder.exitCount == 0)
    }

    @Test("A single page calls onComplete on each tap and never onExit")
    func singlePageCompletesEachTime() {
        let harness = WalkthroughHarness(stepCount: 1, titles: (final: "Finish", exit: "Skip"))

        harness.tapAction()
        harness.tapAction()

        #expect(harness.recorder.completeCount == 2)
        #expect(harness.recorder.exitCount == 0)
    }

    @Test("Next does not call onComplete")
    func nextDoesNotComplete() async {
        let harness = WalkthroughHarness()

        harness.tapAction()
        #expect(await harness.waitForSettle())

        #expect(harness.recorder.completeCount == 0)
    }

    @Test("Tapping the exit button repeatedly calls onExit once and never onComplete")
    func exitCallsOnce() {
        let harness = WalkthroughHarness(titles: (final: "Done", exit: "Skip"))

        harness.tapClose()
        harness.tapClose()
        harness.tapClose()

        #expect(harness.recorder.exitCount == 1)
        #expect(harness.recorder.completeCount == 0)
    }

    @Test("The exit button is available on every page")
    func exitOnEveryPage() async {
        let harness = WalkthroughHarness()

        for page in 1...3 {
            #expect(harness.closeItem?.title == "Close")
            if page < 3 {
                harness.tapAction()
                _ = await harness.waitForSettle()
            }
        }
    }
}
