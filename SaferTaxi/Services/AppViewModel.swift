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
    private let favoritesKey = "SaferTaxiFavorites"
    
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
    private var preSOSRemainingTime: TimeInterval?
    private var preSOSTripEndTime: Date?
    
    // Looping system sound timer
    private var alarmLoopTimer: Timer?
    
    // Internal Timers
    private var tripTimer: Timer?
    private var graceTimer: Timer?
    private(set) var tripEndTime: Date?
    private var originalTripEndTime: Date?
    var showArrivalBanner: Bool = false
    private var wasConnected: Bool = true
    
    // Route Deviation state
    var showRouteDeviationAlert: Bool = false
    var deviationPromptSecondsRemaining: Int = 30
    private var deviationTimer: Timer?
    
    // Unscheduled Stop state
    var showUnscheduledStopBanner: Bool = false
    
    // Inefficient Ride state
    var showInefficientRideBanner: Bool = false
    var inefficientRideDetailsText: String = ""
    
    // Auto-Reroute Non-Intrusive Toast State
    var routeAdjustedToastMessage: String? = nil
    private var routeAdjustedDismissTask: Task<Void, Never>? = nil
    
    // SMS Composition state
    var showSMSComposer = false
    var smsRecipients: [String] = []
    var smsBody: String = ""
    
    // Emergency SOS state
    var currentStreetAddress: String = ""
    var isSirenActive: Bool { SirenManager.shared.isPlaying }
    var isStrobeActive: Bool { StrobeManager.shared.isStrobeActive }
    private let geocoder = CLGeocoder()
    
    // License Plate Scanner state
    var expectedLicensePlate: String = ""
    var showLicensePlateScanner: Bool = false
    
    // Custom Time Extension state
    var showTimeExtensionSheet: Bool = false
    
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
        UserDefaults.standard.set(true, forKey: "SaferTaxiHasCompletedOnboarding")
        self.currentState = .idle
    }
    
    func determineInitialState() {
        if ProcessInfo.processInfo.arguments.contains("--skip-onboarding") {
            currentState = .idle
            return
        }
        if ProcessInfo.processInfo.arguments.contains("--reset-state") {
            UserDefaults.standard.removeObject(forKey: "SaferTaxiHasCompletedOnboarding")
            contactsManager.savedContacts = []
            contactsManager.saveContactsToStorage()
            currentState = .onboarding
            return
        }
        let hasCompleted = UserDefaults.standard.bool(forKey: "SaferTaxiHasCompletedOnboarding")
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
    
    private var lastWallClockSyncTime: Date = .distantPast
    
    @objc func handleLocationDidUpdate() {
        // Throttle to once per second — GPS fires frequently but
        // wall-clock sync is just Date comparisons, no need per-ping
        let now = Date()
        guard now.timeIntervalSince(lastWallClockSyncTime) >= 1.0 else { return }
        lastWallClockSyncTime = now
        syncStateWithWallClockTime()
    }
    
    @objc func handleWillEnterForeground() {
        syncStateWithWallClockTime()
    }
    
    func syncStateWithWallClockTime() {
        let now = Date()
        
        switch currentState {
        case .active:
            guard let endTime = tripEndTime else { return }
            if now >= endTime {
                let graceDuration = TimeInterval(settings.escalationGraceDurationSeconds)
                let finalSOSTime = endTime.addingTimeInterval(graceDuration)
                if now >= finalSOSTime {
                    // Passed both trip timer and grace duration while backgrounded/suspended
                    stopTripTimer()
                    stopGraceTimer()
                    triggerFinalSOS()
                } else {
                    // Inside grace period
                    stopTripTimer()
                    enterEscalation(fromBackgroundSync: true, tripExpirationDate: endTime)
                }
            } else {
                self.remainingTime = max(0, endTime.timeIntervalSince(now))
                updateDisplayTimerString()
            }
            
        case .escalation:
            guard let graceEnd = escalationGraceEndTime else {
                let graceDuration = TimeInterval(settings.escalationGraceDurationSeconds)
                let derivedEnd = Date().addingTimeInterval(graceDuration)
                self.escalationGraceEndTime = derivedEnd
                return
            }
            if now >= graceEnd {
                stopGraceTimer()
                stopAlarmSound()
                triggerFinalSOS()
            } else {
                self.escalationGraceRemaining = max(1, Int(ceil(graceEnd.timeIntervalSince(now))))
            }
            
        case .idle, .onboarding, .sos:
            break
        }
    }
    
    @objc private func handleRouteDeviationResolved() {
        guard currentState == .active else { return }
        deviationTimer?.invalidate()
        deviationTimer = nil
        showRouteDeviationAlert = false
        deviationPromptSecondsRemaining = 0
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .onRoute,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    @objc private func handleArrivalAtDestination() {
        guard currentState == .active else { return }
        showArrivalBanner = true
        notificationManager.scheduleArrivalReminder()
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .arrived,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    @objc private func handleRouteDeviationDetected() {
        guard currentState == .active else { return }
        showRouteDeviationAlert = true
        deviationPromptSecondsRemaining = 30
        notificationManager.scheduleRouteDeviationNotification()
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .deviation,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance,
                deviationRemainingSeconds: deviationPromptSecondsRemaining
            )
        }
        
        deviationTimer?.invalidate()
        deviationTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                let step = max(1, Int(self.simulationSpeedMultiplier))
                if self.deviationPromptSecondsRemaining > step {
                    self.deviationPromptSecondsRemaining -= step
                } else {
                    self.deviationPromptSecondsRemaining = 0
                    self.deviationTimer?.invalidate()
                    self.deviationTimer = nil
                    self.enterEscalation()
                }
            }
        }
    }
    
    @objc private func handleUnscheduledStopDetected() {
        guard currentState == .active else { return }
        showUnscheduledStopBanner = true
        notificationManager.scheduleUnscheduledStopNotification()
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .unscheduledStop,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    @objc private func handleInefficientRideDetected(_ notification: Notification) {
        guard currentState == .active else { return }
        showInefficientRideBanner = true
        let details = notification.userInfo?["details"] as? String ?? "Inefficient route detected (+30% distance/time vs optimal)."
        inefficientRideDetailsText = details
        notificationManager.scheduleInefficientRideNotification(details: details)
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .inefficientRoute,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    func acceptDetour() {
        deviationTimer?.invalidate()
        deviationTimer = nil
        showRouteDeviationAlert = false
        locationManager.isRouteDeviated = false
        locationManager.deviationStartTime = nil
        locationManager.movingAwayStartTime = nil
        locationManager.currentOffRouteDistance = 0
        
        locationManager.recalculateRouteAndETA(force: true, isAcceptedDetour: true) { [weak self] _, newETA in
            guard let self = self, let newETA = newETA else { return }
            let travelTime = max(60, newETA.timeIntervalSince(Date()))
            let proportionalBuffer = ceil(travelTime * 0.10)
            let settingsBuffer = TimeInterval(self.settings.safetyBufferMinutes * 60)
            let safetyBuffer = max(settingsBuffer, proportionalBuffer)
            let newEndTime = Date().addingTimeInterval(travelTime + safetyBuffer)
            
            self.targetETA = newETA
            self.tripEndTime = newEndTime
            self.remainingTime = max(0, newEndTime.timeIntervalSince(Date()))
            self.totalTripDuration = max(self.totalTripDuration, self.remainingTime)
            self.notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
            self.updateDisplayTimerString()
            
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .onRoute,
                tripEndDate: newEndTime,
                etaDate: newETA,
                progressFraction: progress,
                offRouteMeters: 0
            )
        }
    }
    
    func acknowledgeUnscheduledStop() {
        showUnscheduledStopBanner = false
        locationManager.acknowledgeUnscheduledStop()
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .onRoute,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    func dismissInefficientRideBanner() {
        showInefficientRideBanner = false
        
        if let endTime = self.tripEndTime {
            let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
            LiveActivityManager.shared.updateActivity(
                status: .onRoute,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: progress,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
    }
    
    @objc private func handleRouteAutoAdjusted(_ notification: Notification) {
        guard currentState == .active else { return }
        guard let userInfo = notification.userInfo,
              let _ = userInfo["newRoute"] as? MKRoute,
              let newETA = userInfo["newETA"] as? Date else { return }
        
        let deltaMinutes = userInfo["deltaMinutes"] as? Int ?? 0
        self.targetETA = newETA
        
        // Calculate proportional buffer & new end time
        let travelTime = max(60, newETA.timeIntervalSince(Date()))
        let proportionalBuffer = ceil(travelTime * 0.10)
        let settingsBuffer = TimeInterval(settings.safetyBufferMinutes * 60)
        let safetyBuffer = max(settingsBuffer, proportionalBuffer)
        let newEndTime = Date().addingTimeInterval(travelTime + safetyBuffer)
        
        self.tripEndTime = newEndTime
        self.remainingTime = max(0, newEndTime.timeIntervalSince(Date()))
        self.totalTripDuration = max(self.totalTripDuration, self.remainingTime)
        self.notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
        self.updateDisplayTimerString()
        
        let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: newEndTime,
            etaDate: newETA,
            progressFraction: progress,
            offRouteMeters: 0
        )
        
        // Trigger transient toast pill
        let toastText = deltaMinutes > 0 ? "Route adjusted · ETA +\(deltaMinutes)m" : "Route adjusted · Faster route"
        self.routeAdjustedToastMessage = toastText
        
        routeAdjustedDismissTask?.cancel()
        routeAdjustedDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if !Task.isCancelled {
                withAnimation {
                    self.routeAdjustedToastMessage = nil
                }
            }
        }
    }
    
    @objc private func handleAlertTapped() {
        if currentState == .active || currentState == .escalation {
            enterEscalation()
        }
    }
    
    // MARK: - Settings Persistence
    private let settingsKey = "SaferTaxiSettings"
    private let recentDestinationsKey = "SaferTaxiRecentDestinations"
    
    func saveSettings() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: settingsKey)
        }
        // Update locationManager threshold when settings change
        locationManager.etaDelayThreshold = TimeInterval(settings.etaDelayThresholdSeconds)
    }
    
    func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
            locationManager.etaDelayThreshold = TimeInterval(decoded.etaDelayThresholdSeconds)
        }
    }
    
    func saveRecentDestinations() {
        if let encoded = try? JSONEncoder().encode(recentDestinations) {
            UserDefaults.standard.set(encoded, forKey: recentDestinationsKey)
        }
    }
    
    func loadRecentDestinations() {
        if let data = UserDefaults.standard.data(forKey: recentDestinationsKey),
           let decoded = try? JSONDecoder().decode([RecentDestination].self, from: data) {
            self.recentDestinations = decoded
        }
    }
    
    private func addRecentDestination(name: String, coordinate: CLLocationCoordinate2D) {
        let newDest = RecentDestination(name: name, latitude: coordinate.latitude, longitude: coordinate.longitude, date: Date())
        
        // Remove existing if same name (case-insensitive match)
        recentDestinations.removeAll(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
        
        recentDestinations.insert(newDest, at: 0)
        
        // Keep top 10
        if recentDestinations.count > 10 {
            recentDestinations = Array(recentDestinations.prefix(10))
        }
        
        saveRecentDestinations()
    }
    
    func removeRecentDestination(id: UUID) {
        recentDestinations.removeAll(where: { $0.id == id })
        saveRecentDestinations()
    }
    
    func clearAllRecentDestinations() {
        recentDestinations.removeAll()
        saveRecentDestinations()
    }
    
    // MARK: - Favorites Management
    
    func saveFavoritesToStorage() {
        if let encoded = try? JSONEncoder().encode(favoriteDestinations) {
            UserDefaults.standard.set(encoded, forKey: favoritesKey)
        }
    }
    
    func loadFavoritesFromStorage() {
        if let data = UserDefaults.standard.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([FavoriteDestination].self, from: data) {
            self.favoriteDestinations = decoded
        }
    }
    
    func addFavoriteDestination(_ favorite: FavoriteDestination) {
        favoriteDestinations.removeAll(where: { $0.id == favorite.id || $0.name.caseInsensitiveCompare(favorite.name) == .orderedSame })
        favoriteDestinations.append(favorite)
        saveFavoritesToStorage()
    }
    
    func updateFavoriteDestination(_ updated: FavoriteDestination) {
        if let index = favoriteDestinations.firstIndex(where: { $0.id == updated.id }) {
            favoriteDestinations[index] = updated
            saveFavoritesToStorage()
        } else {
            addFavoriteDestination(updated)
        }
    }
    
    func removeFavoriteDestination(id: UUID) {
        favoriteDestinations.removeAll(where: { $0.id == id })
        saveFavoritesToStorage()
    }
    
    func removeFavoriteDestination(at offsets: IndexSet) {
        favoriteDestinations.remove(atOffsets: offsets)
        saveFavoritesToStorage()
    }
    
    func toggleFavoriteMapVisibility(id: UUID) {
        if let index = favoriteDestinations.firstIndex(where: { $0.id == id }) {
            favoriteDestinations[index].isVisibleOnMap.toggle()
            saveFavoritesToStorage()
        }
    }
    
    func setAllFavoritesMapVisibility(_ isVisible: Bool) {
        for i in 0..<favoriteDestinations.count {
            favoriteDestinations[i].isVisibleOnMap = isVisible
        }
        saveFavoritesToStorage()
    }
    
    var visibleFavoriteDestinations: [FavoriteDestination] {
        favoriteDestinations.filter { $0.isVisibleOnMap }
    }
    
    var lastManualExtensionSeconds: TimeInterval? = nil
    var showUndoToast: Bool = false
    
    func extendTripManually(minutes: Int) {
        guard currentState == .active else { return }
        let addedSeconds = TimeInterval(minutes * 60)
        self.remainingTime += addedSeconds
        self.totalTripDuration += addedSeconds
        let newEndTime = (self.tripEndTime ?? Date()).addingTimeInterval(addedSeconds)
        self.tripEndTime = newEndTime
        
        let newETA = (self.targetETA ?? Date()).addingTimeInterval(addedSeconds)
        self.targetETA = newETA
        self.locationManager.currentETA = newETA
        
        self.lastManualExtensionSeconds = addedSeconds
        self.showUndoToast = true
        
        TripLogger.tripManualExtension(addedMinutes: minutes, newRemainingSeconds: self.remainingTime)
        
        self.updateDisplayTimerString()
        self.notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
        
        let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: newEndTime,
            etaDate: newETA,
            progressFraction: progress,
            offRouteMeters: self.locationManager.currentOffRouteDistance
        )
    }
    
    func undoLastTripExtension() {
        guard currentState == .active, let seconds = lastManualExtensionSeconds, seconds > 0 else { return }
        self.remainingTime = max(0, self.remainingTime - seconds)
        self.totalTripDuration = max(1.0, self.totalTripDuration - seconds)
        let newEndTime = (self.tripEndTime ?? Date()).addingTimeInterval(-seconds)
        self.tripEndTime = newEndTime
        
        if let currentTarget = self.targetETA {
            let revertedETA = currentTarget.addingTimeInterval(-seconds)
            self.targetETA = revertedETA
            self.locationManager.currentETA = revertedETA
        }
        
        self.lastManualExtensionSeconds = nil
        self.showUndoToast = false
        
        self.updateDisplayTimerString()
        self.notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
        
        let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: newEndTime,
            etaDate: self.targetETA,
            progressFraction: progress,
            offRouteMeters: self.locationManager.currentOffRouteDistance
        )
    }
    
    // MARK: - Trip lifecycle actions
    
    func selectDestination(_ name: String, coordinate: CLLocationCoordinate2D) {
        self.destinationName = name
        self.destinationCoordinate = coordinate
        
        // Clear stale route state before recalculating for new destination
        locationManager.currentETA = nil
        locationManager.currentRoute = nil
        locationManager.initialETA = nil
        locationManager.tollFreeRoute = nil
        locationManager.tollFreeETA = nil
        locationManager.routeError = nil
        
        locationManager.destinationCoordinate = coordinate
        locationManager.recalculateRouteAndETA(force: true)
        
        addRecentDestination(name: name, coordinate: coordinate)
    }
    
    func startTrip(routeETA: Date) {
        let coord = destinationCoordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        self.destinationCoordinate = coord
        if destinationName.isEmpty {
            destinationName = "Selected Destination"
        }
        
        // Reset location manager state and route history for the new trip while preserving the multi-route corridor bundle
        let snapshotRoute = locationManager.currentRoute
        let snapshotApprovedRoutes = locationManager.approvedRoutes
        let snapshotApprovedPolylines = locationManager.approvedPolylines
        
        locationManager.resetTripState()
        if let route = snapshotRoute {
            locationManager.originalRoute = route
            locationManager.originalPolyline = route.polyline
            locationManager.initialRouteDistance = route.distance
            locationManager.initialExpectedTravelTime = route.expectedTravelTime
            locationManager.currentRoute = route
        }
        if !snapshotApprovedRoutes.isEmpty {
            locationManager.approvedRoutes = snapshotApprovedRoutes
            locationManager.approvedPolylines = snapshotApprovedPolylines
        } else if !snapshotApprovedPolylines.isEmpty {
            locationManager.approvedPolylines = snapshotApprovedPolylines
        } else if let route = snapshotRoute {
            locationManager.approvedRoutes = [route]
            locationManager.approvedPolylines = [route.polyline]
        }
        locationManager.routeHistory = []
        locationManager.currentOffRouteDistance = 0
        
        self.targetETA = routeETA
        let travelTime = max(60, routeETA.timeIntervalSince(Date()))
        let proportionalBuffer = ceil(travelTime * 0.10)
        let settingsBuffer = TimeInterval(settings.safetyBufferMinutes * 60)
        let safetyBuffer = max(settingsBuffer, proportionalBuffer)
        self.remainingTime = travelTime + safetyBuffer
        self.totalTripDuration = self.remainingTime
        let endTime = Date().addingTimeInterval(self.remainingTime)
        self.tripEndTime = endTime
        self.originalTripEndTime = endTime
        self.showArrivalBanner = false
        self.showUnscheduledStopBanner = false
        self.showInefficientRideBanner = false
        self.inefficientRideDetailsText = ""
        self.wasConnected = networkMonitor.isConnected
        
        self.isDashboardMinimized = false
        self.currentState = .active
        locationManager.configureForActiveTrip()
        locationManager.startUpdatingLocation()
        
        // Nudge WhenInUse users to upgrade to Always at trip start.
        // iOS shows the "Change to Always Allow?" prompt — no blocking,
        // trip proceeds regardless of what the user chooses.
        if locationManager.authorizationStatus == .authorizedWhenInUse {
            locationManager.requestPermissions()
        }
        
        // Schedule future notification proactively
        notificationManager.scheduleAlert(at: endTime, soundName: settings.selectedSound.rawValue)
        
        TripLogger.tripStarted(
            destination: destinationName,
            distanceMeters: locationManager.initialRouteDistance > 0 ? locationManager.initialRouteDistance : 2000,
            etaMinutes: Int(travelTime / 60),
            bufferMinutes: Int(safetyBuffer / 60)
        )
        
        startTripTimer()
        
        // Start Live Activity & Dynamic Island for this trip
        LiveActivityManager.shared.startActivity(
            destination: destinationName,
            tripEndDate: endTime,
            totalPlannedDuration: self.totalTripDuration,
            etaDate: routeETA
        )
    }
    
    func endTrip(completion: @escaping (Bool) -> Void) {
        if settings.requireBiometricsToEnd {
            SecurityManager.shared.authenticateUser(reason: "Authenticate to end trip monitoring") { [weak self] success, error in
                guard let self = self else { return }
                if success {
                    self.performTripCleanup()
                    completion(true)
                } else {
                    completion(false)
                }
            }
        } else {
            performTripCleanup()
            completion(true)
        }
    }
    
    func performTripCleanup() {
        GPXTrajectorySimulator.shared.stopSimulation()
        stopTripTimer()
        stopGraceTimer()
        stopAlarmSound()
        escalationGraceEndTime = nil
        deviationTimer?.invalidate()
        deviationTimer = nil
        showRouteDeviationAlert = false
        deviationPromptSecondsRemaining = 30
        showUnscheduledStopBanner = false
        showInefficientRideBanner = false
        inefficientRideDetailsText = ""
        notificationManager.cancelAllAlerts()
        
        locationManager.stopUpdatingLocation()
        locationManager.destinationCoordinate = nil
        locationManager.currentRoute = nil
        locationManager.routeHistory = []
        locationManager.currentOffRouteDistance = 0
        locationManager.initialETA = nil
        locationManager.currentETA = nil
        locationManager.tollFreeRoute = nil
        locationManager.tollFreeETA = nil
        
        self.isDashboardMinimized = false
        self.showArrivalBanner = false
        self.originalTripEndTime = nil
        self.currentState = .idle
        
        self.routeAdjustedDismissTask?.cancel()
        self.routeAdjustedDismissTask = nil
        self.routeAdjustedToastMessage = nil
        
        LiveActivityManager.shared.endActivity(status: .onRoute)
        TripLogger.tripEnded(reason: "Completed or Cleaned Up")
    }
    
    func manualSOS() {
        self.preSOSRemainingTime = self.remainingTime
        self.preSOSTripEndTime = self.tripEndTime
        stopTripTimer()
        stopGraceTimer()
        stopAlarmSound()
        escalationGraceEndTime = nil
        notificationManager.cancelPendingSOSNotification()
        triggerFinalSOS()
    }
    
    // MARK: - Timers
    
    private func startTripTimer() {
        tripTimer?.invalidate()
        if let endTime = tripEndTime {
            self.remainingTime = max(0, endTime.timeIntervalSince(Date()))
        }
        updateDisplayTimerString()
        
        tripTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                if !self.wasConnected && self.networkMonitor.isConnected {
                    self.wasConnected = true
                    self.locationManager.retryRouteCalculation()
                } else {
                    self.wasConnected = self.networkMonitor.isConnected
                }
                
                if let endTime = self.tripEndTime {
                    let now = Date()
                    if now >= endTime {
                        self.remainingTime = 0
                        self.updateDisplayTimerString()
                        self.tripTimerExpired()
                    } else {
                        self.remainingTime = endTime.timeIntervalSince(now)
                        self.updateDisplayTimerString()
                    }
                } else {
                    let step = 1.0 * self.simulationSpeedMultiplier
                    if self.remainingTime > step {
                        self.remainingTime -= step
                        self.updateDisplayTimerString()
                    } else {
                        self.remainingTime = 0
                        self.updateDisplayTimerString()
                        self.tripTimerExpired()
                    }
                }
            }
        }
    }
    
    private func stopTripTimer() {
        tripTimer?.invalidate()
        tripTimer = nil
    }
    
    private func updateDisplayTimerString() {
        let totalSeconds = max(0, Int(round(remainingTime)))
        if totalSeconds >= 359940 {
            displayTimerString = "99:59"
        } else if totalSeconds >= 3600 {
            let hours = totalSeconds / 3600
            let minutes = (totalSeconds % 3600) / 60
            displayTimerString = String(format: "%02d:%02d", hours, minutes)
        } else {
            let minutes = totalSeconds / 60
            let seconds = totalSeconds % 60
            displayTimerString = String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func tripTimerExpired() {
        stopTripTimer()
        enterEscalation()
    }
    
    func enterEscalation(fromBackgroundSync: Bool = false, tripExpirationDate: Date? = nil) {
        currentState = .escalation
        let graceSeconds = max(5, settings.escalationGraceDurationSeconds)
        let now = Date()
        
        if fromBackgroundSync, let expDate = tripExpirationDate {
            let graceEnd = expDate.addingTimeInterval(TimeInterval(graceSeconds))
            self.escalationGraceEndTime = graceEnd
            self.escalationGraceRemaining = max(1, Int(ceil(graceEnd.timeIntervalSince(now))))
        } else {
            let graceEnd = now.addingTimeInterval(TimeInterval(graceSeconds))
            self.escalationGraceEndTime = graceEnd
            self.escalationGraceRemaining = graceSeconds
        }
        
        TripLogger.tripEscalationEntered(graceSeconds: escalationGraceRemaining)
        
        // Stage 1 Grace Notification (distinct from SOS notification)
        notificationManager.scheduleEscalationGraceNotification(
            at: now,
            durationSeconds: escalationGraceRemaining,
            soundName: settings.selectedSound.rawValue
        )
        // Pre-schedule Final SOS notification in case device remains locked/unresponsive
        if let graceEnd = escalationGraceEndTime {
            notificationManager.scheduleEmergencySOSNotification(at: graceEnd)
        }
        
        if let endTime = self.tripEndTime {
            LiveActivityManager.shared.updateActivity(
                status: .escalation,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: 0.0,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
        
        // Play loudest alarm in foreground
        playAlarmSound()
        
        // Start grace countdown timer anchored to escalationGraceEndTime
        graceTimer?.invalidate()
        graceTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            MainActor.assumeIsolated {
                if let graceEnd = self.escalationGraceEndTime {
                    let now = Date()
                    if now >= graceEnd {
                        self.escalationGraceRemaining = 0
                        self.gracePeriodExpired()
                    } else {
                        self.escalationGraceRemaining = max(1, Int(ceil(graceEnd.timeIntervalSince(now))))
                    }
                } else {
                    let step = max(1, Int(self.simulationSpeedMultiplier))
                    if self.escalationGraceRemaining > step {
                        self.escalationGraceRemaining -= step
                    } else {
                        self.escalationGraceRemaining = 0
                        self.gracePeriodExpired()
                    }
                }
            }
        }
    }
    
    private func stopGraceTimer() {
        graceTimer?.invalidate()
        graceTimer = nil
    }
    
    func extendTripFromEscalation(minutes: Int = 15) {
        stopGraceTimer()
        stopAlarmSound()
        escalationGraceEndTime = nil
        notificationManager.cancelEscalationAlerts()
        
        let extensionTime: TimeInterval = TimeInterval(minutes * 60)
        self.remainingTime = extensionTime
        let newEndTime = Date().addingTimeInterval(extensionTime)
        self.tripEndTime = newEndTime
        self.currentState = .active
        
        TripLogger.tripManualExtension(addedMinutes: minutes, newRemainingSeconds: extensionTime)
        notificationManager.scheduleAlert(at: newEndTime, soundName: settings.selectedSound.rawValue)
        
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: newEndTime,
            etaDate: targetETA,
            progressFraction: 1.0,
            offRouteMeters: locationManager.currentOffRouteDistance
        )
        
        startTripTimer()
    }
    
    private func gracePeriodExpired() {
        stopGraceTimer()
        stopAlarmSound()
        escalationGraceEndTime = nil
        triggerFinalSOS()
    }
    
    private func triggerFinalSOS() {
        currentState = .sos
        escalationGraceEndTime = nil
        notificationManager.cancelPendingSOSNotification()
        notificationManager.scheduleEmergencySOSNotification()
        
        if let endTime = self.tripEndTime {
            LiveActivityManager.shared.updateActivity(
                status: .sos,
                tripEndDate: endTime,
                etaDate: targetETA,
                progressFraction: 0.0,
                offRouteMeters: locationManager.currentOffRouteDistance
            )
        }
        
        TripLogger.tripSOSTriggered(
            emergencyNumber: localEmergencyNumber,
            contactsCount: contactsManager.savedContacts.count
        )
        
        // Geocode address for emergency script
        if let loc = locationManager.currentLocation {
            geocoder.reverseGeocodeLocation(loc) { [weak self] placemarks, error in
                guard let self = self, let p = placemarks?.first else { return }
                let street = [p.subThoroughfare, p.thoroughfare, p.locality].compactMap { $0 }.joined(separator: " ")
                if !street.isEmpty {
                    Task { @MainActor in
                        self.currentStreetAddress = street
                    }
                }
            }
        }
        
        // Compile emergency info
        let loc = locationManager.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        let mapLink = "https://maps.apple.com/?q=\(loc.latitude),\(loc.longitude)"
        
        self.smsRecipients = contactsManager.savedContacts.map { $0.phoneNumber }
        self.smsBody = "EMERGENCY: I may be in danger. My tracking timer expired. My last known location is: \(mapLink)"
    }
    
    func sendEmergencySMS() {
        self.showSMSComposer = true
    }
    
    var localEmergencyNumber: String {
        let region = Locale.current.region?.identifier ?? "US"
        switch region {
        case "AU":
            return "000"
        case "GB", "UK":
            return "999"
        case "NZ":
            return "111"
        case "JP":
            return "110"
        case "IN":
            return "112"
        default:
            return "911"
        }
    }
    
    func callEmergencyServices() {
        let number = localEmergencyNumber
        if let url = URL(string: "tel://\(number)"), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
    
    func toggleSiren() {
        SirenManager.shared.toggleSiren()
    }
    
    func toggleStrobe() {
        StrobeManager.shared.toggleStrobe()
    }
    
    func disarmSOSToPreviousState() {
        disarmSOSToPreviousState { _ in }
    }
    
    func disarmSOSToPreviousState(completion: @escaping (Bool) -> Void) {
        if settings.requireBiometricsToEnd {
            SecurityManager.shared.authenticateUser(reason: "Authenticate with Face ID to disarm emergency") { [weak self] success, _ in
                guard let self = self else { return }
                if success {
                    self.executeDisarmSOSToPreviousState()
                    completion(true)
                } else {
                    completion(false)
                }
            }
        } else {
            executeDisarmSOSToPreviousState()
            completion(true)
        }
    }
    
    private func executeDisarmSOSToPreviousState() {
        SirenManager.shared.stopSiren()
        StrobeManager.shared.stopStrobe()
        notificationManager.cancelEscalationAlerts()
        
        let restoredRemaining = max(10, self.preSOSRemainingTime ?? 300)
        let restoredEndTime = self.preSOSTripEndTime ?? Date().addingTimeInterval(restoredRemaining)
        
        self.remainingTime = restoredRemaining
        self.tripEndTime = restoredEndTime
        self.currentState = .active
        
        self.preSOSRemainingTime = nil
        self.preSOSTripEndTime = nil
        
        notificationManager.scheduleAlert(at: restoredEndTime, soundName: self.settings.selectedSound.rawValue)
        
        let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: restoredEndTime,
            etaDate: self.targetETA,
            progressFraction: progress,
            offRouteMeters: self.locationManager.currentOffRouteDistance
        )
        
        startTripTimer()
    }
    
    func disarmSOSAndResumeTrip(additionalMinutes: Int = 15) {
        disarmSOSAndResumeTrip(additionalMinutes: additionalMinutes) { _ in }
    }
    
    func disarmSOSAndResumeTrip(additionalMinutes: Int = 15, completion: @escaping (Bool) -> Void) {
        if settings.requireBiometricsToEnd {
            SecurityManager.shared.authenticateUser(reason: "Authenticate with Face ID to disarm emergency and extend trip") { [weak self] success, _ in
                guard let self = self else { return }
                if success {
                    self.executeDisarmSOSAndResumeTrip(additionalMinutes: additionalMinutes)
                    completion(true)
                } else {
                    completion(false)
                }
            }
        } else {
            executeDisarmSOSAndResumeTrip(additionalMinutes: additionalMinutes)
            completion(true)
        }
    }
    
    private func executeDisarmSOSAndResumeTrip(additionalMinutes: Int) {
        SirenManager.shared.stopSiren()
        StrobeManager.shared.stopStrobe()
        notificationManager.cancelEscalationAlerts()
        
        let extensionSeconds = TimeInterval(additionalMinutes * 60)
        let newEndTime = Date().addingTimeInterval(extensionSeconds)
        self.remainingTime = extensionSeconds
        self.tripEndTime = newEndTime
        self.currentState = .active
        
        self.preSOSRemainingTime = nil
        self.preSOSTripEndTime = nil
        
        notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
        
        let progress = max(0, min(self.remainingTime / self.totalTripDuration, 1.0))
        LiveActivityManager.shared.updateActivity(
            status: .onRoute,
            tripEndDate: newEndTime,
            etaDate: self.targetETA,
            progressFraction: progress,
            offRouteMeters: self.locationManager.currentOffRouteDistance
        )
        
        startTripTimer()
    }
    
    func disarmSOSAndEndTrip() {
        disarmSOSAndEndTrip { _ in }
    }
    
    func disarmSOSAndEndTrip(completion: @escaping (Bool) -> Void) {
        if settings.requireBiometricsToEnd {
            SecurityManager.shared.authenticateUser(reason: "Authenticate with Face ID to disarm emergency and end trip") { [weak self] success, _ in
                guard let self = self else { return }
                if success {
                    SirenManager.shared.stopSiren()
                    StrobeManager.shared.stopStrobe()
                    self.performTripCleanup()
                    self.currentState = .idle
                    completion(true)
                } else {
                    completion(false)
                }
            }
        } else {
            SirenManager.shared.stopSiren()
            StrobeManager.shared.stopStrobe()
            performTripCleanup()
            currentState = .idle
            completion(true)
        }
    }
    
    // MARK: - Foreground Audio Alarm
    
    private func playAlarmSound() {
        let soundID = settings.selectedSound.systemSoundID
        
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Audio session configuration error fallback
        }
        
        // Play once immediately
        AudioServicesPlayAlertSound(soundID)
        
        // Loop every 2 seconds
        alarmLoopTimer?.invalidate()
        alarmLoopTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            AudioServicesPlayAlertSound(soundID)
        }
    }
    
    private func stopAlarmSound() {
        alarmLoopTimer?.invalidate()
        alarmLoopTimer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    // MARK: - Developer Testing Suite Helpers
    
    func startMockTrip() {
        let mockCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        selectDestination("Town Hall (Mock)", coordinate: mockCoord)
        let mockETA = Date().addingTimeInterval(60)
        startTrip(routeETA: mockETA)
    }
    
    func fastForwardTimer(to seconds: TimeInterval) {
        guard currentState == .active else { return }
        let newEndTime = Date().addingTimeInterval(seconds)
        self.tripEndTime = newEndTime
        self.remainingTime = max(0, seconds)
        self.updateDisplayTimerString()
        self.notificationManager.scheduleAlert(at: newEndTime, soundName: self.settings.selectedSound.rawValue)
    }
    
    func debugTriggerRouteDeviation() {
        guard currentState == .active else { return }
        locationManager.isRouteDeviated = true
        handleRouteDeviationDetected()
    }
    
    func debugTriggerArrival() {
        guard currentState == .active else { return }
        NotificationCenter.default.post(name: .arrivedAtDestination, object: nil)
    }
    
    func debugJumpToEscalation() {
        enterEscalation()
    }
    
    func debugJumpToSOS() {
        triggerFinalSOS()
    }
    
    func debugSimulateNewRoute() {
        guard currentState == .active else { return }
        locationManager.debugSimulateNewRoute()
    }
    
    func debugTriggerUnscheduledStop() {
        guard currentState == .active else { return }
        locationManager.isUnscheduledStopDetected = true
        handleUnscheduledStopDetected()
    }
    
    func debugTriggerInefficientRide() {
        guard currentState == .active else { return }
        let details = "Route is +35% longer (13.5km vs 10.0km optimal) and +40% slower (Core ML Flagged - 95% Confidence)."
        locationManager.isInefficientRideDetected = true
        locationManager.inefficientRideDetails = details
        let notif = Notification(name: .inefficientRideDetected, object: nil, userInfo: ["details": details])
        handleInefficientRideDetected(notif)
    }
    
    func simulateNormalGPXRide() {
        guard currentState == .active else { return }
        locationManager.isGPXSimulationActive = true
        locationManager.initialRouteDistance = 2000
        locationManager.tripStartTime = Date().addingTimeInterval(-60)
        let coords = GPXTrajectorySimulator.normalTrajectory
        locationManager.originalPolyline = MKPolyline(coordinates: coords, count: coords.count)
        GPXTrajectorySimulator.shared.startSimulation(name: "Normal Trajectory", trajectory: coords) { [weak self] loc in
            self?.locationManager.handleSimulatedLocation(loc)
        }
    }
    
    func simulateMaliciousGPXDetour() {
        guard currentState == .active else { return }
        locationManager.isGPXSimulationActive = true
        locationManager.initialRouteDistance = 2000
        locationManager.tripStartTime = Date().addingTimeInterval(-60)
        let coords = GPXTrajectorySimulator.normalTrajectory
        locationManager.originalPolyline = MKPolyline(coordinates: coords, count: coords.count)
        GPXTrajectorySimulator.shared.startSimulation(name: "Malicious Detour", trajectory: GPXTrajectorySimulator.maliciousDetourTrajectory) { [weak self] loc in
            self?.locationManager.handleSimulatedLocation(loc)
        }
    }
    
    func replayCustomGPX(fileURL: URL) {
        guard currentState == .active else { return }
        locationManager.isGPXSimulationActive = true
        let coords = GPXParserService.parse(url: fileURL)
        guard !coords.isEmpty else { return }
        
        if let first = coords.first, let last = coords.last {
            let startLoc = CLLocation(latitude: first.latitude, longitude: first.longitude)
            let endLoc = CLLocation(latitude: last.latitude, longitude: last.longitude)
            let straightLineDist = startLoc.distance(from: endLoc)
            locationManager.initialRouteDistance = max(1000, straightLineDist * 1.25)
        } else {
            locationManager.initialRouteDistance = 2000
        }
        
        locationManager.originalPolyline = MKPolyline(coordinates: coords, count: coords.count)
        locationManager.tripStartTime = Date().addingTimeInterval(-60)
        
        GPXTrajectorySimulator.shared.startSimulation(name: fileURL.lastPathComponent, trajectory: coords) { [weak self] loc in
            self?.locationManager.handleSimulatedLocation(loc)
        }
    }
}
