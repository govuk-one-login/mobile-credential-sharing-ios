import DesignSystem
import UIKit

/// A scrolling GDSScreen page with the walkthrough's button as its movable footer.
@MainActor
struct WalkthroughPageViewModel: GDSScreenViewModel {
    private static let goldenRatio: CGFloat = 1.618
    private static var maxImageHeight: CGFloat {
        let bounds = UIScreen.main.bounds
        return min(bounds.width, bounds.height) / goldenRatio
    }

    let screenStyle: GDSScreenStyle = .top
    let body: [any ContentViewModel]
    let movableFooter: [any ContentViewModel]
    let footer: [any ContentViewModel] = []

    init(image: UIImage, title: GDSLocalisedString, text: GDSLocalisedString, context: WalkthroughPageContext) {
        let titleModel = GDSTextViewModel(
            title: title,
            titleFont: DesignSystem.Font.Base.largeTitleBold,
            alignment: .natural,
            accessibilityTraits: .header,
            accessibilityIdentifier: "walkthrough-page-title"
        )
        let imageModel = GDSImageViewModel(
            image: image,
            imageHeightConstraint: Self.maxImageHeight,
            accessibilityIdentifier: "walkthrough-page-image",
            verticalPadding: .vertical(0),
            horizontalPadding: .horizontal(DesignSystem.Spacing.default)
        )
        let textModel = GDSTextViewModel(
            title: text,
            alignment: .natural,
            accessibilityIdentifier: "walkthrough-page-body"
        )
        self.body = [context.stepIndicator, titleModel, imageModel, textModel]
        self.movableFooter = context.footer
    }
}

// Placeholder copy until Product & Design confirm the final wording.
extension WalkthroughStep {
    static let steps: [WalkthroughStep] = [
        .page(imageName: "walkthroughStep1Image", titleKey: "walkthroughStep1Title", textKey: "walkthroughStep1Body"),
        .page(imageName: "walkthroughStep2Image", titleKey: "walkthroughStep2Title", textKey: "walkthroughStep2Body"),
        .page(imageName: "walkthroughStep3Image", titleKey: "walkthroughStep3Title", textKey: "walkthroughStep3Body")
    ]

    static func page(imageName: String, titleKey: String, textKey: String) -> WalkthroughStep {
        WalkthroughStep { context in
            GDSScreen(
                viewModel: WalkthroughPageViewModel(
                    image: UIImage(named: imageName, in: .module, compatibleWith: nil) ?? UIImage(),
                    title: GDSLocalisedString(stringKey: titleKey, bundle: .module),
                    text: GDSLocalisedString(stringKey: textKey, bundle: .module),
                    context: context
                )
            )
        }
    }
}
