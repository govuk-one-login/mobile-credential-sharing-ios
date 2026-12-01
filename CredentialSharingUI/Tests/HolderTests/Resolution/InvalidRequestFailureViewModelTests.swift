import CredentialSharingTestFixtures
import SharingOrchestration
import Testing

@testable import CredentialSharingUI

@MainActor
@Suite("Invalid request ResolutionFailureViewModel Tests")
struct InvalidRequestFailureViewModelTests {
    let mockOrchestrator = MockHolderOrchestrator()
    let analyticsService = MockSharingAnalyticsService()

    // MARK: - Missing portrait

    private func makeMissingPortraitViewModel(
        errorDescription: String = "The received request did not include the portrait attribute"
    ) -> ResolutionFailureViewModel {
        .missingPortraitError(
            errorDescription: errorDescription,
            orchestrator: mockOrchestrator,
            analyticsService: analyticsService
        )
    }

    @Test("Missing portrait screen shows the 'Invalid request' title and three body paragraphs")
    func missingPortraitContent() {
        let viewModel = makeMissingPortraitViewModel()

        #expect(viewModel.title.value == "Invalid request")
        #expect(viewModel.bodyParagraphCount == 3)
    }

    @Test("Missing portrait screen has a single 'Go back to documents' button with its own identifier")
    func missingPortraitButtons() throws {
        let viewModel = makeMissingPortraitViewModel()

        #expect(viewModel.buttons.count == 1)
        let button = try #require(viewModel.buttons.first)
        #expect(button.title.forState(.normal) == "Go back to documents")
        #expect(viewModel.buttonAccessibilityIdentifiers == ["missing-portrait-go-back-button"])
    }

    @Test("Missing portrait 'Go back to documents' finishes the journey and tracks the event")
    func missingPortraitGoBackFinishesJourneyAndTracksEvent() throws {
        let viewModel = makeMissingPortraitViewModel()
        let button = try #require(viewModel.buttons.first)

        button.tap()

        #expect(mockOrchestrator.userDidFinishCalled)
        #expect(mockOrchestrator.cancelPresentationCalled == false)
        #expect(analyticsService.trackedEvents == [.goBackToDocumentsButton])
    }

    @Test("Missing portrait didAppear tracks its screen with the error description as the reason")
    func missingPortraitDidAppearTracksScreen() {
        let viewModel = makeMissingPortraitViewModel(errorDescription: "No portrait")

        viewModel.appear()

        #expect(analyticsService.trackedScreens == [.missingPortraitError])
        #expect(analyticsService.trackedErrorDescriptions == ["No portrait"])
    }

    // MARK: - Too many age attributes

    private func makeTooManyAgeAttributesViewModel(
        errorDescription: String = "The received request contained more than two age_over_NN attributes"
    ) -> ResolutionFailureViewModel {
        .tooManyAgeAttributesError(
            errorDescription: errorDescription,
            orchestrator: mockOrchestrator,
            analyticsService: analyticsService
        )
    }

    @Test("Too many age attributes screen shows the 'Invalid request' title and two body paragraphs")
    func tooManyAgeAttributesContent() {
        let viewModel = makeTooManyAgeAttributesViewModel()

        #expect(viewModel.title.value == "Invalid request")
        #expect(viewModel.bodyParagraphCount == 2)
    }

    @Test("Too many age attributes screen has a single 'Go back to documents' button with its own identifier")
    func tooManyAgeAttributesButtons() throws {
        let viewModel = makeTooManyAgeAttributesViewModel()

        #expect(viewModel.buttons.count == 1)
        let button = try #require(viewModel.buttons.first)
        #expect(button.title.forState(.normal) == "Go back to documents")
        #expect(viewModel.buttonAccessibilityIdentifiers == ["too-many-age-attributes-go-back-button"])
    }

    @Test("Too many age attributes 'Go back to documents' finishes the journey and tracks the event")
    func tooManyAgeAttributesGoBackFinishesJourneyAndTracksEvent() throws {
        let viewModel = makeTooManyAgeAttributesViewModel()
        let button = try #require(viewModel.buttons.first)

        button.tap()

        #expect(mockOrchestrator.userDidFinishCalled)
        #expect(mockOrchestrator.cancelPresentationCalled == false)
        #expect(analyticsService.trackedEvents == [.goBackToDocumentsButton])
    }

    @Test("Too many age attributes didAppear tracks its screen with the error description as the reason")
    func tooManyAgeAttributesDidAppearTracksScreen() {
        let viewModel = makeTooManyAgeAttributesViewModel(errorDescription: "Too many ages")

        viewModel.appear()

        #expect(analyticsService.trackedScreens == [.tooManyAgeAttributesError])
        #expect(analyticsService.trackedErrorDescriptions == ["Too many ages"])
    }
}
