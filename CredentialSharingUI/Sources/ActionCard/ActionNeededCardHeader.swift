import DesignSystem
import UIKit

// MARK: - ActionNeededCardHeaderViewModel

/// Tinted title band for the card, as `GDSCardTitleView` has no background.
@MainActor
struct ActionNeededCardHeaderViewModel: ContentViewModel {
    typealias ViewType = ActionNeededCardHeaderView

    let title: GDSLocalisedString
    let accessibilityIdentifier: String?
    let accessibilityTraits: UIAccessibilityTraits?
    let verticalPadding: VerticalPadding?
    let horizontalPadding: HorizontalPadding?

    init(
        title: GDSLocalisedString,
        accessibilityIdentifier: String? = nil
    ) {
        self.title = title
        self.accessibilityIdentifier = accessibilityIdentifier
        self.accessibilityTraits = nil
        self.verticalPadding = .vertical(0)
        self.horizontalPadding = .horizontal(0)
    }
}

// MARK: - ActionNeededCardHeaderView

@MainActor
final class ActionNeededCardHeaderView: UIView, ContentView {
    private static let horizontalInset = DesignSystem.Spacing.default
    /// 12pt (no matching Spacing token) is roughly one line of title text.
    private static let verticalInset: CGFloat = 12

    init(viewModel: ActionNeededCardHeaderViewModel) {
        super.init(frame: .zero)

        // TODO: DCMAW-0000 dark mode color? check with design.
        backgroundColor = UIColor(
            light: DesignSystem.Color.Base.green4,
            dark: DesignSystem.Color.Base.green5
        )

        let titleView = GDSTextViewModel(
            title: viewModel.title,
            titleFont: DesignSystem.Font.Base.bodySemiBold,
            accessibilityTraits: .header,
            accessibilityIdentifier: viewModel.accessibilityIdentifier,
            verticalPadding: .vertical(0),
            horizontalPadding: .horizontal(0)
        ).createUIView()

        addSubview(titleView)
        titleView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            titleView.topAnchor.constraint(equalTo: topAnchor, constant: Self.verticalInset),
            titleView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.verticalInset),
            titleView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.horizontalInset),
            titleView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.horizontalInset)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
