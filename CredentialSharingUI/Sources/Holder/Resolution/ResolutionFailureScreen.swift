#if DEBUG
import CredentialSharingTestFixtures
import SharingOrchestration
import SwiftUI

/// Every `ResolutionFailureViewController` screen, built with mock dependencies.
///
/// Shared by SwiftUI previews and snapshot tests so both render the same screens.
enum ResolutionFailureScreen: String, CaseIterable {
    case genericError
    case readerAuthError
    case bluetoothOffError
    case unfulfillableRequest
    case bluetoothConnectionError

    @MainActor
    func make(
        orchestrator: HolderOrchestratorProtocol = MockHolderOrchestrator()
    ) -> ResolutionFailureViewController {
        ResolutionFailureViewController(viewModel: viewModel(orchestrator: orchestrator))
    }

    @MainActor
    private func viewModel(orchestrator: HolderOrchestratorProtocol) -> ResolutionFailureViewModel {
        switch self {
        case .genericError:
            return .genericError(errorDescription: "", orchestrator: orchestrator)
        case .readerAuthError:
            return .readerAuthError(errorDescription: "", orchestrator: orchestrator)
        case .bluetoothOffError:
            return .bluetoothOffError(errorDescription: "", orchestrator: orchestrator)
        case .unfulfillableRequest:
            return .unfulfillableRequest(errorDescription: "", orchestrator: orchestrator)
        case .bluetoothConnectionError:
            return .bluetoothConnectionError(errorDescription: "", orchestrator: orchestrator)
        }
    }
}

@available(iOS 17, *)
#Preview {
    ResolutionFailureScreen.bluetoothConnectionError.make()
}
#endif
