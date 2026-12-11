import Foundation

public protocol SharingAnalyticsService {
    func trackScreen(_ screen: SharingScreen, with errorDescription: String?)
    func trackEvent(_ event: SharingEvent)
}

public extension SharingAnalyticsService {
    func trackScreen(_ screen: SharingScreen) {
        trackScreen(screen, with: nil)
    }
}

/// A localisation key plus the analytics-only literals substituted into it.
/// Shared by screens and events so the logged copy matches the on-screen copy
/// while keeping verifier-specific values (e.g. the real DVS name) out of
/// analytics.
public struct AnalyticsCopy {
    public let key: String
    /// Positional substitutions for the template's placeholders. Empty when the
    /// copy has no placeholders.
    public let substitutions: [String]

    public init(_ key: String, substitutions: [String] = []) {
        self.key = key
        self.substitutions = substitutions
    }
}

/// A screen's position in the flow. Raw values are the logged taxonomy strings.
public enum ScreenClass: String, Equatable {
    case readiness = "READINESS"
    case progress = "PROGRESS"
    case engagement = "ENGAGEMENT"
    case consent = "CONSENT"
    case resolution = "RESOLUTION"
    case error = "ERROR"
}

public enum SharingScreen: Equatable {
    case getReadyToShare
    case bluetoothPermissionDenied
    case turnOnBluetooth
    case bluetoothRestricted
    case gettingListOfDetails
    case sharingYourDetails
    case qrCode
    case consent
    case moreAboutDVS
    case detailsShared
    case genericError
    case readerAuthError
    case bluetoothOffError
    case unfulfillableRequest
    case bluetoothConnectionError
    case missingPortraitError
    case tooManyAgeAttributesError

    // TODO: DCMAW-17154 Add all other specific errors, then remove this legacy screen
    case error

    /// The firebase screen id
    public var id: String { details.id }

    /// The screen's analytics copy: its localisation key plus any analytics-only
    /// substitutions for the template's placeholders.
    public var title: AnalyticsCopy { details.title }

    /// The current presentation position in the flow
    public var screenClass: ScreenClass { details.screenClass }
}

private extension SharingScreen {
    /// Everything analytics needs to know about a screen, defined once per case.
    struct Details {
        let id: String
        let title: AnalyticsCopy
        let screenClass: ScreenClass
    }

    var details: Details {
        switch self {
        case .getReadyToShare:
            Details(
                id: "3f5c1d0b-8068-4e19-8300-37f7bb468ff5",
                title: AnalyticsCopy("getReadyToShareTitle"),
                screenClass: .readiness
            )
        case .bluetoothPermissionDenied:
            Details(
                id: "9b4d6c72-2af5-4f9a-aadd-e9ac3ad1ccb8",
                title: AnalyticsCopy("bluetoothDeniedTitle"),
                screenClass: .readiness
            )
        case .turnOnBluetooth:
            Details(
                id: "d64962b9-def5-4b13-9c3c-128d51353fe7",
                title: AnalyticsCopy("turnOnBluetoothTitle"),
                screenClass: .readiness
            )
        case .bluetoothRestricted:
            Details(
                id: "19401e1a-55fb-4672-93f7-9e36eb62e22b",
                title: AnalyticsCopy("bluetoothRestrictedTitle"),
                screenClass: .readiness
            )
        case .gettingListOfDetails:
            Details(
                id: "06328966-cd42-49c4-a573-9140ace45297",
                title: AnalyticsCopy("progressGettingListOfDetails"),
                screenClass: .progress
            )
        case .sharingYourDetails:
            Details(
                id: "aedea082-0575-4f4e-babf-b2221d74756f",
                title: AnalyticsCopy("progressSharingYourDetails"),
                screenClass: .progress
            )
        case .qrCode:
            Details(
                id: "29fd14a3-4390-4939-9d57-d9fe8cf61811",
                title: AnalyticsCopy("qrCodeTitle"),
                screenClass: .engagement
            )
        case .consent:
            Details(
                id: "ac1f2e03-2b4e-4804-8c16-2d18c37b0f9e",
                title: AnalyticsCopy("consentTitle"),
                screenClass: .consent
            )
        case .moreAboutDVS:
            Details(
                id: "288470f5-8bdb-43cf-8cd7-38bcd241413b",
                title: AnalyticsCopy("moreAboutDVSTitle", substitutions: ["dvsAnalyticsName"]),
                screenClass: .consent
            )
        case .detailsShared:
            Details(
                id: "c2ccd487-c0e0-4ef8-943b-c555c4856a2c",
                title: AnalyticsCopy("detailsSharedTitle"),
                screenClass: .resolution
            )
        case .genericError:
            Details(
                id: "9bf821af-e8ff-41cf-a311-4b6cec989315",
                title: AnalyticsCopy("genericErrorTitle"),
                screenClass: .resolution
            )
        case .readerAuthError:
            Details(
                id: "d3e44133-024c-4ce8-84bf-7bed9c01ff96",
                title: AnalyticsCopy("readerAuthErrorTitle"),
                screenClass: .resolution
            )
        case .bluetoothOffError:
            Details(
                id: "39d15d7b-e43b-4a45-b0f7-8b6da1249d90",
                title: AnalyticsCopy("bluetoothOffErrorTitle"),
                screenClass: .resolution
            )
        case .unfulfillableRequest:
            Details(
                id: "1c5c61b3-b8d4-4355-9be3-b26440a43b3f",
                title: AnalyticsCopy("unfulfillableRequestTitle"),
                screenClass: .resolution
            )
        case .bluetoothConnectionError:
            Details(
                id: "c70e0a2f-7818-4561-b41a-7dc8528856ae",
                title: AnalyticsCopy("bluetoothConnectionErrorTitle"),
                screenClass: .resolution
            )
        case .missingPortraitError:
            Details(
                id: "2e6818ed-58bc-4b95-8e68-1e558dd441d0",
                title: AnalyticsCopy("missingPortraitErrorTitle"),
                screenClass: .resolution
            )
        case .tooManyAgeAttributesError:
            Details(
                id: "a4b6baab-0f41-44e2-8452-8e37a53eb538",
                title: AnalyticsCopy("tooManyAgeAttributesErrorTitle"),
                screenClass: .resolution
            )
        case .error:
            Details(
                id: "0000",
                title: AnalyticsCopy("error"),
                screenClass: .error
            )
        }
    }
}

public enum SharingEvent: String {
    case cancel
    case close
    case getReadyToShareFindOutHowButton
    case getReadyToShareAllowBluetoothButton
    case goToPhoneSettingsButton
    case goBackToDocumentsButton
    case tryAgainWithNewQRCodeButton
    case cancelAndGoBackButton
    case consentAgreeButton
    case consentReadAboutButton
    case dvsPrivacyNotice
    case stopTheCheckButton
    case continueWithTheCheckButton
    case continueButton
    case qrScreenshotAlertOkButton

    /// The button's analytics copy: its localisation key plus any analytics-only
    /// substitutions. Reuses the on-screen key where the copy matches, so there
    /// is a single source of truth; the agree button is the exception, using a
    /// dedicated key whose copy intentionally omits the item count.
    public var title: AnalyticsCopy {
        switch self {
        case .cancel:
            AnalyticsCopy("cancel")
        case .close:
            AnalyticsCopy("close")
        case .getReadyToShareFindOutHowButton:
            AnalyticsCopy("getReadyToShareFindOutHowButton")
        case .getReadyToShareAllowBluetoothButton:
            AnalyticsCopy("getReadyToShareAllowBluetoothButton")
        case .goToPhoneSettingsButton:
            AnalyticsCopy("goToPhoneSettingsButton")
        case .goBackToDocumentsButton:
            AnalyticsCopy("goBackToDocumentsButton")
        case .tryAgainWithNewQRCodeButton:
            AnalyticsCopy("tryAgainWithNewQRCodeButton")
        case .cancelAndGoBackButton:
            AnalyticsCopy("cancelAndGoBackButton")
        case .consentAgreeButton:
            AnalyticsCopy("consentAgreeButtonAnalytics")
        case .consentReadAboutButton:
            AnalyticsCopy("consentReadAboutButton", substitutions: ["dvsAnalyticsName"])
        case .dvsPrivacyNotice:
            AnalyticsCopy("dvsPrivacyNotice", substitutions: ["dvsAnalyticsName"])
        case .stopTheCheckButton:
            AnalyticsCopy("stopTheCheckButton")
        case .continueWithTheCheckButton:
            AnalyticsCopy("continueWithTheCheckButton")
        case .continueButton:
            AnalyticsCopy("continue")
        case .qrScreenshotAlertOkButton:
            AnalyticsCopy("qrScreenshotAlertOkButton")
        }
    }
}
