import UIKit

/// Spike: shows logs captured by `OnDeviceLogStore` in two tabs.
/// - Analysis: step timings derived by `LogAnalyzer`.
/// - Granular: every captured log line (the default).
final class LogViewerViewController: UIViewController {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    private let store = OnDeviceLogStore.shared
    private let segmentedControl = UISegmentedControl(items: ["Analysis", "Granular"])
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let analysisTableView = UITableView(frame: .zero, style: .insetGrouped)
    private let emptyLabel = UILabel()
    private var rows: [LogEntry] = []
    private var sections: [LogAnalyzer.Section] = []

    private var isShowingAnalysis: Bool { segmentedControl.selectedSegmentIndex == 0 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Logs"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Clear", style: .plain, target: self, action: #selector(clearTapped)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done, target: self, action: #selector(doneTapped)
        )

        segmentedControl.selectedSegmentIndex = 1
        segmentedControl.addTarget(self, action: #selector(tabChanged), for: .valueChanged)
        segmentedControl.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.separatorStyle = .none
        tableView.allowsSelection = false
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        tableView.register(LogEntryCell.self, forCellReuseIdentifier: LogEntryCell.reuseIdentifier)
        tableView.translatesAutoresizingMaskIntoConstraints = false

        analysisTableView.dataSource = self
        analysisTableView.allowsSelection = false
        analysisTableView.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.text = "No logs yet"
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(segmentedControl)
        view.addSubview(tableView)
        view.addSubview(analysisTableView)
        view.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            segmentedControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            segmentedControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentedControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            tableView.topAnchor.constraint(equalTo: segmentedControl.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            analysisTableView.topAnchor.constraint(equalTo: tableView.topAnchor),
            analysisTableView.leadingAnchor.constraint(equalTo: tableView.leadingAnchor),
            analysisTableView.trailingAnchor.constraint(equalTo: tableView.trailingAnchor),
            analysisTableView.bottomAnchor.constraint(equalTo: tableView.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        store.onChange = { [weak self] in self?.reload() }
        reload(scrollToEnd: true)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        store.onChange = nil
    }

    private func reload(scrollToEnd: Bool = false) {
        let wasAtBottom = tableView.contentOffset.y + tableView.bounds.height >= tableView.contentSize.height - 40
        tableView.isHidden = isShowingAnalysis
        analysisTableView.isHidden = !isShowingAnalysis
        if isShowingAnalysis {
            sections = LogAnalyzer.analyze(store.entries)
            emptyLabel.isHidden = true
            analysisTableView.reloadData()
            return
        }
        rows = store.entries
        emptyLabel.isHidden = !rows.isEmpty
        tableView.reloadData()
        guard !rows.isEmpty, scrollToEnd || wasAtBottom else { return }
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: IndexPath(row: rows.count - 1, section: 0), at: .bottom, animated: false)
    }

    @objc private func tabChanged() { reload(scrollToEnd: true) }

    @objc private func clearTapped() { store.clear() }

    @objc private func doneTapped() { dismiss(animated: true) }
}

extension LogViewerViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        tableView === analysisTableView ? sections.count : 1
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        tableView === analysisTableView ? sections[section].heading : nil
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        tableView === analysisTableView ? sections[section].rows.count : rows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if tableView === analysisTableView {
            return analysisCell(for: sections[indexPath.section].rows[indexPath.row])
        }
        let cell = tableView.dequeueReusableCell(
            withIdentifier: LogEntryCell.reuseIdentifier, for: indexPath
        )
        if let cell = cell as? LogEntryCell {
            cell.configure(
                with: rows[indexPath.row],
                time: Self.formatter.string(from: rows[indexPath.row].date),
                isAlternate: indexPath.row.isMultiple(of: 2)
            )
        }
        return cell
    }
}

private extension LogViewerViewController {
    func analysisCell(for row: LogAnalyzer.Row) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()
        content.text = row.isHeadline ? row.title : "    \(row.title)"
        content.secondaryText = row.value
        content.textProperties.font = row.isHeadline ? .preferredFont(forTextStyle: .headline) : .preferredFont(forTextStyle: .subheadline)
        content.textProperties.color = row.isHeadline ? .label : .secondaryLabel
        content.secondaryTextProperties.font = .monospacedSystemFont(ofSize: row.isHeadline ? 16 : 14, weight: row.isHeadline ? .bold : .regular)
        content.secondaryTextProperties.color = row.value == "In progress" ? .systemOrange
            : row.value == "Did not complete" ? .systemRed
            : row.value == "–" ? .tertiaryLabel : .label
        cell.contentConfiguration = content
        return cell
    }
}

private final class LogEntryCell: UITableViewCell {
    static let reuseIdentifier = "LogEntryCell"

    private let timeLabel = UILabel()
    private let levelLabel = PaddedLabel()
    private let messageLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none

        timeLabel.font = .monospacedSystemFont(ofSize: 11, weight: .medium)
        timeLabel.textColor = .secondaryLabel

        levelLabel.font = .systemFont(ofSize: 10, weight: .bold)
        levelLabel.textColor = .white
        levelLabel.layer.cornerRadius = 4
        levelLabel.clipsToBounds = true
        levelLabel.setContentHuggingPriority(.required, for: .horizontal)

        messageLabel.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        messageLabel.numberOfLines = 0

        let header = UIStackView(arrangedSubviews: [timeLabel, levelLabel, UIView()])
        header.axis = .horizontal
        header.spacing = 8
        header.alignment = .center

        let stack = UIStackView(arrangedSubviews: [header, messageLabel])
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(with entry: LogEntry, time: String, isAlternate: Bool) {
        timeLabel.text = time
        levelLabel.text = entry.level.label
        levelLabel.backgroundColor = entry.level.color
        messageLabel.text = entry.message
        messageLabel.textColor = entry.level.rawValue >= LogEntry.Level.error.rawValue ? entry.level.color : .label
        contentView.backgroundColor = isAlternate ? .systemBackground : .secondarySystemBackground
    }
}

private final class PaddedLabel: UILabel {
    private let insets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }
}

private extension LogEntry.Level {
    var color: UIColor {
        switch self {
        case .debug: return .systemGray
        case .info: return .systemBlue
        case .notice: return .systemTeal
        case .error: return .systemOrange
        case .fault: return .systemRed
        }
    }
}
