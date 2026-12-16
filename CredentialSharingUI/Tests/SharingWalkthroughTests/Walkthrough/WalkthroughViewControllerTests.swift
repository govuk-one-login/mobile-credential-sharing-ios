import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("WalkthroughViewController Tests")
struct WalkthroughViewControllerTests {
    private typealias Helpers = WalkthroughTestHelpers

    // MARK: - AC1: Present with supplied steps

    @Test("Starts on the first step with its indicator")
    func startsOnFirstStep() {
        let harness = WalkthroughHarness()

        #expect(harness.texts.contains("1 of 3"))
        #expect(harness.texts.contains("Title 1"))
    }

    @Test("First page shows only Close and Next")
    func firstPageControls() {
        let harness = WalkthroughHarness()

        #expect(harness.backItem == nil)
        #expect(harness.closeItem?.title == "Close")
        #expect(Helpers.buttonTitle(harness.actionButton) == "Next")
        #expect(harness.actionButton?.isEnabled == true)
    }

    @Test("A single-step walkthrough shows 1 of 1, the final button and Close immediately")
    func singleStep() {
        let harness = WalkthroughHarness(stepCount: 1)

        #expect(harness.texts.contains("1 of 1"))
        #expect(Helpers.buttonTitle(harness.actionButton) == "Done")
        #expect(harness.closeItem?.title == "Close")
        #expect(harness.backItem == nil)
    }

    @Test("Uses the supplied final and exit titles")
    func customTitles() {
        let harness = WalkthroughHarness(stepCount: 1, titles: (final: "Finish", exit: "Skip"))

        #expect(Helpers.buttonTitle(harness.actionButton) == "Finish")
        #expect(harness.closeItem?.title == "Skip")
    }

    @Test("Pages horizontally and cannot be dismissed by swiping down")
    func presentationConfiguration() {
        let harness = WalkthroughHarness()

        #expect(harness.sut.transitionStyle == .scroll)
        #expect(harness.sut.navigationOrientation == .horizontal)
        #expect(harness.sut.isModalInPresentation)
    }

    // MARK: - AC2: Moving forwards and backwards

    @Test("Next advances one page, updating the indicator and showing Back")
    func nextAdvances() async {
        let harness = WalkthroughHarness()

        harness.tapAction()
        #expect(await harness.waitForSettle())

        #expect(harness.texts.contains("2 of 3"))
        #expect(harness.texts.contains("Title 2"))
        #expect(harness.backItem?.accessibilityLabel == "Back")
        #expect(Helpers.buttonTitle(harness.actionButton) == "Next")
    }

    @Test("Back returns to the previous page and hides Back on the first page")
    func backReturns() async {
        let harness = WalkthroughHarness()
        harness.tapAction()
        #expect(await harness.waitForSettle())

        harness.tapBack()
        #expect(await harness.waitForSettle())

        #expect(harness.texts.contains("1 of 3"))
        #expect(harness.backItem == nil)
    }

    @Test("The final page replaces Next with the final button, keeping Back and Close")
    func finalPageShowsDone() async {
        let harness = WalkthroughHarness()

        await harness.goToLastPage()

        #expect(harness.texts.contains("3 of 3"))
        #expect(Helpers.buttonTitle(harness.actionButton) == "Done")
        #expect(harness.backItem?.accessibilityLabel == "Back")
        #expect(harness.closeItem?.title == "Close")
        #expect(harness.recorder.completeCount == 0)
        #expect(harness.recorder.exitCount == 0)
    }

    // MARK: - AC2: Swiping (data source and delegate)

    @Test("The data source returns the adjacent pages and stops at both ends")
    func dataSourceNeighbours() throws {
        let harness = WalkthroughHarness()
        let sut = harness.sut
        let first = try #require(harness.currentPage)
        #expect(sut.pageViewController(sut, viewControllerBefore: first) == nil)

        let second = try #require(sut.pageViewController(sut, viewControllerAfter: first))
        #expect(sut.pageViewController(sut, viewControllerBefore: second) === first)

        let third = try #require(sut.pageViewController(sut, viewControllerAfter: second))
        #expect(sut.pageViewController(sut, viewControllerAfter: third) == nil)
    }

    @Test("The data source ignores controllers it does not own")
    func dataSourceUnknownController() {
        let harness = WalkthroughHarness()
        let stranger = UIViewController()

        #expect(harness.sut.pageViewController(harness.sut, viewControllerBefore: stranger) == nil)
        #expect(harness.sut.pageViewController(harness.sut, viewControllerAfter: stranger) == nil)
    }

    @Test("A completed swipe updates the indicator and controls")
    func completedSwipe() throws {
        let harness = WalkthroughHarness()
        let sut = harness.sut
        let first = try #require(harness.currentPage)
        let second = try #require(sut.pageViewController(sut, viewControllerAfter: first))

        sut.pageViewController(sut, willTransitionTo: [second])
        sut.setViewControllers([second], direction: .forward, animated: false)
        sut.pageViewController(
            sut,
            didFinishAnimating: true,
            previousViewControllers: [first],
            transitionCompleted: true
        )

        #expect(harness.texts.contains("2 of 3"))
        #expect(harness.backItem?.accessibilityLabel == "Back")
        #expect(harness.actionButton?.isEnabled == true)
    }

    @Test("Back is a chevron icon with a localised accessibility label")
    func backIsChevron() async throws {
        let harness = WalkthroughHarness()
        harness.tapAction()
        #expect(await harness.waitForSettle())

        let back = try #require(harness.backItem)
        let image = try #require(back.image)

        #expect(image.isSymbolImage)
        #expect(back.title == nil)
        #expect(back.accessibilityLabel == "Back")
        #expect(back.accessibilityIdentifier == "walkthrough-back-button")
    }
}
