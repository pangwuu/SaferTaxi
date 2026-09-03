import Foundation
import CoreLocation
import MapKit

// MARK: - AppViewModel Developer Suite & Simulation Testing Helpers

extension AppViewModel {
    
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
