import Foundation
import CoreLocation

// MARK: - Application Global Constants & Configuration

enum AppConstants {
    // MARK: - Persistent Storage Keys (UserDefaults)
    
    enum StorageKeys {
        static let hasCompletedOnboarding = "SaferTaxiHasCompletedOnboarding"
        static let savedContacts = "SaferTaxiSavedContacts"
        static let settings = "SaferTaxiSettings"
        static let recentDestinations = "SaferTaxiRecentDestinations"
        static let favorites = "SaferTaxiFavorites"
    }
    
    // MARK: - GPS Speed Thresholds (km/h)
    
    enum SpeedThresholds {
        /// Low speed boundary for dynamic corridor threshold scaling (45 km/h)
        static let lowSpeedKmh: Double = 45.0
        /// High speed boundary for dynamic corridor threshold scaling (80 km/h)
        static let highSpeedKmh: Double = 80.0
        /// Upper limit for classifying stationary/stopped movement (5 km/h)
        static let stationaryKmh: Double = 5.0
        /// Speed threshold for fast-arrival detection (10 km/h)
        static let arrivalSpeedKmh: Double = 10.0
        /// Speed threshold for departure / reset arrival flag (15 km/h)
        static let departureSpeedKmh: Double = 15.0
    }
    
    // MARK: - Spatial Distance Thresholds (meters)
    
    enum DistanceThresholds {
        /// Base off-route threshold at city speeds (500m)
        static let offRouteLowMeters: CLLocationDistance = 500.0
        /// Expanded off-route threshold at highway speeds (1200m)
        static let offRouteHighMeters: CLLocationDistance = 1200.0
        /// Proximity threshold for destination arrival (50m default, 150m at low speed)
        static let arrivalImmediateMeters: CLLocationDistance = 50.0
        static let arrivalApproachMeters: CLLocationDistance = 150.0
        /// Distance from destination to reset arrival notification if vehicle drives away (350m)
        static let departureResetMeters: CLLocationDistance = 350.0
        /// Minimum distance to destination to flag unscheduled stop (40m)
        static let stationaryMinDistanceToDestMeters: CLLocationDistance = 40.0
        /// Dynamic return to route threshold (150m)
        static let onRouteRecoveryMeters: CLLocationDistance = 150.0
    }
    
    // MARK: - Safety Timers & Intervals (seconds)
    
    enum Timeouts {
        /// Unscheduled stop stationary duration before alert (180s = 3 minutes)
        static let stationaryTimeoutSeconds: TimeInterval = 180.0
        /// Route deviation grace period before triggering alert (45 seconds)
        static let routeDeviationGraceSeconds: Int = 45
        /// Periodic ride efficiency Core ML / heuristic evaluation interval (30 seconds)
        static let efficiencyEvaluationIntervalSeconds: TimeInterval = 30.0
        /// Auto-reroute evaluation cooldown (30 seconds)
        static let autoRerouteCooldownSeconds: TimeInterval = 30.0
        /// Route recalculation throttling interval (30 seconds)
        static let routeRecalculationThrottleSeconds: TimeInterval = 30.0
    }
    
    // MARK: - Audio & System Sound IDs
    
    enum SoundIDs {
        /// High-priority safety siren alarm sound ID
        static let alertSiren: UInt32 = 1304
    }
    
    // MARK: - Notification Category Identifiers
    
    enum NotificationCategories {
        static let expirationAlert = "ST_EXPIRATION_ALERT"
        static let emergencySOS = "ST_EMERGENCY_SOS"
    }
    
    // MARK: - Anomaly & Scam Detection Weights
    
    enum AnomalyDetection {
        /// ML-backed anomaly evidence weight per evaluation cycle
        static let mlEvidenceWeight: Double = 1.0
        /// Heuristic-only anomaly evidence weight per evaluation cycle
        static let heuristicEvidenceWeight: Double = 0.6
        /// Normal evaluation decay rate per cycle
        static let normalDecayRate: Double = 0.3
        /// Evidence score threshold to fire inefficient ride alert (~3 ML evaluations or ~5 heuristic evaluations)
        static let evidenceThreshold: Double = 2.5
    }
}

// MARK: - Centralized Notification Names

extension Notification.Name {
    static let arrivedAtDestination = Notification.Name("arrivedAtDestination")
    static let routeDeviationDetected = Notification.Name("routeDeviationDetected")
    static let routeDeviationResolved = Notification.Name("routeDeviationResolved")
    static let unscheduledStopDetected = Notification.Name("unscheduledStopDetected")
    static let inefficientRideDetected = Notification.Name("inefficientRideDetected")
    static let routeAutoAdjusted = Notification.Name("routeAutoAdjusted")
    static let locationDidUpdate = Notification.Name("locationDidUpdate")
    static let alertTapped = Notification.Name("alertTapped")
}
