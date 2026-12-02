import CredentialSharingTestFixtures
import DesignSystem
import SharingOrchestration
import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("DetailsShared Screen Tests")
struct DetailsSharedViewModelTests {
    let mockOrchestrator = MockHolderOrchestrator()
    let mockAnalyticsService = MockSharingAnalyticsService()

    private func makeSUT() -> ResolutionViewController {
        ResolutionViewController(
            presentation: .init(result: .detailsShared),
            orchestrator: mockOrchestrator,
            analyticsService: mockAnalyticsService
        )
    }

    @Test("View loads without crashing")
    func viewLoads() {
        let sut = makeSUT()
        _ = sut.view
        #expect(sut.view != nil)
    }

    @Test("View model is a DetailsSharedViewModel with a configured screen style")
    func usesExpectedViewModel() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        // Body/footer composition (below) confirms the screen layout.
        #expect(viewModel.body.isEmpty == false)
    }

    @Test("Body contains a grouped success icon and title, and two separate body sentences")
    func bodyComposition() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)

        #expect(viewModel.body.count == 3)

        let group = try #require(viewModel.body[0] as? SuccessIconTitleViewModel)
        #expect(group.accessibilityIdentifier == "details-shared-icon-title")
        #expect(group.accessibilityTraits == .header)
        #expect(group.icon.accessibilityIdentifier == "details-shared-tick-icon")
        #expect(group.title.accessibilityIdentifier == "details-shared-title")
        #expect(group.title.accessibilityTraits == .header)

        // Each sentence is its own text view, so VoiceOver reads them separately.
        let body1 = try #require(viewModel.body[1] as? GDSTextViewModel)
        #expect(body1.accessibilityIdentifier == "details-shared-body-1")
        let body2 = try #require(viewModel.body[2] as? GDSTextViewModel)
        #expect(body2.accessibilityIdentifier == "details-shared-body-2")
    }

    @Test("Icon and title are grouped with the 'Success' prefix and the Details shared title")
    func iconAndTitleUseExpectedCopy() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        let group = try #require(viewModel.body[0] as? SuccessIconTitleViewModel)

        // VoiceOver behaviour of the component is covered by SuccessIconTitleViewTests.
        #expect(group.accessibilityPrefix.stringKey == "successIconLabel")
        #expect(group.accessibilityTitle.stringKey == "detailsSharedTitle")
    }

    @Test("Movable footer contains the single pinned primary 'Go back to documents' button")
    func movableFooterComposition() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)

        // Button stays pinned in the movable footer (non-scrolling).
        #expect(viewModel.movableFooter.count == 1)
        #expect(viewModel.footer.isEmpty)

        let button = try #require(viewModel.movableFooter[0] as? GDSButtonViewModel)
        #expect(button.accessibilityIdentifier == "details-shared-go-back-button")
        // Uses the design system primary style unchanged (capsule corners by
        // default) — no custom corner values are applied.
        #expect(button.style.cornerStyle == GDSButtonStyle.primary.cornerStyle)
        #expect(button.style.cornerRadius == GDSButtonStyle.primary.cornerRadius)
        #expect(button.style.backgroundColor == GDSButtonStyle.primary.backgroundColor)
    }

    @Test("No Cancel bar button is shown on this screen")
    func noCancelBarButton() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        #expect(viewModel.rightBarButtonTitle == nil)
        // The back button is also hidden on this terminal screen.
        #expect(viewModel.backButtonIsHidden == true)
        #expect(viewModel.backButtonTitle == nil)
    }

    @Test("'Go back to documents' button finishes the journey via the orchestrator")
    func goBackButtonTriggersFinish() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        let button = try #require(viewModel.movableFooter[0] as? GDSButtonViewModel)

        #expect(mockOrchestrator.userDidFinishCalled == false)

        // When — invoke the button action
        if case .action(let action) = button.buttonAction {
            action()
        } else {
            Issue.record("Expected a synchronous button action")
        }

        // Then — the journey is dismissed (not a session cancel, which no-ops in
        // the terminal success state).
        #expect(mockOrchestrator.userDidFinishCalled == true)
        #expect(mockOrchestrator.cancelPresentationCalled == false)
    }

    @Test("didDismiss is not configured — the screen cannot be swipe/cancel dismissed")
    func didDismissIsNil() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        #expect(viewModel.didDismiss == nil)
    }

    @Test("didAppear dispatches a screenView event for the Details Shared screen")
    func didAppearDispatchesScreenView() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)

        // Nothing tracked until the screen appears.
        #expect(mockAnalyticsService.trackedScreens.isEmpty)

        // When — invoke the didAppear action.
        if case .action(let action) = viewModel.didAppear {
            action()
        } else {
            Issue.record("Expected a synchronous didAppear action")
        }

        // Then — the Details Shared screen is tracked. The mapping of this
        // screen to its firebase ID / taxonomy parameters is covered by the
        // app-side GDSSharingAnalyticsAdapter, not this SDK-level mock.
        #expect(mockAnalyticsService.trackedScreens == [.detailsShared])
    }

    @Test("'Go back to documents' button dispatches a navigation button event")
    func goBackButtonDispatchesButtonEvent() throws {
        let sut = makeSUT()
        let viewModel = try #require(sut.viewModel as? DetailsSharedViewModel)
        let button = try #require(viewModel.movableFooter[0] as? GDSButtonViewModel)

        #expect(mockAnalyticsService.trackedEvents.isEmpty)

        // When — invoke the button action.
        if case .action(let action) = button.buttonAction {
            action()
        } else {
            Issue.record("Expected a synchronous button action")
        }

        // Then — the go-back button event is tracked.
        #expect(mockAnalyticsService.trackedEvents == [.goBackToDocumentsButton])
    }
}
