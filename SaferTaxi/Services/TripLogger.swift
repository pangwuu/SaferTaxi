import Foundation
import CoreLocation
import OSLog

/// Centralized, high-visibility debugging and telemetry logger for GPX replay and real-time trip monitoring.
enum TripLogger {
    // MARK: - GPX Simulation Logging
    
    static func gpxLoaded(name: String, trackpointCount: Int) {
        print("📂 [GPX Simulator] Loaded '\(name)' with \(trackpointCount) trackpoints.")
    }
    
    static func gpxStep(index: Int, total: Int, coordinate: CLLocationCoordinate2D, speedKmh: Double) {
        let latStr = String(format: "%.5f", coordinate.latitude)
        let lonStr = String(format: "%.5f", coordinate.longitude)
        let speedStr = String(format: "%.1f", speedKmh)
        print("▶️ [GPX Step \(index + 1)/\(total)] Coord: (\(latStr), \(lonStr)) | Speed: \(speedStr) km/h")
    }
    
    static func gpxFinished() {
        print("🏁 [GPX Simulator] Trajectory playback complete.")
    }
    
    // MARK: - GPS & Location Logging
    
    static func gpsUpdate(
        coordinate: CLLocationCoordinate2D,
        speedKmh: Double,
        cumulativeDistMeters: Double,
        initialRouteDistMeters: Double
    ) {
        let latStr = String(format: "%.5f", coordinate.latitude)
        let lonStr = String(format: "%.5f", coordinate.longitude)
        let speedStr = String(format: "%.1f", speedKmh)
        let cumKm = String(format: "%.2f", cumulativeDistMeters / 1000.0)
        let optKm = String(format: "%.2f", initialRouteDistMeters / 1000.0)
        print("📡 [GPS Update] (\(latStr), \(lonStr)) | Speed: \(speedStr) km/h | Distance: \(cumKm) km / Optimal: \(optKm) km")
    }
    
    // MARK: - Core ML & Efficiency Logging
    
    static func efficiencyEvaluation(
        distRatio: Double,
        durRatio: Double,
        sinuosity: Double,
        isCoreMLAnomalous: Bool,
        confidencePercent: Int,
        isHeuristicTrigger: Bool,
        consecutiveAnomalyPings: Int,
        isAlertFired: Bool
    ) {
        let distStr = String(format: "%.2fx", distRatio)
        let durStr = String(format: "%.2fx", durRatio)
        let sinStr = String(format: "%.2f", sinuosity)
        let mlTag = isCoreMLAnomalous ? "🚨 ANOMALOUS (\(confidencePercent)%)" : "✅ NORMAL (\(confidencePercent)%)"
        let pingsTag = "Pings: \(consecutiveAnomalyPings)/3"
        let alertTag = isAlertFired ? " ⚠️ [SCAM BANNER FIRED]" : ""
        
        print("🧠 [Efficiency ML] Dist: \(distStr) | Dur: \(durStr) | Sinuosity: \(sinStr) | CoreML: \(mlTag) | \(pingsTag)\(alertTag)")
    }
    
    // MARK: - Route Deviation Logging
    
    static func deviationUpdate(
        offRouteMeters: Double,
        isMovingAway: Bool,
        deviationSeconds: Int,
        isAlertFired: Bool
    ) {
        let offStr = String(format: "%.0fm", offRouteMeters)
        let movingTag = isMovingAway ? " (Moving Away from Destination)" : ""
        let alertTag = isAlertFired ? " 🚨 [DEVIATION CHECK-IN TRIGGERED]" : ""
        
        print("⚠️ [Deviation Engine] Off-Route: \(offStr)\(movingTag) | Sustained: \(deviationSeconds)s/45s\(alertTag)")
    }
    
    // MARK: - Trip Lifecycle Logging
    
    static func tripStarted(destination: String, distanceMeters: Double, etaMinutes: Int, bufferMinutes: Int) {
        let distKm = String(format: "%.2f", distanceMeters / 1000.0)
        print("🚕 [Trip Lifecycle] Trip STARTED to '\(destination)' | Distance: \(distKm) km | Expected: \(etaMinutes) min | Safety Buffer: +\(bufferMinutes) min")
    }
    
    static func trafficDelayDetected(addedMinutes: Int, newETA: Date) {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        let timeStr = formatter.string(from: newETA)
        print("🚦 [Trip Lifecycle] TRAFFIC DELAY: +\(addedMinutes) mins added to timer. New ETA: \(timeStr)")
    }
    
    static func tripManualExtension(addedMinutes: Int, newRemainingSeconds: Double) {
        let remMin = Int(newRemainingSeconds / 60)
        print("⏱️ [Trip Lifecycle] User ADDED +\(addedMinutes) min. Total Remaining: \(remMin) min")
    }
    
    static func tripEscalationEntered(graceSeconds: Int) {
        print("🚨 [Trip Lifecycle] ENTERED ESCALATION ALARM! Grace remaining: \(graceSeconds)s")
    }
    
    static func tripSOSTriggered(emergencyNumber: String, contactsCount: Int) {
        print("🆘 [Trip Lifecycle] EMERGENCY SOS ENGAGED! Dialing: \(emergencyNumber) | Contacts: \(contactsCount)")
    }
    
    static func tripEnded(reason: String) {
        print("🏁 [Trip Lifecycle] Trip ENDED. Reason: \(reason)")
    }
}
