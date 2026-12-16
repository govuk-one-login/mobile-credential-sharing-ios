import DesignSystem
import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("WalkthroughStep Tests")
struct WalkthroughStepTests {
    private typealias Helpers = WalkthroughTestHelpers

    private let expectedTitles = [
        "Share your licence, do not show it",
        "Use Bluetooth to connect securely",
        "Share details needed for the check"
    ]

    private func makeScreen(_ step: WalkthroughStep) -> GDSScreen? {
        let controller = step.makeViewController(Helpers.makeContext())
        controller.loadViewIfNeeded()
        return controller as? GDSScreen
    }

    // MARK: - Builder

    @Test("A step's builder returns a GDSScreen showing the context it was given")
    func builderUsesContext() throws {
        let step = try #require(Helpers.makeSteps(count: 1).first)
        let screen = try #require(makeScreen(step))
        let viewModel = try #require(screen.viewModel as? WalkthroughStepViewModel)

        #expect(viewModel.body.first?.accessibilityIdentifier == Helpers.indicatorIdentifier)
        #expect(viewModel.movableFooter.count == 1)
    }

    @Test("Each call to the builder creates fresh content")
    func builderCreatesFreshContent() throws {
        let step = try #require(Helpers.makeSteps(count: 1).first)
        let context = Helpers.makeContext()

        #expect(step.makeViewController(context) !== step.makeViewController(context))
    }

    // MARK: - Sample steps

    @Test("There are three educational steps")
    func sampleCount() {
        #expect(SharingWalkthroughConfiguration.steps.count == 3)
    }

    @Test("Steps appear in the designed order with their titles")
    func sampleTitlesInOrder() throws {
        let titles = try SharingWalkthroughConfiguration.steps.map { step -> String in
            let screen = try #require(makeScreen(step))
            let title = Helpers.allLabelTexts(in: screen.view)
            return try #require(title.first { expectedTitles.contains($0) })
        }
        #expect(titles == expectedTitles)
    }

    @Test("Each step shows its image from the asset catalog")
    func sampleImagesLoad() throws {
        for step in SharingWalkthroughConfiguration.steps {
            let screen = try #require(makeScreen(step))
            let imageView = try #require(
                Helpers.view(withIdentifier: "walkthrough-page-image", in: screen.view) as? UIImageView
            )
            let image = try #require(imageView.image)
            #expect(image.size.width > 0)
            #expect(image.size.height > 0)
        }
    }

    @Test("Each step shows body text")
    func sampleBodyText() throws {
        for step in SharingWalkthroughConfiguration.steps {
            let screen = try #require(makeScreen(step))
            let body = try #require(
                Helpers.view(withIdentifier: "walkthrough-page-body-1", in: screen.view) as? UILabel
            )
            #expect(body.text?.isEmpty == false)
        }
    }

    // MARK: - Localised copy

    @Test(
        "Walkthrough strings resolve to copy rather than the raw key",
        arguments: [
            "walkthroughNext",
            "walkthroughBack",
            "walkthroughDone",
            "sharingWalkthroughStep1Title",
            "sharingWalkthroughStep1Body",
            "sharingWalkthroughStep2Title",
            "sharingWalkthroughStep2Body",
            "sharingWalkthroughStep3Title",
            "sharingWalkthroughStep3Body"
        ]
    )
    func stringsResolve(key: String) {
        let value = GDSLocalisedString(stringKey: key, bundle: CredentialSharingUIResources.bundle).value
        #expect(!value.isEmpty)
        #expect(value != key)
    }

    @Test("The step indicator is filled in with the current step and the total")
    func indicatorFormat() {
        let value = NSLocalizedString(
            key: "walkthroughStepIndicator",
            2,
            4,
            bundle: CredentialSharingUIResources.bundle
        )
        #expect(value == "2 of 4")
    }
}
