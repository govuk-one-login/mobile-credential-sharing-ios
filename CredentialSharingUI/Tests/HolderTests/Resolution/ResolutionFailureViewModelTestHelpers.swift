import DesignSystem

@testable import CredentialSharingUI

extension ResolutionFailureViewModel {
    /// Body items after the leading icon-and-title element.
    var bodyParagraphCount: Int { body.count - 1 }
    var buttons: [GDSButtonViewModel] { movableFooter.compactMap { $0 as? GDSButtonViewModel } }
    var buttonTitles: [String] { buttons.map { $0.title.forState(.normal) } }
    var buttonAccessibilityIdentifiers: [String?] { buttons.map(\.accessibilityIdentifier) }

    func appear() {
        if case .action(let action)? = didAppear { action() }
    }
}

extension GDSButtonViewModel {
    func tap() {
        if case .action(let action) = buttonAction { action() }
    }
}
