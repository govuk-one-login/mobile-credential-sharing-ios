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
    let makePage: (WalkthroughPageContext) -> UIViewController
}
