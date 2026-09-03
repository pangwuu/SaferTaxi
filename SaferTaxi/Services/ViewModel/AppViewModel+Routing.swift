import Foundation
import CoreLocation
import MapKit
import SwiftUI

// MARK: - AppViewModel Routing & Trip Lifecycle Operations

extension AppViewModel {
    
    func selectDestination(_ name: String, coordinate: CLLocationCoordinate2D) {
        self.destinationName = name
        self.destinationCoordinate = coordinate
        
        // Cancel any pending in-flight calculations and clear stale route state
        locationManager.cancelActiveRouteCalculations()
        locationManager.currentETA = nil
        locationManager.currentRoute = nil
        locationManager.initialETA = nil
        locationManager.tollFreeRoute = nil
        locationManager.tollFreeETA = nil
        locationManager.routeError = nil
        locationManager.approvedRoutes = []
        locationManager.approvedPolylines = []
        
        locationManager.destinationCoordinate = coordinate
        locationManager.recalculateRouteAndETA(force: true)
        
        addRecentDestination(name: name, coordinate: coordinate)
    }
    
    func clearSelectedDestination() {
        guard currentState != .active else { return }
        self.destinationName = ""
        self.destinationCoordinate = nil
        locationManager.cancelActiveRouteCalculations()
        locationManager.destinationCoordinate = nil
        locationManager.currentRoute = nil
        locationManager.currentETA = nil
        locationManager.initialETA = nil
        locationManager.tollFreeRoute = nil
        locationManager.tollFreeETA = nil
        locationManager.approvedRoutes = []
        locationManager.approvedPolylines = []
        locationManager.routeError = nil
        locationManager.isCalculatingRoute = false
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
            locationManager.hasRealRouteBaseline = true
            let dispKm = RideEfficiencyDetector.haversineDistanceKm(from: coord, to: destinationCoordinate ?? coord)
            let routeKm = route.distance / 1000.0
            locationManager.expectedRouteSinuosity = dispKm > 0.05 ? max(1.0, routeKm / dispKm) : 1.0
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
        
        // Auto-prompt trip sharing with emergency contacts if enabled
        if settings.autoPromptShareOnTripStart {
            shareTripWithEmergencyContacts()
        }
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
        
        self.showShareSheet = false
        self.shareSheetItems = []
        
        self.routeAdjustedDismissTask?.cancel()
        self.routeAdjustedDismissTask = nil
        self.routeAdjustedToastMessage = nil
        
        LiveActivityManager.shared.endActivity(status: .onRoute)
        TripLogger.tripEnded(reason: "Completed or Cleaned Up")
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
    
    // MARK: - Route Notification Observers
    
    @objc func handleRouteDeviationResolved() {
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
    
    @objc func handleArrivalAtDestination() {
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
    
    @objc func handleRouteDeviationDetected() {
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
    
    @objc func handleUnscheduledStopDetected() {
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
    
    @objc func handleInefficientRideDetected(_ notification: Notification) {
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
    
    @objc func handleRouteAutoAdjusted(_ notification: Notification) {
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
    
    // MARK: - Trip Sharing Operations
    
    private func presentSharePayload(_ message: String, forceShareSheet: Bool) {
        let hasContacts = !contactsManager.savedContacts.isEmpty
        let canSendSMS = SMSComposerView.canSendText
        
        if forceShareSheet || !hasContacts || !canSendSMS {
            self.shareSheetItems = [message]
            self.showShareSheet = true
        } else {
            self.smsRecipients = contactsManager.savedContacts.map { $0.phoneNumber }
            self.smsBody = message
            self.showSMSComposer = true
        }
    }
    
    func shareTripWithEmergencyContacts(forceShareSheet: Bool = false) {
        let eta = locationManager.currentETA ?? targetETA ?? Date().addingTimeInterval(remainingTime > 0 ? remainingTime : 900)
        let message = TripSharingManager.generateTripDepartureMessage(
            destination: destinationName,
            destinationCoordinate: destinationCoordinate,
            eta: eta,
            safetyBufferMinutes: settings.safetyBufferMinutes,
            originCoordinate: locationManager.currentLocation?.coordinate,
            originAddress: currentStreetAddress.isEmpty ? nil : currentStreetAddress,
            includeGoogleMaps: settings.includeGoogleMapsFallbackLink
        )
        presentSharePayload(message, forceShareSheet: forceShareSheet)
    }
    
    func shareLiveETAWithContacts(forceShareSheet: Bool = false) {
        let eta = locationManager.currentETA ?? targetETA ?? Date().addingTimeInterval(remainingTime > 0 ? remainingTime : 900)
        let message = TripSharingManager.generateLiveETAMessage(
            destination: destinationName,
            destinationCoordinate: destinationCoordinate,
            eta: eta,
            currentLocation: locationManager.currentLocation?.coordinate,
            includeGoogleMaps: settings.includeGoogleMapsFallbackLink
        )
        presentSharePayload(message, forceShareSheet: forceShareSheet)
    }
    
    func shareSafeArrivalWithContacts(forceShareSheet: Bool = false) {
        let message = TripSharingManager.generateArrivalConfirmationMessage(
            destination: destinationName,
            arrivalTime: Date()
        )
        presentSharePayload(message, forceShareSheet: forceShareSheet)
    }
}
