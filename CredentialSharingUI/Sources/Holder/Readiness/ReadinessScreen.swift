#if DEBUG
import CredentialSharingTestFixtures
import SharingOrchestration
import SharingPrerequisiteGate

/// Every `ReadinessViewController` screen, built with mock dependencies.
///
/// Shared by SwiftUI previews and snapshot tests so both render the same screens.
enum ReadinessScreen: String, CaseIterable {
    case getReadyToShare
    case bluetoothPoweredOff
    case bluetoothPermissionDenied
    case bluetoothRestricted

    /// The first missing prerequisite decides which screen `ReadinessViewController` shows.
    private var missingPrerequisite: MissingPrerequisite {
        switch self {
        case .getReadyToShare: return .bluetooth(.authorizationNotDetermined)
        case .bluetoothPoweredOff: return .bluetooth(.statePoweredOff)
        case .bluetoothPermissionDenied: return .bluetooth(.authorizationDenied)
        case .bluetoothRestricted: return .bluetooth(.authorizationRestricted)
        }
    }

    @MainActor
    func make(
        orchestrator: HolderOrchestratorProtocol = MockHolderOrchestrator()
    ) -> ReadinessViewController {
        ReadinessViewController(
            presentation: ReadinessPresentation(
                missingPrerequisites: [missingPrerequisite],
                cancelRequiresConfirmation: false
            ),
            orchestrator: orchestrator,
            onCancel: {}
        )
    }
}
#endif
