import Foundation
import CoreLocation
import MapKit
import CoreML

struct RideEfficiencyResult {
    let isInefficient: Bool
    let isCoreMLAnomalous: Bool
    let detourProbability: Double
    let distanceExcessPercent: Int
    let durationExcessPercent: Int
    let sinuosity: Double
    let sinuosityRatio: Double
    let anomalyScore: Double
    let detailsMessage: String
}

enum RideEfficiencyDetector {
    private static var model: RouteAnomalyDetectorV2? = {
        let config = MLModelConfiguration()
        return try? RouteAnomalyDetectorV2(configuration: config)
    }()
    
    /// Calculates Haversine distance in kilometers between two GPS coordinates.
    static func haversineDistanceKm(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) -> Double {
        let lat1 = from.latitude * .pi / 180
        let lon1 = from.longitude * .pi / 180
        let lat2 = to.latitude * .pi / 180
        let lon2 = to.longitude * .pi / 180
        let dlat = lat2 - lat1
        let dlon = lon2 - lon1
        let a = sin(dlat / 2) * sin(dlat / 2) + cos(lat1) * cos(lat2) * sin(dlon / 2) * sin(dlon / 2)
        let c = 2 * atan2(sqrt(a), sqrt(1 - a))
        return 6371.0 * c
    }
    
    /// Evaluates route trajectory using Core ML inference supplemented by spatial heuristics.
    static func evaluate(
        currentPolyline: [CLLocationCoordinate2D],
        cumulativeDistanceMeters: CLLocationDistance,
        initialRouteDistanceMeters: CLLocationDistance,
        elapsedTimeSeconds: TimeInterval,
        initialTravelTimeSeconds: TimeInterval,
        isTrafficDelayed: Bool,
        currentOffRouteDistanceMeters: CLLocationDistance,
        expectedRouteSinuosity: Double = 1.0
    ) -> RideEfficiencyResult {
        let actualKm = cumulativeDistanceMeters / 1000.0
        let expectedKm = max(0.1, initialRouteDistanceMeters / 1000.0)
        let elapsedMins = elapsedTimeSeconds / 60.0
        let expectedMins = max(0.5, initialTravelTimeSeconds / 60.0)
        
        // 25% Trip Progress Gate: Ignore early trip maneuvers (driveway exits, initial U-turns)
        let isEarlyInTrip = (elapsedTimeSeconds < initialTravelTimeSeconds * 0.25) && (cumulativeDistanceMeters < 500)
        if isEarlyInTrip {
            return RideEfficiencyResult(
                isInefficient: false,
                isCoreMLAnomalous: false,
                detourProbability: 0.05,
                distanceExcessPercent: 0,
                durationExcessPercent: 0,
                sinuosity: 1.0,
                sinuosityRatio: 1.0,
                anomalyScore: 0.0,
                detailsMessage: "Trip progress under 25% threshold."
            )
        }
        
        let distanceRatio = actualKm / expectedKm
        let durationRatio = elapsedMins / expectedMins
        
        let distanceExcessPercent = max(0, Int(round((distanceRatio - 1.0) * 100)))
        let durationExcessPercent = max(0, Int(round((durationRatio - 1.0) * 100)))
        
        // Sinuosity (Polyline Length / Direct Displacement)
        var sinuosity: Double = 1.0
        if currentPolyline.count >= 2, let first = currentPolyline.first, let last = currentPolyline.last {
            let directDisplacementKm = haversineDistanceKm(from: first, to: last)
            if directDisplacementKm > 0.05 {
                sinuosity = max(1.0, actualKm / directDisplacementKm)
            } else if actualKm >= 0.5 {
                // Extreme circular / loop detour where vehicle travels >500m but ends up near starting origin
                sinuosity = min(15.0, actualKm / max(0.05, directDisplacementKm))
            }
        }
        
        // Normalize against the planned route's baseline sinuosity
        let sinuosityRatio = sinuosity / max(1.0, expectedRouteSinuosity)
        
        // Feature Engineering for Core ML Inference
        let speedConsistency = (actualKm / max(0.01, elapsedMins / 60.0)) / 20.0
        let logMedianDistance = log1p(expectedKm)
        let dtwRatio = sinuosityRatio > 1.25 ? 1.8 : 1.0
        
        var isCoreMLAnomalous = false
        var detourProbability: Double = 0.05
        
        if let model = self.model {
            do {
                let input = RouteAnomalyDetectorV2Input(
                    distance_ratio: distanceRatio,
                    duration_ratio: durationRatio,
                    sinuosity: sinuosity,
                    sinuosity_ratio: sinuosityRatio,
                    dtw_ratio: dtwRatio,
                    speed_consistency: speedConsistency,
                    log_median_distance: logMedianDistance
                )
                let prediction = try model.prediction(input: input)
                isCoreMLAnomalous = (prediction.is_anomalous == 1)
                detourProbability = prediction.classProbability[1] ?? (isCoreMLAnomalous ? 0.85 : 0.05)
            } catch {
                TripLogger.coreMLPredictionError(error: error.localizedDescription)
            }
        }
        
        // Heuristic Dual Trigger Rule: >35% excess distance AND >30% duration delay (without traffic delay)
        let heuristicTrigger = (distanceRatio > 1.35) && (durationRatio > 1.30) && !isTrafficDelayed
        let isInefficient = (isCoreMLAnomalous && !isTrafficDelayed) || heuristicTrigger
        
        let anomalyScore = isCoreMLAnomalous ? detourProbability : min(1.0, max(0.0, (distanceRatio - 1.0) * 0.7 + (durationRatio - 1.0) * 0.5))
        
        let delayMinutes = max(0, Int(round(elapsedMins - expectedMins)))
        let delayString = delayMinutes > 0 ? " (+\(delayMinutes) min\(delayMinutes == 1 ? "" : "s") delay)" : ""
        let detailsMessage = "Driven \(String(format: "%.1f", actualKm)) km vs \(String(format: "%.1f", expectedKm)) km planned\(delayString)."
        
        return RideEfficiencyResult(
            isInefficient: isInefficient,
            isCoreMLAnomalous: isCoreMLAnomalous,
            detourProbability: detourProbability,
            distanceExcessPercent: distanceExcessPercent,
            durationExcessPercent: durationExcessPercent,
            sinuosity: sinuosity,
            sinuosityRatio: sinuosityRatio,
            anomalyScore: anomalyScore,
            detailsMessage: detailsMessage
        )
    }
}
