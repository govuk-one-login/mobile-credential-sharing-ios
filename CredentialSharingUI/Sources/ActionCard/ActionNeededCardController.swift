import SharingPrerequisiteGate

/// Owns the Prerequisite Gate and decides whether the card is visible; UIKit-free for testing.
@MainActor
final class ActionNeededCardController {
    // MARK: Callbacks

    /// Called when visibility changes.
    var onVisibilityChange: (@MainActor () -> Void)?
    /// Called once per accepted tap, after the request is launched.
    var onTap: (@MainActor () -> Void)?

    // MARK: State

    private(set) var isVisible = false

    private let gate: PrerequisiteGateProtocol
    /// `true` from an accepted tap until the card hides, blocking repeat taps.
    private var isActionInProgress = false
    private var isActive = false

    // MARK: Lifecycle

    init(gate: PrerequisiteGateProtocol) {
        self.gate = gate
    }

    /// Starts observing and checks Bluetooth (never prompts).
    func start() {
        isActive = true
        refresh()
    }

    /// Stops observing and ignores later results.
    func stop() {
        isActive = false
    }

    /// Re-checks Bluetooth.
    func refresh() {
        guard isActive else { return }
        apply(evaluate())
    }

    /// Re-checks on tap, then launches the request once if still needed.
    func performAction() {
        guard isActive, isVisible, !isActionInProgress else { return }

        // The result changed since rendering: update and require a new tap.
        let fresh = evaluate()
        guard let fresh, Self.shouldShowCard(for: fresh) else {
            apply(fresh)
            return
        }

        isActionInProgress = true

        gate.triggerResolution(for: fresh)
        onTap?()
    }

    // MARK: Private

    /// The gate calls the completion once per evaluation, so each evaluation re-arms the recheck.
    private func evaluate() -> MissingPrerequisite? {
        gate.evaluatePrerequisites(for: [.bluetooth]) { [weak self] in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        .first { $0.prerequisite == .bluetooth }
    }

    private func apply(_ missing: MissingPrerequisite?) {
        let shouldShow = Self.shouldShowCard(for: missing)

        // Release the lock once the card has gone.
        if !shouldShow {
            isActionInProgress = false
        }

        guard shouldShow != isVisible else { return }
        isVisible = shouldShow
        onVisibilityChange?()
    }

    // MARK: Type methods

    /// V1: only `.authorizationNotDetermined` shows the card (a declined prompt becomes `.authorizationDenied`, so it hides).
    static func shouldShowCard(for missing: MissingPrerequisite?) -> Bool {
        missing == .bluetooth(.authorizationNotDetermined)
    }
}
