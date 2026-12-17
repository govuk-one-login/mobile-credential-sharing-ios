import DesignSystem
import SharingPrerequisiteGate
import UIKit

/// Optional observer for an `ActionNeededCard`.
@MainActor
public protocol ActionNeededCardDelegate: AnyObject {
    /// Called when the card appears or disappears.
    func actionNeededCard(_ card: ActionNeededCard, didChangeVisibility isVisible: Bool)
    /// Called once per accepted tap.
    func actionNeededCardDidTap(_ card: ActionNeededCard)
}

/// Asks the user to allow Bluetooth; hidden (no space) otherwise. Host needs `NSBluetoothAlwaysUsageDescription`.
@MainActor
public final class ActionNeededCard: UIView {
    private static let outerInset = DesignSystem.Spacing.default

    public weak var delegate: (any ActionNeededCardDelegate)?
    public private(set) var isCardVisible = false

    private let controller: ActionNeededCardController
    private var contentView: UIView?
    private var sceneObserver: (any NSObjectProtocol)?

    // MARK: Initialisers

    public convenience init() {
        self.init(gate: PrerequisiteGate())
    }

    init(gate: PrerequisiteGateProtocol) {
        controller = ActionNeededCardController(gate: gate)
        super.init(frame: .zero)

        isHidden = true

        controller.onVisibilityChange = { [weak self] in
            self?.controllerDidChangeVisibility()
        }
        controller.onTap = { [weak self] in
            guard let self else { return }
            delegate?.actionNeededCardDidTap(self)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Lifecycle

    override public func didMoveToWindow() {
        super.didMoveToWindow()
        if let window {
            observeSceneActivation(in: window.windowScene)
            controller.start()
        } else {
            stopObservingSceneActivation()
            controller.stop()
        }
    }

    // MARK: Private

    private func observeSceneActivation(in scene: UIWindowScene?) {
        stopObservingSceneActivation()
        sceneObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: scene,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.controller.refresh()
            }
        }
    }

    private func stopObservingSceneActivation() {
        if let sceneObserver {
            NotificationCenter.default.removeObserver(sceneObserver)
        }
        sceneObserver = nil
    }

    private func controllerDidChangeVisibility() {
        isCardVisible = controller.isVisible

        // Lay out first so the host can measure the new size.
        if isCardVisible {
            showCard()
        } else {
            hideCard()
        }
        superview?.setNeedsLayout()
        delegate?.actionNeededCard(self, didChangeVisibility: isCardVisible)
    }

    private func showCard() {
        let viewModel = ActionNeededCardViewModel(
            onTap: { [weak self] in
                self?.controller.performAction()
            }
        )
        let card = viewModel.card.createUIView()
        addSubview(card)
        card.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: topAnchor, constant: Self.outerInset),
            card.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.outerInset),
            card.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.outerInset),
            card.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.outerInset)
        ])
        contentView = card
        isHidden = false
    }

    /// Removes the content so the card takes no space and has no accessibility elements.
    private func hideCard() {
        contentView?.removeFromSuperview()
        contentView = nil
        isHidden = true
    }
}
