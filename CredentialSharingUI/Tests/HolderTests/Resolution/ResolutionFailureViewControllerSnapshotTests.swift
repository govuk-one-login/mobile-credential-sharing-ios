import CredentialSharingTestFixtures
import SharingOrchestration
import Testing
import UIKit

@testable import CredentialSharingUI

/// Snapshot tests for `ResolutionFailureViewController`.
///
/// Reference images are stored in `Tests/Snapshots/Holder/Resolution`, suffixed with the
/// variant and the language the process was launched with (`en` / `cy`). To run Welsh:
/// `xcodebuild test ... -testLanguage cy`.
@MainActor
@Suite("ResolutionFailureViewController Snapshot Tests", .snapshots(record: .missing))
struct ResolutionFailureViewControllerSnapshotTests {
    /// Every failure screen. They differ in body length (2 or 3 paragraphs) and in button
    /// layout (one primary, or a primary with a second button), which drives how the
    /// movable footer behaves at large text sizes and in landscape.
    enum Screen: String, CaseIterable, CustomTestStringConvertible {
        case genericError
        case readerAuthError
        case bluetoothOffError
        case unfulfillableRequest
        case bluetoothConnectionError

        var testDescription: String { rawValue }

        @MainActor
        func makeViewModel(orchestrator: HolderOrchestratorProtocol) -> ResolutionFailureViewModel {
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

    private func makeSUT(_ screen: Screen) -> UIViewController {
        let failure = ResolutionFailureViewController(
            viewModel: screen.makeViewModel(orchestrator: MockHolderOrchestrator())
        )
        return UINavigationController(rootViewController: failure)
    }

    @Test(
        "Failure screens match their reference images",
        arguments: Screen.allCases,
        SnapshotSupport.Variant.applicable
    )
    func failureScreen(screen: Screen, variant: SnapshotSupport.Variant) {
        SnapshotSupport.assertScreenSnapshot(
            of: makeSUT(screen),
            named: screen.rawValue,
            variant: variant,
            mirroring: "Holder/Resolution",
            testName: "ResolutionFailureViewController"
        )
    }
}
