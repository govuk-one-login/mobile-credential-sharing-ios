import CredentialSharingUI
import Foundation
import GDSAnalytics
import Logging
import SharingLogging

struct GDSSharingAnalyticsAdapter: SharingAnalyticsService {
    var analyticsService: AnalyticsService
   
    init(analyticsService: AnalyticsService) {
        self.analyticsService = analyticsService.addingAdditionalParameters(
            ["taxonomy_level3": "proximity sharing"])
    }
    
    func trackScreen(_ screen: SharingScreen, with errorDescription: String?) {
        // Language-independent screen log, used by the on-device log analysis.
        Logger.log("Analytics screen: \(screen.title.key) [\(screen.screenClass.rawValue)]")
        var loggableScreen: any LoggableScreen
        var parameters: [String: String]
        if let errorDescription {
            let errorScreenView = ErrorScreenView(
                id: screen.id,
                screen: screen,
                titleKey: screen.title.key,
                reason: errorDescription,
                bundle: SharingBundle.module
            )
            loggableScreen = errorScreenView
            parameters = errorScreenView.parameters
        } else {
            let screenView = ScreenView(
                id: screen.id,
                screen: screen,
                titleKey: screen.title.key,
                variableKeys: screen.title.substitutions,
                bundle: SharingBundle.module
            )
            loggableScreen = screenView
            parameters = screenView.parameters
        }
        
        analyticsService.trackScreen(loggableScreen, parameters: parameters)
    }
    
    func trackEvent(_ event: SharingEvent) {
        // Language-independent button log, used by the on-device log analysis.
        Logger.log("Analytics event: \(event.rawValue)")
        let buttonEvent = ButtonEvent(
            textKey: event.title.key,
            variableKeys: event.title.substitutions,
            bundle: SharingBundle.module
        )
        analyticsService.logEvent(buttonEvent, parameters: buttonEvent.parameters)
    }
}

extension SharingScreen: GDSAnalytics.ScreenType {
    public var name: String {
        screenClass.rawValue
    }
}

extension ButtonEvent: @retroactive LoggableEvent {
    public var name: String {
        EventName.navigation.rawValue
    }
}
