import DesignSystem
import Testing
import UIKit

@testable import CredentialSharingUI

@MainActor
@Suite("WalkthroughPageViewModel Tests")
struct WalkthroughPageViewModelTests {
    private typealias Helpers = WalkthroughTestHelpers

    private func makeViewModel(context: WalkthroughPageContext = Helpers.makeContext()) -> WalkthroughPageViewModel {
        WalkthroughPageViewModel(
            image: UIImage(),
            imageDescription: GDSLocalisedString(stringLiteral: "Image description"),
            title: GDSLocalisedString(stringLiteral: "Page title"),
            text: GDSLocalisedString(stringLiteral: "Page text"),
            context: context
        )
    }

    /// Loads the screen at a realistic size so it lays out.
    private func makeSUT() -> GDSScreen {
        let sut = GDSScreen(viewModel: makeViewModel())
        sut.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        sut.view.layoutIfNeeded()
        return sut
    }

    // MARK: - Composition

    @Test("Body is the step indicator, title, image and text, in that order")
    func bodyOrder() {
        let identifiers = makeViewModel().body.map { $0.accessibilityIdentifier }
        #expect(
            identifiers == [
                "walkthrough-step-indicator",
                "walkthrough-page-title",
                "walkthrough-page-image",
                "walkthrough-page-body-1"
            ]
        )
    }

    @Test("Body copy is split into one element per paragraph")
    func bodySplitIntoParagraphs() {
        let viewModel = WalkthroughPageViewModel(
            image: UIImage(),
            imageDescription: GDSLocalisedString(stringLiteral: "Image description"),
            title: GDSLocalisedString(stringLiteral: "Page title"),
            text: GDSLocalisedString(stringLiteral: "One\n\nTwo\n\nThree"),
            context: Helpers.makeContext()
        )
        #expect(
            viewModel.body.dropFirst(3).map { $0.accessibilityIdentifier }
                == ["walkthrough-page-body-1", "walkthrough-page-body-2", "walkthrough-page-body-3"]
        )
    }

    @Test("The image is exposed to VoiceOver with its description")
    func imageAccessibilityLabel() throws {
        let sut = makeSUT()
        let image = try #require(Helpers.view(withIdentifier: "walkthrough-page-image", in: sut.view))
        #expect(image.isAccessibilityElement)
        #expect(image.accessibilityLabel == "Image description")
    }

    @Test("The title carries the header accessibility trait")
    func titleIsHeader() {
        #expect(makeViewModel().body[1].accessibilityTraits == .header)
    }

    @Test("The image is a GDS image view model")
    func imageViewModel() {
        #expect(makeViewModel().body[2] is GDSImageViewModel)
    }

    @Test("The walkthrough's button is the only movable footer item; the fixed footer is empty")
    func footerComposition() {
        let viewModel = makeViewModel()
        #expect(viewModel.footer.isEmpty)
        #expect(viewModel.movableFooter.count == 1)
        #expect(viewModel.movableFooter.first is GDSButtonViewModel)
    }

    // MARK: - Rendering

    @Test("Renders the indicator, title and text supplied")
    func rendersContent() {
        let texts = Helpers.allLabelTexts(in: makeSUT().view)
        #expect(texts.contains("1 of 3"))
        #expect(texts.contains("Page title"))
        #expect(texts.contains("Page text"))
    }

    @Test("Title label has the header trait")
    func renderedTitleTrait() throws {
        let sut = makeSUT()
        let title = try #require(Helpers.label("Page title", in: sut.view))
        #expect(title.accessibilityTraits.contains(.header))
    }

    @Test("Lays out indicator, then title, then image, then text from top to bottom")
    func verticalOrder() throws {
        let sut = makeSUT()
        func top(of view: UIView?) throws -> CGFloat {
            let view = try #require(view)
            return view.convert(view.bounds, to: sut.view).minY
        }

        let indicator = try top(of: Helpers.label("1 of 3", in: sut.view))
        let title = try top(of: Helpers.label("Page title", in: sut.view))
        let image = try top(of: Helpers.view(withIdentifier: "walkthrough-page-image", in: sut.view))
        let text = try top(of: Helpers.label("Page text", in: sut.view))

        #expect(indicator < title)
        #expect(title < image)
        #expect(image < text)
    }

    @Test("GDSScreen owns the scrolling")
    func screenHasScrollView() {
        let sut = makeSUT()
        #expect(Helpers.view(withIdentifier: "gds-screen-scrollview", in: sut.view) is UIScrollView)
    }

    @Test("The walkthrough's button is rendered in the screen")
    func rendersFooterButton() {
        let sut = makeSUT()
        let button = Helpers.button(Helpers.actionButtonIdentifier, in: sut.view)
        #expect(Helpers.buttonTitle(button) == "Next")
    }
}
