import Foundation
import CoreLocation

/// Centralized telemetry logger (disabled in release).
enum TripLogger {
    static func gpxLoaded(name: String, trackpointCount: Int) {}
    static func gpxStep(index: Int, total: Int, coordinate: CLLocationCoordinate2D, speedKmh: Double) {}
    static func gpxFinished() {}
    static func gpsUpdate(coordinate: CLLocationCoordinate2D, speedKmh: Double, cumulativeDistMeters: Double, initialRouteDistMeters: Double) {}
    static func efficiencyEvaluation(distRatio: Double, durRatio: Double, sinuosity: Double, isCoreMLAnomalous: Bool, confidencePercent: Int, isHeuristicTrigger: Bool, anomalyEvidenceScore: Double, isAlertFired: Bool) {}
    static func coreMLPredictionError(error: String) {}
    static func deviationUpdate(offRouteMeters: Double, isMovingAway: Bool, deviationSeconds: Int, isAlertFired: Bool) {}
    static func tripStarted(destination: String, distanceMeters: Double, etaMinutes: Int, bufferMinutes: Int) {}
    static func tripManualExtension(addedMinutes: Int, newRemainingSeconds: Double) {}
    static func tripEscalationEntered(graceSeconds: Int) {}
    static func tripSOSTriggered(emergencyNumber: String, contactsCount: Int) {}
    static func tripEnded(reason: String) {}
}
