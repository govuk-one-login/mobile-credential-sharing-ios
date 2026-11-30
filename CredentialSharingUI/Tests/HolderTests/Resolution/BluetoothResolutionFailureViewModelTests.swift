import CredentialSharingTestFixtures
import SharingOrchestration
import Testing

@testable import CredentialSharingUI

@MainActor
@Suite("Bluetooth ResolutionFailureViewModel Tests")
struct BluetoothResolutionFailureViewModelTests {
    let mockOrchestrator = MockHolderOrchestrator()
    let analyticsService = MockSharingAnalyticsService()

    private func makeBluetoothOffErrorViewModel(
        errorDescription: String = "Bluetooth was turned off during the session"
    ) -> ResolutionFailureViewModel {
        .bluetoothOffError(
            errorDescription: errorDescription,
            orchestrator: mockOrchestrator,
            analyticsService: analyticsService
        )
    }

    @Test("Bluetooth off error screen shows its title and three body paragraphs")
    func bluetoothOffErrorContent() {
        let viewModel = makeBluetoothOffErrorViewModel()

        #expect(viewModel.title.value == "Bluetooth is turned off")
        #expect(viewModel.bodyParagraphCount == 3)
    }

    @Test("Bluetooth off error screen has Continue then Cancel buttons with their own identifiers")
    func bluetoothOffErrorButtons() {
        let viewModel = makeBluetoothOffErrorViewModel()

        #expect(viewModel.buttonTitles == ["Continue", "Cancel and go back to documents"])
        #expect(viewModel.buttonAccessibilityIdentifiers == [
            "bluetooth-off-error-continue-button",
            "bluetooth-off-error-cancel-button"
        ])
    }

    @Test("Bluetooth off error Continue starts a new session and tracks the event")
    func bluetoothOffErrorContinueStartsNewSession() throws {
        let viewModel = makeBluetoothOffErrorViewModel()
        let button = try #require(viewModel.buttons.first)

        button.tap()

        #expect(mockOrchestrator.startPresentationCalled)
        #expect(mockOrchestrator.userDidFinishCalled == false)
        #expect(analyticsService.trackedEvents == [.continueButton])
    }

    @Test("Bluetooth off error Cancel finishes the journey without confirmation and tracks the event")
    func bluetoothOffErrorCancelFinishesJourney() throws {
        let viewModel = makeBluetoothOffErrorViewModel()
        let button = try #require(viewModel.buttons.last)

        button.tap()

        #expect(mockOrchestrator.userDidFinishCalled)
        #expect(mockOrchestrator.cancelPresentationCalled == false)
        #expect(mockOrchestrator.startPresentationCalled == false)
        #expect(analyticsService.trackedEvents == [.cancelAndGoBackButton])
    }

    @Test("Bluetooth off error didAppear tracks its screen with the error description as the reason")
    func bluetoothOffErrorDidAppearTracksScreenWithReason() {
        let viewModel = makeBluetoothOffErrorViewModel()

        viewModel.appear()

        #expect(analyticsService.trackedScreens == [.bluetoothOffError])
        #expect(analyticsService.trackedErrorDescriptions == ["Bluetooth was turned off during the session"])
    }

    // MARK: - Bluetooth connection error

    private func makeBluetoothConnectionErrorViewModel(
        errorDescription: String = "BLE connection dropped, or the remote device became unreachable"
    ) -> ResolutionFailureViewModel {
        .bluetoothConnectionError(
            errorDescription: errorDescription,
            orchestrator: mockOrchestrator,
            analyticsService: analyticsService
        )
    }

    @Test("Bluetooth connection error screen shows its title and three body paragraphs")
    func bluetoothConnectionErrorContent() {
        let viewModel = makeBluetoothConnectionErrorViewModel()

        #expect(viewModel.title.value == "Problem with your Bluetooth connection")
        #expect(viewModel.bodyParagraphCount == 3)
    }

    @Test("Bluetooth connection error screen has 'Try again' and 'Cancel' buttons")
    func bluetoothConnectionErrorButtons() {
        let viewModel = makeBluetoothConnectionErrorViewModel()

        #expect(viewModel.buttonTitles == [
            "Try again with a new QR code",
            "Cancel and go back to documents"
        ])
        #expect(viewModel.buttonAccessibilityIdentifiers == [
            "bluetooth-connection-error-try-again-button",
            "bluetooth-connection-error-cancel-button"
        ])
    }

    @Test("Bluetooth connection error 'Try again' restarts the journey and tracks the event")
    func bluetoothConnectionErrorTryAgainRestartsJourney() throws {
        let viewModel = makeBluetoothConnectionErrorViewModel()

        let button = try #require(viewModel.buttons.first)

        button.tap()

        #expect(mockOrchestrator.startPresentationCalled)
        #expect(mockOrchestrator.userDidFinishCalled == false)
        #expect(analyticsService.trackedEvents == [.tryAgainWithNewQRCodeButton])
    }

    @Test("Bluetooth connection error 'Cancel' finishes the journey without confirmation and tracks the event")
    func bluetoothConnectionErrorCancelFinishesJourney() throws {
        let viewModel = makeBluetoothConnectionErrorViewModel()

        let button = try #require(viewModel.buttons.last)

        button.tap()

        #expect(mockOrchestrator.userDidFinishCalled)
        #expect(mockOrchestrator.startPresentationCalled == false)
        #expect(mockOrchestrator.cancelPresentationCalled == false)
        #expect(analyticsService.trackedEvents == [.cancelAndGoBackButton])
    }

    @Test("Bluetooth connection error didAppear tracks its screen with the error description as the reason")
    func bluetoothConnectionErrorDidAppearTracksScreenWithReason() {
        let viewModel = makeBluetoothConnectionErrorViewModel()

        viewModel.appear()

        #expect(analyticsService.trackedScreens == [.bluetoothConnectionError])
        #expect(analyticsService.trackedErrorDescriptions == [
            "BLE connection dropped, or the remote device became unreachable"
        ])
    }
}
