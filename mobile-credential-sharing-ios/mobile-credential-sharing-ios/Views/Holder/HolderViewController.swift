import CredentialSharingUI
import Logging
import SharingLogging
import UIKit

class HolderViewController: UITableViewController {
    static let cellIdentifier = "MockCredentialCell"

    private let analyticsService: AnalyticsService = AnalyticsServiceProvider.shared
    private let credentials = MockCredential.allMocks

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
