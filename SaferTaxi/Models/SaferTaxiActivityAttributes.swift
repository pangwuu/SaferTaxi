import ActivityKit
import Foundation

public struct SaferTaxiActivityAttributes: ActivityAttributes {
    // MARK: - Static Context (constant per trip session)
    public var destinationName: String
    public var tripStartDate: Date
    public var totalPlannedDuration: TimeInterval
    
    // MARK: - Dynamic State
    public struct ContentState: Codable, Hashable {
        public enum TripStatus: String, Codable, Hashable {
            case onRoute
            case deviation
            case unscheduledStop
            case inefficientRoute
            case arrived
            case escalation
            case sos
        }
        
        public var status: TripStatus
        public var tripEndDate: Date          // Drives native OS Text(timerInterval:)
        public var etaDate: Date?             // Estimated arrival time
        public var progressFraction: Double   // 0.0 ... 1.0
        public var offRouteMeters: Double     // Distance deviation in meters
        public var deviationRemainingSeconds: Int // Countdown to auto-SOS when deviating
        
        public init(
            status: TripStatus,
            tripEndDate: Date,
            etaDate: Date? = nil,
            progressFraction: Double = 0.0,
            offRouteMeters: Double = 0.0,
            deviationRemainingSeconds: Int = 30
        ) {
            self.status = status
            self.tripEndDate = tripEndDate
            self.etaDate = etaDate
            self.progressFraction = progressFraction
            self.offRouteMeters = offRouteMeters
            self.deviationRemainingSeconds = deviationRemainingSeconds
        }
    }
    
    public init(destinationName: String, tripStartDate: Date, totalPlannedDuration: TimeInterval) {
        self.destinationName = destinationName
        self.tripStartDate = tripStartDate
        self.totalPlannedDuration = totalPlannedDuration
    }
}
