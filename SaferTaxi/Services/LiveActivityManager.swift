import Foundation
import ActivityKit
import Observation

@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    
    private var currentActivity: Activity<SaferTaxiActivityAttributes>?
    
    private init() {}
    
    // MARK: - Activity Lifecycle
    
    func startActivity(
        destination: String,
        tripEndDate: Date,
        totalPlannedDuration: TimeInterval,
        etaDate: Date?
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return
        }
        
        // End any pre-existing dangling activities
        endActivity(status: .onRoute)
        
        let attributes = SaferTaxiActivityAttributes(
            destinationName: destination,
            tripStartDate: Date(),
            totalPlannedDuration: totalPlannedDuration
        )
        
        let remainingSeconds = max(0, tripEndDate.timeIntervalSince(Date()))
        let isOverHour = remainingSeconds >= 3600
        let formattedRemainingTime: String = {
            if remainingSeconds >= 3600 {
                let hours = min(99, Int(remainingSeconds) / 3600)
                let minutes = (Int(remainingSeconds) % 3600) / 60
                return String(format: "%02d:%02d", hours, minutes)
            } else {
                let minutes = Int(remainingSeconds) / 60
                let seconds = Int(remainingSeconds) % 60
                return String(format: "%02d:%02d", minutes, seconds)
            }
        }()
        
        let initialContentState = SaferTaxiActivityAttributes.ContentState(
            status: .onRoute,
            tripEndDate: tripEndDate,
            etaDate: etaDate,
            progressFraction: 1.0,
            offRouteMeters: 0.0,
            deviationRemainingSeconds: 30,
            formattedRemainingTime: formattedRemainingTime,
            isOverHour: isOverHour
        )
        
        do {
            let activity = try Activity<SaferTaxiActivityAttributes>.request(
                attributes: attributes,
                content: .init(state: initialContentState, staleDate: tripEndDate.addingTimeInterval(300)),
                pushType: nil
            )
            self.currentActivity = activity
        } catch {
            // ActivityKit request failed (e.g. system activity limits reached)
        }
    }
    
    func updateActivity(
        status: SaferTaxiActivityAttributes.ContentState.TripStatus,
        tripEndDate: Date,
        etaDate: Date?,
        progressFraction: Double,
        offRouteMeters: Double,
        deviationRemainingSeconds: Int = 30
    ) {
        guard let activity = currentActivity else { return }
        
        let remainingSeconds = max(0, tripEndDate.timeIntervalSince(Date()))
        let isOverHour = remainingSeconds >= 3600
        let formattedRemainingTime: String = {
            if remainingSeconds >= 3600 {
                let hours = min(99, Int(remainingSeconds) / 3600)
                let minutes = (Int(remainingSeconds) % 3600) / 60
                return String(format: "%02d:%02d", hours, minutes)
            } else {
                let minutes = Int(remainingSeconds) / 60
                let seconds = Int(remainingSeconds) % 60
                return String(format: "%02d:%02d", minutes, seconds)
            }
        }()
        
        let updatedState = SaferTaxiActivityAttributes.ContentState(
            status: status,
            tripEndDate: tripEndDate,
            etaDate: etaDate,
            progressFraction: progressFraction,
            offRouteMeters: offRouteMeters,
            deviationRemainingSeconds: deviationRemainingSeconds,
            formattedRemainingTime: formattedRemainingTime,
            isOverHour: isOverHour
        )
        
        Task {
            await activity.update(.init(state: updatedState, staleDate: tripEndDate.addingTimeInterval(300)))
        }
    }
    
    func endActivity(status: SaferTaxiActivityAttributes.ContentState.TripStatus = .onRoute) {
        guard let activity = currentActivity else { return }
        
        let finalState = SaferTaxiActivityAttributes.ContentState(
            status: status,
            tripEndDate: Date(),
            etaDate: nil,
            progressFraction: 0.0,
            offRouteMeters: 0.0,
            deviationRemainingSeconds: 0
        )
        
        Task {
            await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
        }
        self.currentActivity = nil
    }
    
    func cleanupStaleActivities() {
        Task {
            for activity in Activity<SaferTaxiActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            self.currentActivity = nil
        }
    }
}
