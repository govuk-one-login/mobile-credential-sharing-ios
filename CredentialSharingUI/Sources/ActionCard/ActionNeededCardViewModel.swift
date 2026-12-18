import DesignSystem
import UIKit

/// GDS card content for the Bluetooth permission prompt.
@MainActor
struct ActionNeededCardViewModel {
    private static let contentInset = DesignSystem.Spacing.default
    /// 12pt (no matching Spacing token) between the header band and the body text.
    private static let headerToBodySpacing: CGFloat = 12

    /// The card to render.
    let card: GDSCardViewModel

    init(onTap: @escaping () -> Void) {
        let header = ActionNeededCardHeaderViewModel(
            title: GDSLocalisedString(stringKey: "actionNeededCardTitle", bundle: .module),
            accessibilityIdentifier: "action-needed-card-title"
        )

        let message = GDSTextViewModel(
            title: GDSLocalisedString(stringKey: "actionNeededCardBluetoothPermissionMessage", bundle: .module),
            accessibilityIdentifier: "action-needed-card-message",
            verticalPadding: .top(Self.headerToBodySpacing),
            horizontalPadding: .horizontal(Self.contentInset)
        )

        let button = GDSButtonViewModel(
            title: GDSLocalisedString(stringKey: "getReadyToShareAllowBluetoothButton", bundle: .module).value,
            style: .secondaryLeading.adjusting(
                contentInsets: NSDirectionalEdgeInsets(
                    top: DesignSystem.Spacing.small,
                    leading: 0,
                    bottom: DesignSystem.Spacing.default,
                    trailing: 0
                )
            ),
            buttonAction: .action(onTap),
            accessibilityIdentifier: "action-needed-card-button",
            // Plus the button's own 8pt top inset gives 16pt from the body text,
            // matching the 16pt between the button and the bottom of the card.
            verticalPadding: .top(DesignSystem.Spacing.small),
            horizontalPadding: .horizontal(Self.contentInset)
        )

        self.card = GDSCardViewModel(
            backgroundColour: DesignSystem.Color.Backgrounds.card,
            borderStyle: BorderStyle(width: 1, color: DesignSystem.Color.Base.grey3),
            cornerRadius: DesignSystem.CornerRadius.default,
            accessibilityIdentifier: "action-needed-card",
            verticalPadding: .vertical(.zero),
            horizontalPadding: .horizontal(.zero)
        ) {
            header
            message
            button
        }
    }
}
