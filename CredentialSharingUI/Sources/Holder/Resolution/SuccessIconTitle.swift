import DesignSystem
import UIKit

// MARK: - SuccessIconTitleViewModel

/// The success counterpart of `GDSErrorIconTitle`: a decorative icon above a title,
/// exposed to VoiceOver as a single grouped element read as "<prefix>: <title>"
/// (e.g. "Success: Details shared" / "Llwyddiant: Manylion wedi'u rhannu").
///
/// The icon is not a separate accessibility element, so VoiceOver (including its
/// Image Descriptions feature) never describes the symbol on its own.

@MainActor
struct SuccessIconTitleViewModel: ContentViewModel {
    typealias ViewType = SuccessIconTitleView

    /// Spacing between the icon and the title.
    static let spacing = DesignSystem.Spacing.default

    let icon: GDSImageViewModel
    let title: GDSTextViewModel
    /// Localised prefix announced before the title, e.g. "Success".
    let accessibilityPrefix: GDSLocalisedString
    /// Localised title text announced after the prefix.
    let accessibilityTitle: GDSLocalisedString

    let accessibilityIdentifier: String?
    let accessibilityTraits: UIAccessibilityTraits?
    let verticalPadding: VerticalPadding?
    let horizontalPadding: HorizontalPadding?

    var accessibilityLabel: String {
        "\(accessibilityPrefix.value): \(accessibilityTitle.value)"
    }

    init(
        icon: GDSImageViewModel,
        title: GDSTextViewModel,
        accessibilityPrefix: GDSLocalisedString,
        accessibilityTitle: GDSLocalisedString,
        accessibilityIdentifier: String? = nil,
        accessibilityTraits: UIAccessibilityTraits = .header,
        verticalPadding: VerticalPadding? = .vertical(0),
        horizontalPadding: HorizontalPadding? = .horizontal(0)
    ) {
        self.icon = icon
        self.title = title
        self.accessibilityPrefix = accessibilityPrefix
        self.accessibilityTitle = accessibilityTitle
        self.accessibilityIdentifier = accessibilityIdentifier
        self.accessibilityTraits = accessibilityTraits
        self.verticalPadding = verticalPadding
        self.horizontalPadding = horizontalPadding
    }
}

// MARK: - SuccessIconTitleView

@MainActor
final class SuccessIconTitleView: UIView, ContentView {
    private let stackView: UIStackView

    init(viewModel: SuccessIconTitleViewModel) {
        let iconView = viewModel.icon.createUIView()
        let titleView = viewModel.title.createUIView()

        // The group is the single accessibility element; hide the children so the
        // icon is never read (or image-described) separately.
        iconView.isAccessibilityElement = false
        iconView.accessibilityElementsHidden = true
        iconView.accessibilityTraits = .none
        titleView.isAccessibilityElement = false

        stackView = UIStackView(arrangedSubviews: [iconView, titleView])
        super.init(frame: .zero)

        stackView.axis = .vertical
        stackView.alignment = .fill
        stackView.spacing = SuccessIconTitleViewModel.spacing
        stackView.isAccessibilityElement = true
        stackView.shouldGroupAccessibilityChildren = true
        stackView.accessibilityLabel = viewModel.accessibilityLabel
        stackView.accessibilityTraits = viewModel.accessibilityTraits ?? .header
        stackView.accessibilityIdentifier = viewModel.accessibilityIdentifier

        addSubview(stackView)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
