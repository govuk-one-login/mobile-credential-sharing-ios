import Foundation
import SharingPrerequisiteGate

public indirect enum SessionError: LocalizedError, Equatable, Hashable, Sendable {
    case unrecoverablePrerequisite(MissingPrerequisite)
    // TODO: DCMAW-19716 Update to support both HolderSessionState and VerifierSessionState e.g. make the states conform to one protocol
    case incorrectSessionState(String)
    case sequencingViolation(String)
    /// A received request failed Reader Authentication policy. `reason` carries the specific
    /// failure (e.g. "privacyPolicyURLInvalid") for display and diagnostics.
    case policyViolation(reason: String)
    /// The ReaderAuth COSE check on a received request failed for any reason (signature,
    /// certificate chain, privacy metadata, …). `reason` carries the specific
    /// `ReaderAuthenticationFailure` (e.g. "untrustedReaderCertificate") for diagnostics.
    case readerAuthenticationFailed(reason: String)
    case invalidDeviceRequest
    case protocolError
    case peerTermination
    case transportError
    /// The device's Bluetooth was turned off while a session was in progress.
    case bluetoothTurnedOff
    /// The received request did not include the portrait attribute.
    case portraitMissing
    /// The received request contained more than two `age_over_NN` attributes.
    case tooManyAgeAttributes
    case unknown
    case generic(String)
    
    public var errorDescription: String? {
        switch self {
        case .unrecoverablePrerequisite(let missingPrerequisite):
            "Unrecoverable prerequisite: \(missingPrerequisite)"
        case .incorrectSessionState(let state):
            "Gated mutator function called from incorrect session state: \(state)"
        case .sequencingViolation(let reason):
            "The current state did not expect the received data: \(reason)"
        case .policyViolation(let reason):
            "The received request does not meet policy requirements: \(reason)"
        case .readerAuthenticationFailed(let reason):
            "Reader Authentication failed: \(reason)"
        case .protocolError:
            "Inbound SessionData with a status value other than 20"
        case .invalidDeviceRequest:
            "The received Device Request is not valid"
        case .peerTermination:
            "The peer terminated the session"
        case .transportError:
            "BLE connection dropped, or the remote device became unreachable"
        case .bluetoothTurnedOff:
            "Bluetooth was turned off during the session"
        case .portraitMissing:
            "The received request did not include the portrait attribute"
        case .tooManyAgeAttributes:
            "The received request contained more than two age_over_NN attributes"
        case .unknown:
            "Unknown error"
        case .generic(let description):
            description
        }
    }
}

extension SessionError {
    public var reason: String? { errorDescription }
    public var endpoint: String? { nil }
    public var hash: String? { nil }
}
