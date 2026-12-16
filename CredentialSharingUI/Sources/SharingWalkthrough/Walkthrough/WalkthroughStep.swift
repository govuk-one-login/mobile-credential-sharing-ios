import DesignSystem
import UIKit

/// What the walkthrough gives each step to place in its screen.
@MainActor
struct WalkthroughStepContext {
    /// The localised step indicator, for example "1 of 3".
    let stepIndicator: GDSTextViewModel
    /// The Next or final button, owned by the walkthrough.
    let footer: [any ContentViewModel]
}

/// One step, built from the context the walkthrough supplies.
@MainActor
struct WalkthroughStep {
    let makeViewController: (WalkthroughStepContext) -> UIViewController

    static func step(imageName: String, imageDescriptionKey: String, titleKey: String, textKey: String) -> WalkthroughStep {
        WalkthroughStep { context in
            GDSScreen(
                viewModel: WalkthroughStepViewModel(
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
