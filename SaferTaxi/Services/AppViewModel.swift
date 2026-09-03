import Foundation
import Observation
import CoreLocation
import MapKit
import AudioToolbox
import AVFoundation
import MessageUI
import SwiftUI

@MainActor
@Observable
class AppViewModel {
    // Application States
    var currentState: TripState = .onboarding
    var settings = AppSettings()
    
    // Sub-Managers
    let locationManager: LocationManager
    let notificationManager: NotificationManager
    let contactsManager: ContactsManager
    let networkMonitor = NetworkMonitor()
    
    // Recent & Favorite Destinations
    var recentDestinations: [RecentDestination] = []
    var favoriteDestinations: [FavoriteDestination] = []
    let favoritesKey = AppConstants.StorageKeys.favorites
    let settingsKey = AppConstants.StorageKeys.settings
    let recentDestinationsKey = AppConstants.StorageKeys.recentDestinations
    
    // Active Trip State
    var destinationName: String = ""
    var destinationCoordinate: CLLocationCoordinate2D?
    var targetETA: Date?
    var remainingTime: TimeInterval = 0
    var totalTripDuration: TimeInterval = 1.0
    var displayTimerString: String = "00:00"
    var isDashboardMinimized: Bool = false
    
    // Escalation State
    var escalationGraceRemaining: Int = 30
    var escalationGraceEndTime: Date?
    var preSOSRemainingTime: TimeInterval?
    var preSOSTripEndTime: Date?
    
    // Looping system sound timer
    var alarmLoopTimer: Timer?
    
    // Internal Timers
    var tripTimer: Timer?
    var graceTimer: Timer?
    var tripEndTime: Date?
    var originalTripEndTime: Date?
    var showArrivalBanner: Bool = false
    var wasConnected: Bool = true
    var lastWallClockSyncTime: Date = .distantPast
    
    // Route Deviation state
    var showRouteDeviationAlert: Bool = false
    var deviationPromptSecondsRemaining: Int = 30
    var deviationTimer: Timer?
    
    // Unscheduled Stop state
    var showUnscheduledStopBanner: Bool = false
    
    // Inefficient Ride state
    var showInefficientRideBanner: Bool = false
    var inefficientRideDetailsText: String = ""
    
    // Auto-Reroute Non-Intrusive Toast State
    var routeAdjustedToastMessage: String? = nil
    var routeAdjustedDismissTask: Task<Void, Never>? = nil
    
    // SMS & Share Sheet state
    var showSMSComposer = false
    var smsRecipients: [String] = []
    var smsBody: String = ""
    var showShareSheet = false
    var shareSheetItems: [Any] = []
    
    // Emergency SOS state
    var currentStreetAddress: String = ""
    var isSirenActive: Bool { SirenManager.shared.isPlaying }
    var isStrobeActive: Bool { StrobeManager.shared.isStrobeActive }
    let geocoder = CLGeocoder()
    
    // Custom Time Extension state
    var showTimeExtensionSheet: Bool = false
    var lastManualExtensionSeconds: TimeInterval? = nil
    var showUndoToast: Bool = false
    
    // Simulation Speed Multiplier (Developer / Testing)
    var simulationSpeedMultiplier: Double = 1.0 {
        didSet {
            locationManager.simulationSpeedMultiplier = simulationSpeedMultiplier
        }
    }
    
    init(
        locationManager: LocationManager = LocationManager(),
        notificationManager: NotificationManager = NotificationManager(),
        contactsManager: ContactsManager = ContactsManager()
    ) {
        self.locationManager = locationManager
        self.notificationManager = notificationManager
        self.contactsManager = contactsManager
        
        loadSettings()
        loadRecentDestinations()
        loadFavoritesFromStorage()
        setupNotificationObservers()
        determineInitialState()
    }
    
    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: AppConstants.StorageKeys.hasCompletedOnboarding)
        self.currentState = .idle
    }
    
    func determineInitialState() {
        if ProcessInfo.processInfo.arguments.contains("--skip-onboarding") {
            currentState = .idle
            return
        }
        if ProcessInfo.processInfo.arguments.contains("--reset-state") {
            UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.hasCompletedOnboarding)
            contactsManager.savedContacts = []
            contactsManager.saveContactsToStorage()
            currentState = .onboarding
            return
        }
        let hasCompleted = UserDefaults.standard.bool(forKey: AppConstants.StorageKeys.hasCompletedOnboarding)
        let hasContacts = !contactsManager.savedContacts.isEmpty
        
        if hasCompleted || hasContacts {
            currentState = .idle
            performTripCleanup()
        } else {
            currentState = .onboarding
        }
    }
    
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleArrivalAtDestination),
            name: .arrivedAtDestination,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAlertTapped),
            name: .alertTapped,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteDeviationDetected),
            name: .routeDeviationDetected,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUnscheduledStopDetected),
            name: .unscheduledStopDetected,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInefficientRideDetected(_:)),
            name: .inefficientRideDetected,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteAutoAdjusted(_:)),
            name: .routeAutoAdjusted,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleRouteDeviationResolved),
            name: .routeDeviationResolved,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLocationDidUpdate),
            name: .locationDidUpdate,
            object: nil
        )
    }
}
