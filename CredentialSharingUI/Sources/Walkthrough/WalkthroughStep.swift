import DesignSystem
import UIKit

/// What the walkthrough gives each page to place in its screen.
@MainActor
struct WalkthroughPageContext {
    /// The localised step indicator, for example "1 of 3".
    let stepIndicator: GDSTextViewModel
    /// The Next or final button, owned by the walkthrough.
    let footer: [any ContentViewModel]
}

/// One page, built from the context the walkthrough supplies.
@MainActor
struct WalkthroughStep {
    static let steps: [WalkthroughStep] = [
        .page(imageName: "walkthroughStep1Image", imageDescriptionKey: "walkthroughStep1ImageDescription", titleKey: "walkthroughStep1Title", textKey: "walkthroughStep1Body"),
        .page(imageName: "walkthroughStep2Image", imageDescriptionKey: "walkthroughStep2ImageDescription", titleKey: "walkthroughStep2Title", textKey: "walkthroughStep2Body"),
        .page(imageName: "walkthroughStep3Image", imageDescriptionKey: "walkthroughStep3ImageDescription", titleKey: "walkthroughStep3Title", textKey: "walkthroughStep3Body")
    ]

    let makePage: (WalkthroughPageContext) -> UIViewController

    static func page(imageName: String, imageDescriptionKey: String, titleKey: String, textKey: String) -> WalkthroughStep {
        WalkthroughStep { context in
            GDSScreen(
                viewModel: WalkthroughPageViewModel(
                    image: UIImage(named: imageName, in: .module, compatibleWith: nil) ?? UIImage(),
                    imageDescription: GDSLocalisedString(stringKey: imageDescriptionKey, bundle: .module),
                    title: GDSLocalisedString(stringKey: titleKey, bundle: .module),
                    text: GDSLocalisedString(stringKey: textKey, bundle: .module),
                    context: context
                )
            )
        }
    }
}
