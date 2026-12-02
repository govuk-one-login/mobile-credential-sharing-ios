import CredentialSharingTestFixtures
import SharingOrchestration
import SharingPrerequisiteGate
import Testing
import UIKit

@testable import CredentialSharingUI

/// Snapshot tests for `ReadinessViewController`.
///
/// Reference images are stored in `Tests/Snapshots/Holder/Readiness`, suffixed with the
/// language the process was launched with (`en` / `cy`). To run Welsh:
/// `xcodebuild test ... -testLanguage cy`.
@MainActor
@Suite("ReadinessViewController Snapshot Tests", .snapshots(record: .missing))
struct ReadinessViewControllerSnapshotTests {
    private func makeSUT(_ missingPrerequisites: [MissingPrerequisite]) -> UIViewController {
        let readiness = ReadinessViewController(
            presentation: ReadinessPresentation(
                missingPrerequisites: missingPrerequisites,
                cancelRequiresConfirmation: false
            ),
            orchestrator: MockHolderOrchestrator(),
            onCancel: {}
        )
        return UINavigationController(rootViewController: readiness)
    }

    @Test(
        "Readiness screens match their reference images",
        arguments: [
            ("getReadyToShare", MissingPrerequisite.bluetooth(.authorizationNotDetermined)),
            ("bluetoothPoweredOff", .bluetooth(.statePoweredOff)),
            ("bluetoothPermissionDenied", .bluetooth(.authorizationDenied)),
            ("bluetoothRestricted", .bluetooth(.authorizationRestricted))
        ],
        SnapshotSupport.Variant.applicable
    )
    func readinessScreen(
        screen: (name: String, prerequisite: MissingPrerequisite),
        variant: SnapshotSupport.Variant
    ) {
        SnapshotSupport.assertScreenSnapshot(
            of: makeSUT([screen.prerequisite]),
            named: screen.name,
            variant: variant,
            mirroring: "Holder/Readiness",
            testName: "ReadinessViewController"
        )
    }
}
