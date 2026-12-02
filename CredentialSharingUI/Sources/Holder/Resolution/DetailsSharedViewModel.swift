import DesignSystem
import SharingLogging
import SharingOrchestration
import UIKit

// MARK: - DetailsSharedViewModel

/// View model for the terminal "Details shared" screen shown once the Holder's
/// response has been sent.
///
/// Hosted by `ResolutionViewController` (the shared terminal `GDSScreen`
/// base). Offers a single "Go back to documents" primary action. No Cancel bar
/// button is shown — `HolderContainerNavigation` treats terminal screens as
/// non-cancellable.

@MainActor
struct DetailsSharedViewModel: GDSScreenViewModel, BaseViewModel {
    let screenStyle: GDSScreenStyle = .centred
    let body: [any ContentViewModel]
    let movableFooter: [any ContentViewModel]
    let footer: [any ContentViewModel] = []
    let rightBarButtonTitle: GDSLocalisedString? = nil
    let backButtonTitle: GDSLocalisedString? = nil
    let backButtonIsHidden: Bool = true
    let didAppear: DesignSystem.Action?
    let didDismiss: DesignSystem.Action? = nil

    private let orchestrator: HolderOrchestratorProtocol
    private let analyticsService: SharingAnalyticsService?

    init(
        orchestrator: HolderOrchestratorProtocol,
        analyticsService: SharingAnalyticsService? = nil
    ) {
        self.orchestrator = orchestrator
        self.analyticsService = analyticsService

        self.body = Self.makeBody()
        self.movableFooter = [Self.makeGoBackButton(
            orchestrator: orchestrator,
            analyticsService: analyticsService
        )]
        self.didAppear = Self.makeDidAppearAction(analyticsService: analyticsService)
    }

    private static func makeBody() -> [any ContentViewModel] {
        let scaledIconFont = UIFontMetrics.default.scaledFont(
            for: .systemFont(ofSize: 64, weight: .regular)
        )
        let tickImage = UIImage(
            systemName: "checkmark.circle",
            withConfiguration: UIImage.SymbolConfiguration(font: scaledIconFont)
        ) ?? UIImage()

        let tickIcon = GDSImageViewModel(
            image: tickImage,
            imageColour: DesignSystem.Color.Icons.success,
            contentMode: .center,
            accessibilityIdentifier: "details-shared-tick-icon",
            verticalPadding: .vertical(0),
            horizontalPadding: .horizontal(0)
        )

        let titleText = GDSLocalisedString(stringKey: "detailsSharedTitle", bundle: .module)
        let title = GDSTextViewModel(
            title: titleText,
            titleFont: DesignSystem.Font.Base.largeTitleBold,
            alignment: .center,
            accessibilityTraits: .header,
            accessibilityIdentifier: "details-shared-title",
            verticalPadding: .vertical(0)
        )

        // Icon and title are one VoiceOver element: "Success: Details shared".
        let iconAndTitle = SuccessIconTitleViewModel(
            icon: tickIcon,
            title: title,
            accessibilityPrefix: GDSLocalisedString(
                stringKey: "successIconLabel",
                bundle: .module
            ),
            accessibilityTitle: titleText,
            accessibilityIdentifier: "details-shared-icon-title",
            horizontalPadding: .horizontal(DesignSystem.Spacing.default)
        )

        let body1Text = GDSTextViewModel(
            title: GDSLocalisedString(stringKey: "detailsSharedBody1", bundle: .module),
            titleFont: DesignSystem.Font.Base.body,
            alignment: .center,
            accessibilityIdentifier: "details-shared-body-1",
            verticalPadding: .top(DesignSystem.Spacing.default)
        )

        let body2Text = GDSTextViewModel(
            title: GDSLocalisedString(stringKey: "detailsSharedBody2", bundle: .module),
            titleFont: DesignSystem.Font.Base.body,
            alignment: .center,
            accessibilityIdentifier: "details-shared-body-2",
            verticalPadding: .top(DesignSystem.Spacing.default)
        )

        return [iconAndTitle, body1Text, body2Text]
    }

    private static func makeGoBackButton(
        orchestrator: HolderOrchestratorProtocol,
        analyticsService: SharingAnalyticsService?
    ) -> GDSButtonViewModel {
        GDSButtonViewModel(
            title: GDSLocalisedString(stringKey: "goBackToDocumentsButton", bundle: .module).value,
            style: .primary,
            buttonAction: .action {
            analyticsService?.trackEvent(.goBackToDocumentsButton)
            Logger.log("Details Shared: Go back to documents tapped")
            orchestrator.userDidFinish()
            },
            accessibilityIdentifier: "details-shared-go-back-button",
            // Horizontal padding only. The button stays pinned in the movable
            // footer; the footer's default 16pt bottom margin is tightened in
            // `ResolutionViewController` so the button doesn't look like it
            // is floating.
            horizontalPadding: .horizontal(DesignSystem.Spacing.default)
        )
    }

    private static func makeDidAppearAction(
        analyticsService: SharingAnalyticsService?
    ) -> DesignSystem.Action {
        .action {
            analyticsService?.trackScreen(.detailsShared)
            Logger.log("Details Shared screen appeared")
        }
    }
}
