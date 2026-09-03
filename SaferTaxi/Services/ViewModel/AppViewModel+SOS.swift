import Foundation
import CoreLocation
import AVFoundation
import AudioToolbox
import UIKit

// MARK: - AppViewModel Escalation, Emergency SOS & Hardware Safety Operations

extension AppViewModel {
    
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
    
    func stopGraceTimer() {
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
    
    func gracePeriodExpired() {
        stopGraceTimer()
        stopAlarmSound()
        escalationGraceEndTime = nil
        triggerFinalSOS()
    }
    
    func triggerFinalSOS() {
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
    
    func executeDisarmSOSToPreviousState() {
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
    
    func executeDisarmSOSAndResumeTrip(additionalMinutes: Int) {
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
    
    func playAlarmSound() {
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
    
    func stopAlarmSound() {
        alarmLoopTimer?.invalidate()
        alarmLoopTimer = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    @objc func handleAlertTapped() {
        if currentState == .active || currentState == .escalation {
            enterEscalation()
        }
    }
}
