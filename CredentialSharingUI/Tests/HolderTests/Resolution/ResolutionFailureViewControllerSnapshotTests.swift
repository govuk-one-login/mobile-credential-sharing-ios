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
    private func makeSUT(_ screen: ResolutionFailureScreen) -> UIViewController {
        UINavigationController(rootViewController: screen.make())
    }

    @Test(
        "Failure screens match their reference images",
        arguments: ResolutionFailureScreen.allCases,
        SnapshotSupport.Variant.applicable
    )
    func failureScreen(screen: ResolutionFailureScreen, variant: SnapshotSupport.Variant) {
        SnapshotSupport.assertScreenSnapshot(
            of: makeSUT(screen),
            named: screen.rawValue,
            variant: variant,
            mirroring: "Holder/Resolution",
            testName: "ResolutionFailureViewController"
        )
    }
}
