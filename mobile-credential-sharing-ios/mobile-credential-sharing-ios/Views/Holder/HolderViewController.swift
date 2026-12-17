import CredentialSharingUI
import Logging
import SharingLogging
import UIKit

class HolderViewController: UITableViewController {
    static let cellIdentifier = "MockCredentialCell"

    private let analyticsService: AnalyticsService = AnalyticsServiceProvider.shared
    private let credentials = MockCredential.allMocks
    private let actionNeededCard = ActionNeededCard()
    private let actionNeededCardFooter = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        restorationIdentifier = "HolderViewController"
        title = "Holder"
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "Walkthrough",
            primaryAction: UIAction { [weak self] _ in self?.showWalkthrough() }
        )
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Self.cellIdentifier)
        setUpActionNeededCard()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        resizeActionNeededCardFooter()
    }

    // TODO: Temporary spike host for the Action Needed card – replace with the CARD-3 integration.
    private func setUpActionNeededCard() {
        actionNeededCard.delegate = self
        actionNeededCard.translatesAutoresizingMaskIntoConstraints = false
        actionNeededCardFooter.addSubview(actionNeededCard)
        NSLayoutConstraint.activate([
            actionNeededCard.topAnchor.constraint(equalTo: actionNeededCardFooter.topAnchor),
            actionNeededCard.bottomAnchor.constraint(equalTo: actionNeededCardFooter.bottomAnchor),
            actionNeededCard.leadingAnchor.constraint(equalTo: actionNeededCardFooter.leadingAnchor),
            actionNeededCard.trailingAnchor.constraint(equalTo: actionNeededCardFooter.trailingAnchor)
        ])
        tableView.tableFooterView = actionNeededCardFooter
    }

    /// Table footer views don't self-size, so re-measure whenever the card expands or collapses.
    private func resizeActionNeededCardFooter() {
        let width = tableView.bounds.width
        guard width > 0 else { return }
        let height = actionNeededCard.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        guard actionNeededCardFooter.frame.size != CGSize(width: width, height: height) else { return }
        actionNeededCardFooter.frame.size = CGSize(width: width, height: height)
        tableView.tableFooterView = actionNeededCardFooter
    }

    private func showWalkthrough() {
        let walkthrough = SharingWalkthrough.makeViewController(
            onComplete: { [weak self] in self?.dismiss(animated: true) },
            onExit: { [weak self] in self?.dismiss(animated: true) }
        )
        present(walkthrough, animated: true)
    }

    // MARK: - UITableViewDataSource
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        credentials.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.cellIdentifier, for: indexPath)
        cell.textLabel?.text = credentials[indexPath.row].displayName
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    // MARK: - UITableViewDelegate
    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let selected = credentials[indexPath.row]
        let provider = MockCredentialProvider(
            activeCredential: selected,
            signingStrategy: selected.signingStrategy
        )
        let gdsAdapter = GDSSharingAnalyticsAdapter(analyticsService: analyticsService)
        guard let presenter = try? CredentialPresenter(
            trustedReaderCertificates: [try MockReaderAuthRootCertificate.root],
            credentialProvider: provider,
            analyticsService: gdsAdapter,
            completion: { [weak self] in
                self?.dismiss(animated: true)
            }
        ) else {
            Logger.log("Failed to create CredentialPresenter: missing trusted reader certificates")
            return
        }
        let journeyVC = presenter.viewControllerForSharingJourney()
        present(journeyVC, animated: true)
    }
}

// MARK: - ActionNeededCardDelegate
extension HolderViewController: ActionNeededCardDelegate {
    func actionNeededCard(_ card: ActionNeededCard, didChangeVisibility isVisible: Bool) {
        Logger.log("Action Needed card visible: \(isVisible)")
        view.setNeedsLayout()
    }

    func actionNeededCardDidTap(_ card: ActionNeededCard) {
        Logger.log("Action Needed card tapped")
    }
}
