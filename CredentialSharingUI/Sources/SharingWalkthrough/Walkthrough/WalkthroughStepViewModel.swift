import DesignSystem
import UIKit

/// A scrolling GDSScreen page with the walkthrough's button as its movable footer.
@MainActor
struct WalkthroughStepViewModel: GDSScreenViewModel {
    private static let goldenRatio: CGFloat = 1.618
    private static var maxImageHeight: CGFloat {
        let bounds = UIScreen.main.bounds
        return min(bounds.width, bounds.height) / goldenRatio
    }

    let screenStyle: GDSScreenStyle = .top
    let body: [any ContentViewModel]
    let movableFooter: [any ContentViewModel]
    let footer: [any ContentViewModel] = []

    init(
        image: UIImage,
        imageDescription: GDSLocalisedString,
        title: GDSLocalisedString,
        text: GDSLocalisedString,
        context: WalkthroughStepContext
    ) {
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
            accessibilityLabel: imageDescription.value,
            accessibilityIdentifier: "walkthrough-page-image",
            verticalPadding: .vertical(0),
            horizontalPadding: .horizontal(0)
        )
        // One element per paragraph so VoiceOver reads each separately.
        let textModels = text.value
            .components(separatedBy: "\n\n")
            .filter { !$0.isEmpty }
            .enumerated()
            .map { index, paragraph in
                GDSTextViewModel(
                    title: GDSLocalisedString(stringLiteral: paragraph),
                    alignment: .natural,
                    accessibilityIdentifier: "walkthrough-page-body-\(index + 1)"
                )
            }
        self.body = [context.stepIndicator, titleModel, imageModel] + textModels
        self.movableFooter = context.footer
    }
}
