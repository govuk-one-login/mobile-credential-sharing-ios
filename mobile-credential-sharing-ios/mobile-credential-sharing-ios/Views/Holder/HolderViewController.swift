import CredentialSharingUI
import Logging
import SharingLogging
import UIKit

class HolderViewController: UITableViewController {
    static let cellIdentifier = "MockCredentialCell"

    private let analyticsService: AnalyticsService = AnalyticsServiceProvider.shared
    private let credentials = MockCredential.allMocks
    private let actionNeededCard = ActionNeededCard()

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
        // MARK: Temporary action needed card displayed on first screen
        actionNeededCard.delegate = self
        tableView.estimatedSectionFooterHeight = 100
        tableView.sectionFooterHeight = UITableView.automaticDimension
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
    
    // MARK: Temporary action needed card displayed on first screen
    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        actionNeededCard
    }
}

// TODO: DCMAW-00000 - Temporary - remove during Action Card tickets
extension HolderViewController: ActionNeededCardDelegate {
    func actionNeededCard(_ card: ActionNeededCard, didChangeVisibility isVisible: Bool) {
        Logger.log("Action Needed card visible: \(isVisible)")
        tableView.performBatchUpdates(nil) // re-measures the footer
    }

    func actionNeededCardDidTap(_ card: ActionNeededCard) {
        Logger.log("Action Needed card tapped")
    }
}
