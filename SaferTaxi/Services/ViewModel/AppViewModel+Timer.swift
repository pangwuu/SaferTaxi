import Foundation
import CoreLocation
import SwiftUI

// MARK: - AppViewModel Timer Management & Wall-Clock Synchronization

extension AppViewModel {
    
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
    
    func startTripTimer() {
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
                
                self.locationManager.checkStationaryTimeout()
                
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
    
    func stopTripTimer() {
        tripTimer?.invalidate()
        tripTimer = nil
    }
    
    func updateDisplayTimerString() {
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
    
    func tripTimerExpired() {
        stopTripTimer()
        enterEscalation()
    }
    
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
}
