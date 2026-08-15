import Foundation
import CoreLocation

class GPXTrajectorySimulator {
    static let shared = GPXTrajectorySimulator()
    
    private var timer: Timer?
    private var currentIndex = 0
    private var currentTrajectory: [CLLocationCoordinate2D] = []
    private var locationHandler: ((CLLocation) -> Void)?
    
    /// Sample coordinates starting from Sydney Opera House towards Town Hall (Normal Optimal Path)
    static let normalTrajectory: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
        CLLocationCoordinate2D(latitude: -33.8585, longitude: 151.2140),
        CLLocationCoordinate2D(latitude: -33.8600, longitude: 151.2130),
        CLLocationCoordinate2D(latitude: -33.8615, longitude: 151.2120),
        CLLocationCoordinate2D(latitude: -33.8630, longitude: 151.2110),
        CLLocationCoordinate2D(latitude: -33.8645, longitude: 151.2100),
        CLLocationCoordinate2D(latitude: -33.8660, longitude: 151.2090),
        CLLocationCoordinate2D(latitude: -33.8675, longitude: 151.2080),
        CLLocationCoordinate2D(latitude: -33.8690, longitude: 151.2075),
        CLLocationCoordinate2D(latitude: -33.8705, longitude: 151.2070),
        CLLocationCoordinate2D(latitude: -33.8720, longitude: 151.2068),
        CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
    ]
    
    /// Sample coordinates taking a massive 60% detour out to Pyrmont & Darling Harbour before Town Hall
    static let maliciousDetourTrajectory: [CLLocationCoordinate2D] = [
        CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
        // Driving opposite/west out to Barangaroo & Pyrmont (detour loop)
        CLLocationCoordinate2D(latitude: -33.8580, longitude: 151.2050),
        CLLocationCoordinate2D(latitude: -33.8600, longitude: 151.1980),
        CLLocationCoordinate2D(latitude: -33.8630, longitude: 151.1930),
        CLLocationCoordinate2D(latitude: -33.8660, longitude: 151.1910),
        CLLocationCoordinate2D(latitude: -33.8700, longitude: 151.1920),
        CLLocationCoordinate2D(latitude: -33.8730, longitude: 151.1940),
        CLLocationCoordinate2D(latitude: -33.8760, longitude: 151.1980),
        CLLocationCoordinate2D(latitude: -33.8780, longitude: 151.2020),
        CLLocationCoordinate2D(latitude: -33.8760, longitude: 151.2050),
        CLLocationCoordinate2D(latitude: -33.8745, longitude: 151.2060),
        CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
    ]
    
    func startSimulation(name: String = "Synthetic Trajectory", trajectory: [CLLocationCoordinate2D], onLocationUpdate: @escaping (CLLocation) -> Void) {
        stopSimulation()
        
        self.currentTrajectory = trajectory
        self.currentIndex = 0
        self.locationHandler = onLocationUpdate
        
        TripLogger.gpxLoaded(name: name, trackpointCount: trajectory.count)
        
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.currentIndex < self.currentTrajectory.count {
                let coord = self.currentTrajectory[self.currentIndex]
                let speed: CLLocationSpeed = 12.0 // ~43.2 km/h
                let location = CLLocation(
                    coordinate: coord,
                    altitude: 10,
                    horizontalAccuracy: 5,
                    verticalAccuracy: 5,
                    course: 180,
                    speed: speed,
                    timestamp: Date()
                )
                
                TripLogger.gpxStep(
                    index: self.currentIndex,
                    total: self.currentTrajectory.count,
                    coordinate: coord,
                    speedKmh: speed * 3.6
                )
                
                self.locationHandler?(location)
                self.currentIndex += 1
            } else {
                TripLogger.gpxFinished()
                self.stopSimulation()
            }
        }
    }
    
    func loadAndReplayGPX(url: URL, onLocationUpdate: @escaping (CLLocation) -> Void) {
        let coords = GPXParserService.parse(url: url)
        if !coords.isEmpty {
            startSimulation(name: url.lastPathComponent, trajectory: coords, onLocationUpdate: onLocationUpdate)
        }
    }
    
    func stopSimulation() {
        timer?.invalidate()
        timer = nil
        currentIndex = 0
        currentTrajectory = []
        locationHandler = nil
    }
}
