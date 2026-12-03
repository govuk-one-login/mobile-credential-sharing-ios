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
    private func makeSUT(_ screen: ReadinessScreen) -> UIViewController {
        UINavigationController(rootViewController: screen.make())
    }

    @Test(
        "Readiness screens match their reference images",
        arguments: ReadinessScreen.allCases,
        SnapshotSupport.Variant.applicable
    )
    func readinessScreen(screen: ReadinessScreen, variant: SnapshotSupport.Variant) {
        SnapshotSupport.assertScreenSnapshot(
            of: makeSUT(screen),
            named: screen.rawValue,
            variant: variant,
            mirroring: "Holder/Readiness",
            testName: "ReadinessViewController"
        )
    }
}
