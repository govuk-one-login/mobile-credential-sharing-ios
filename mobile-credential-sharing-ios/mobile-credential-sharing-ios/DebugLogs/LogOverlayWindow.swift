import UIKit

/// Spike: a window that floats above the whole app (including modally
/// presented SDK flows) holding a button that opens `LogViewerViewController`.
/// Touches that don't land on the button or a presented viewer pass through.
final class LogOverlayWindow: UIWindow {
    override init(windowScene: UIWindowScene) {
        super.init(windowScene: windowScene)
        windowLevel = .alert + 1
        rootViewController = LogOverlayViewController()
        isHidden = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
}

private final class LogOverlayViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        var configuration = UIButton.Configuration.filled()
        configuration.title = "Logs"
        configuration.image = UIImage(systemName: "doc.text.magnifyingglass")
        configuration.imagePadding = 4
        configuration.cornerStyle = .capsule
        let button = UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
            self?.showLogs()
        })
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)
        NSLayoutConstraint.activate([
            button.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            button.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -64)
        ])
    }

    private func showLogs() {
        guard presentedViewController == nil else { return }
        present(UINavigationController(rootViewController: LogViewerViewController()), animated: true)
    }
}
