import SnapshotTesting
import Testing
import UIKit

/// Shared configuration for snapshot tests in `CredentialSharingUITests`.
///
/// Reference images are stored in `Tests/Snapshots`, mirroring the folder structure of
/// `CredentialSharingUI/Sources` (e.g. `Snapshots/Holder/Readiness/...`).
enum SnapshotSupport {
    /// Appearance variants every screen is snapshotted in. All use an iPhone 17 (iOS 26).
    enum Variant: String, CaseIterable, CustomTestStringConvertible {
        case light
        case dark
        case landscape
        case largeText

        var testDescription: String { rawValue }

        /// Variants where content is expected to scroll, so the bottom of the screen is
        /// snapshotted as well as the top.
        var capturesScrolledViewport: Bool {
            self == .landscape || self == .largeText
        }

        /// Variants to snapshot for the process language. English covers every variant; Welsh only
        /// needs the default (light, portrait, standard text) since it exists to check string copy.
        static var applicable: [Variant] {
            Language.current == .welsh ? [.light] : allCases
        }

        var config: ViewImageConfig {
            switch self {
            case .light:
                return Self.portrait()
            case .dark:
                return Self.portrait(style: .dark)
            case .landscape:
                return ViewImageConfig(
                    safeArea: UIEdgeInsets(top: 0, left: 62, bottom: 21, right: 62),
                    size: CGSize(width: 874, height: 402),
                    traits: Self.traits(verticalSizeClass: .compact)
                )
            case .largeText:
                return Self.portrait(contentSize: .accessibilityExtraExtraExtraLarge)
            }
        }

        /// iPhone 17: 402 x 874 pt @3x.
        private static func portrait(
            style: UIUserInterfaceStyle = .light,
            contentSize: UIContentSizeCategory = .large
        ) -> ViewImageConfig {
            ViewImageConfig(
                safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0),
                size: CGSize(width: 402, height: 874),
                traits: traits(style: style, contentSize: contentSize)
            )
        }

        private static func traits(
            style: UIUserInterfaceStyle = .light,
            contentSize: UIContentSizeCategory = .large,
            verticalSizeClass: UIUserInterfaceSizeClass = .regular
        ) -> UITraitCollection {
            UITraitCollection(traitsFrom: [
                UITraitCollection(displayScale: 3),
                UITraitCollection(userInterfaceIdiom: .phone),
                UITraitCollection(userInterfaceStyle: style),
                UITraitCollection(horizontalSizeClass: .compact),
                UITraitCollection(verticalSizeClass: verticalSizeClass),
                UITraitCollection(preferredContentSizeCategory: contentSize)
            ])
        }
    }

    static let precision: Float = 1
    static let perceptualPrecision: Float = 1

    /// Language the test process was launched with. Localised strings are resolved once per
    /// process, so Welsh is exercised by launching the tests with `-testLanguage cy`.
    enum Language: String {
        case english = "en"
        case welsh = "cy"

        static var current: Language? {
            guard let code = Locale.preferredLanguages.first?.prefix(2) else { return nil }
            return Language(rawValue: String(code))
        }
    }

    /// Asserts a view controller against an iPhone 17 reference image stored in
    /// `Tests/Snapshots/<sourceFolder>`, suffixed with the variant and active language.
    ///
    /// `assertSnapshot` can't redirect where images are stored, so this wraps `verifySnapshot`.
    @MainActor
    static func assertScreenSnapshot(
        of viewController: UIViewController,
        named name: String,
        variant: Variant,
        mirroring sourceFolder: String,
        testName: String = #function,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) {
        guard let language = Language.current else {
            Issue.record("Snapshots are only recorded for English and Welsh")
            return
        }

        func verify(suffix: String) {
            let failure = verifySnapshot(
                of: viewController,
                as: .image(
                    on: variant.config,
                    precision: precision,
                    perceptualPrecision: perceptualPrecision
                ),
                named: "\(name)-\(suffix)-\(language.rawValue)",
                snapshotDirectory: directory(mirroring: sourceFolder),
                fileID: fileID,
                file: filePath,
                testName: testName,
                line: line,
                column: column
            )

            if let failure {
                Issue.record(
                    Comment(rawValue: failure),
                    sourceLocation: SourceLocation(
                        fileID: "\(fileID)",
                        filePath: "\(filePath)",
                        line: Int(line),
                        column: Int(column)
                    )
                )
            }
        }

        // The viewport as the user first sees it.
        verify(suffix: variant.rawValue)

        // Where content scrolls (e.g. the movable footer moves into the scroll view at large
        // text sizes and in landscape), also capture the viewport scrolled to the bottom.
        // The view keeps its real size so the layout matches what a user sees.
        if variant.capturesScrolledViewport, scrollToBottom(of: viewController) {
            verify(suffix: "\(variant.rawValue)-scrolled")
        }
    }

    /// Scrolls the first scroll view found to its maximum offset.
    /// - Returns: `false` when there's nothing to scroll (the content already fits), in which
    ///   case a second snapshot would duplicate the first.
    ///
    /// The first snapshot has already hosted and laid out the view, so `contentSize` is known.
    @MainActor
    private static func scrollToBottom(of viewController: UIViewController) -> Bool {
        guard let scrollView = firstScrollView(in: viewController.view) else { return false }

        let maxOffsetY = scrollView.contentSize.height
            + scrollView.adjustedContentInset.bottom
            - scrollView.bounds.height
        guard maxOffsetY > 0 else { return false }

        scrollView.contentOffset = CGPoint(x: 0, y: maxOffsetY)
        return true
    }

    private static func firstScrollView(in view: UIView) -> UIScrollView? {
        if let scrollView = view as? UIScrollView { return scrollView }
        for subview in view.subviews {
            if let match = firstScrollView(in: subview) { return match }
        }
        return nil
    }

    /// Folder holding reference images, mirroring `CredentialSharingUI/Sources`.
    private static func directory(mirroring sourceFolder: String, filePath: StaticString = #filePath) -> String {
        URL(fileURLWithPath: "\(filePath)", isDirectory: false)
            .deletingLastPathComponent()
            .appendingPathComponent("Snapshots", isDirectory: true)
            .appendingPathComponent(sourceFolder, isDirectory: true)
            .path
    }
}
