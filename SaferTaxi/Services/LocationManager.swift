import Foundation
import CoreLocation
import MapKit
import Observation

@Observable
class LocationManager: NSObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    
    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var currentLocation: CLLocation?
    
    // Active trip routing details
    var destinationCoordinate: CLLocationCoordinate2D? {
        didSet {
            consecutiveRouteFailures = 0
            hasNotifiedArrival = false
            initialExpectedTravelTime = nil
            isRouteDeviated = false
            deviationStartTime = nil
            lastDistanceToDestination = nil
            routeHistory = []
            currentOffRouteDistance = 0
            stationaryStartTime = nil
            isUnscheduledStopDetected = false
            cumulativeDistanceTraveled = 0
            lastLocationForDistance = nil
            isInefficientRideDetected = false
            inefficientRideDetails = ""
            initialRouteDistance = 0
            tripStartTime = nil
            currentGPSPolyline = []
            consecutiveAnomalyPings = 0
            approvedRoutes = []
            approvedPolylines = []
            smoothedSpeedKmh = 0.0
        }
    }
    var currentRoute: MKRoute?
    var approvedRoutes: [MKRoute] = []
    var approvedPolylines: [MKPolyline] = []
    var routeHistory: [MKRoute] = []
    var currentOffRouteDistance: CLLocationDistance = 0
    var smoothedSpeedKmh: Double = 0.0
    private var lastAutoRerouteEvaluationTime: Date = .distantPast
    
    var dynamicOffRouteThreshold: CLLocationDistance {
        if smoothedSpeedKmh <= 45.0 {
            return 500.0
        } else if smoothedSpeedKmh >= 80.0 {
            return 1200.0
        } else {
            let factor = (smoothedSpeedKmh - 45.0) / (80.0 - 45.0)
            return 500.0 + (factor * 700.0)
        }
    }
    
    var initialETA: Date?
    var currentETA: Date?
    var isCalculatingRoute = false
    var routeError: String? = nil
    
    // Toll-free route support
    var tollFreeRoute: MKRoute?
    var tollFreeETA: Date?
    
    // Route calculation retry tracking
    var consecutiveRouteFailures: Int = 0
    let maxRouteRetries: Int = 3
    
    // Arrival proximity tracking
    var hasNotifiedArrival: Bool = false
    
    // Route deviation & moving away tracking
    var isRouteDeviated: Bool = false
    var deviationStartTime: Date? = nil
    var minDistanceToDestination: CLLocationDistance? = nil
    var movingAwayStartTime: Date? = nil
    var simulationSpeedMultiplier: Double = 1.0
    private var lastDistanceToDestination: CLLocationDistance? = nil
    
    // Unscheduled stop tracking
    var stationaryStartTime: Date? = nil
    var isUnscheduledStopDetected: Bool = false
    
    // Inefficient ride / fare scam tracking
    var cumulativeDistanceTraveled: CLLocationDistance = 0
    private var lastLocationForDistance: CLLocation? = nil
    private var lastLocationForPolyline: CLLocation? = nil
    var isInefficientRideDetected: Bool = false
    var inefficientRideDetails: String = ""
    var initialRouteDistance: CLLocationDistance = 0
    var tripStartTime: Date? = nil
    var currentGPSPolyline: [CLLocationCoordinate2D] = []
    var consecutiveAnomalyPings: Int = 0
    
    // Locked Baseline Route (Does not change on recalculation)
    var originalRoute: MKRoute? = nil
    var originalPolyline: MKPolyline? = nil
    
    var isLocationAvailable: Bool {
        authorizationStatus != .denied && authorizationStatus != .restricted && currentLocation != nil
    }
    
    // Energy Optimization Tracking
    private var lastEfficiencyEvaluationTime: Date = .distantPast
    private var stationaryCheckTimer: Timer?
    
    override init() {
        super.init()
        locationManager.delegate = self
        configureForIdle()
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.showsBackgroundLocationIndicator = true
        locationManager.pausesLocationUpdatesAutomatically = false
        self.authorizationStatus = locationManager.authorizationStatus
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshAuthorizationStatus),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }
    
    // MARK: - Adaptive Location Modes
    
    func configureForActiveTrip() {
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 8.0
        locationManager.activityType = .automotiveNavigation
        startStationaryMonitoringTimer()
    }
    
    func configureForIdle() {
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 50.0
        locationManager.activityType = .other
        stopStationaryMonitoringTimer()
    }
    
    private func startStationaryMonitoringTimer() {
        stopStationaryMonitoringTimer()
        stationaryCheckTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkStationaryTimeout()
        }
    }
    
    private func stopStationaryMonitoringTimer() {
        stationaryCheckTimer?.invalidate()
        stationaryCheckTimer = nil
    }
    
    private func checkStationaryTimeout() {
        guard let startTime = stationaryStartTime, !isUnscheduledStopDetected else { return }
        if (Date().timeIntervalSince(startTime) * simulationSpeedMultiplier) >= 180 {
            isUnscheduledStopDetected = true
            NotificationCenter.default.post(name: .unscheduledStopDetected, object: nil)
        }
    }
    
    func acknowledgeUnscheduledStop() {
        stationaryStartTime = Date()
        isUnscheduledStopDetected = false
    }
    
    @objc func refreshAuthorizationStatus() {
        DispatchQueue.main.async {
            self.authorizationStatus = self.locationManager.authorizationStatus
            if self.authorizationStatus == .authorizedAlways || self.authorizationStatus == .authorizedWhenInUse {
                self.locationManager.startUpdatingLocation()
            }
        }
    }
    
    func requestPermissions() {
        if authorizationStatus == .notDetermined {
            locationManager.requestAlwaysAuthorization()
        } else if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .denied || authorizationStatus == .restricted {
            openAppSettings()
        }
    }
    
    func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
    
    func startUpdatingLocation() {
        locationManager.startUpdatingLocation()
    }
    
    func stopUpdatingLocation() {
        locationManager.stopUpdatingLocation()
        resetTripState()
        configureForIdle()
    }
    
    func resetTripState() {
        currentGPSPolyline = []
        cumulativeDistanceTraveled = 0
        lastLocationForDistance = nil
        lastLocationForPolyline = nil
        currentOffRouteDistance = 0
        initialRouteDistance = 0
        tripStartTime = nil
        stationaryStartTime = nil
        isUnscheduledStopDetected = false
        deviationStartTime = nil
        isRouteDeviated = false
        minDistanceToDestination = nil
        movingAwayStartTime = nil
        lastDistanceToDestination = nil
        consecutiveAnomalyPings = 0
        isInefficientRideDetected = false
        inefficientRideDetails = ""
        hasNotifiedArrival = false
        lastExpectedTravelTime = nil
        initialExpectedTravelTime = nil
        initialETA = nil
        lastRecalculationTime = Date.distantPast
        lastEfficiencyEvaluationTime = Date.distantPast
        lastAutoRerouteEvaluationTime = Date.distantPast
        originalRoute = nil
        originalPolyline = nil
        approvedRoutes = []
        approvedPolylines = []
        smoothedSpeedKmh = 0.0
        isGPXSimulationActive = false
        stopStationaryMonitoringTimer()
    }
    
    var isGPXSimulationActive: Bool = false
    
    // CLLocationManagerDelegate
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        refreshAuthorizationStatus()
    }
    
    func handleSimulatedLocation(_ location: CLLocation) {
        processLocationUpdate(location)
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !isGPXSimulationActive else { return } // Prevent physical GPS from clashing with GPX simulation
        guard let location = locations.last else { return }
        processLocationUpdate(location)
    }
    
    private func processLocationUpdate(_ location: CLLocation) {
        self.currentLocation = location
        
        if let dest = destinationCoordinate {
            let destLocation = CLLocation(latitude: dest.latitude, longitude: dest.longitude)
            if !hasNotifiedArrival {
                if location.distance(from: destLocation) <= 200 {
                    hasNotifiedArrival = true
                    NotificationCenter.default.post(name: .arrivedAtDestination, object: nil)
                }
            }
            
            // Accumulate actual driving distance & polyline (filter small jitter < 8m from polyline to save GPU vertices)
            if let lastDist = lastLocationForDistance {
                let delta = location.distance(from: lastDist)
                if delta > 1 && delta < 600 {
                    cumulativeDistanceTraveled += delta
                    lastLocationForDistance = location
                }
            } else {
                lastLocationForDistance = location
            }
            
            if let lastPoly = lastLocationForPolyline {
                if location.distance(from: lastPoly) >= 8.0 {
                    currentGPSPolyline.append(location.coordinate)
                    lastLocationForPolyline = location
                }
            } else {
                currentGPSPolyline.append(location.coordinate)
                lastLocationForPolyline = location
            }
            
            if tripStartTime == nil {
                tripStartTime = Date()
            }
            
            // Track initial optimal distance if set
            if initialRouteDistance == 0 {
                initialRouteDistance = currentRoute?.distance ?? 2000.0
            }
            
            // Log GPS Location Telemetry
            let speedKmh = location.speed > 0 ? location.speed * 3.6 : 0.0
            TripLogger.gpsUpdate(
                coordinate: location.coordinate,
                speedKmh: speedKmh,
                cumulativeDistMeters: cumulativeDistanceTraveled,
                initialRouteDistMeters: initialRouteDistance
            )
            
            // Evaluate Core ML & Heuristic Efficiency (throttled to every 10 seconds or on GPX simulation)
            let shouldEvaluateEfficiency = isGPXSimulationActive || Date().timeIntervalSince(lastEfficiencyEvaluationTime) >= 10.0
            if initialRouteDistance > 100, let startTime = tripStartTime, shouldEvaluateEfficiency {
                lastEfficiencyEvaluationTime = Date()
                let elapsedTime = Date().timeIntervalSince(startTime) * simulationSpeedMultiplier
                let initialTime = initialExpectedTravelTime ?? currentRoute?.expectedTravelTime ?? 600
                
                let isTrafficDelayed: Bool = {
                    guard let cur = currentETA, let initETA = initialETA else { return false }
                    return cur.timeIntervalSince(initETA) >= etaDelayThreshold
                }()
                
                let eval = RideEfficiencyDetector.evaluate(
                    currentPolyline: currentGPSPolyline,
                    cumulativeDistanceMeters: cumulativeDistanceTraveled,
                    initialRouteDistanceMeters: initialRouteDistance,
                    elapsedTimeSeconds: elapsedTime,
                    initialTravelTimeSeconds: initialTime,
                    isTrafficDelayed: isTrafficDelayed,
                    currentOffRouteDistanceMeters: currentOffRouteDistance
                )
                
                var willFireScamAlert = false
                if eval.isInefficient {
                    consecutiveAnomalyPings += 1
                    if consecutiveAnomalyPings >= 3 && !isInefficientRideDetected {
                        willFireScamAlert = true
                        isInefficientRideDetected = true
                        inefficientRideDetails = eval.detailsMessage
                        NotificationCenter.default.post(
                            name: .inefficientRideDetected,
                            object: nil,
                            userInfo: ["details": eval.detailsMessage]
                        )
                    }
                } else {
                    consecutiveAnomalyPings = max(0, consecutiveAnomalyPings - 1)
                }
                
                let actualKm = cumulativeDistanceTraveled / 1000.0
                let expectedKm = max(0.1, initialRouteDistance / 1000.0)
                let elapsedMin = elapsedTime / 60.0
                let expectedMin = max(0.5, initialTime / 60.0)
                
                TripLogger.efficiencyEvaluation(
                    distRatio: actualKm / expectedKm,
                    durRatio: elapsedMin / expectedMin,
                    sinuosity: eval.sinuosity,
                    isCoreMLAnomalous: eval.isCoreMLAnomalous,
                    confidencePercent: Int(eval.detourProbability * 100),
                    isHeuristicTrigger: eval.isInefficient,
                    consecutiveAnomalyPings: consecutiveAnomalyPings,
                    isAlertFired: willFireScamAlert
                )
            }
            
            // Update 15-second EMA smoothed speed
            if smoothedSpeedKmh == 0.0 {
                smoothedSpeedKmh = speedKmh
            } else if speedKmh > 0 {
                smoothedSpeedKmh = (0.15 * speedKmh) + (0.85 * smoothedSpeedKmh)
            }
            
            // Route deviation spatial checks against approved multi-route corridor bundle
            var polylines = approvedPolylines
            if polylines.isEmpty {
                if let poly = originalPolyline ?? originalRoute?.polyline ?? currentRoute?.polyline {
                    polylines = [poly]
                }
            }
            if !polylines.isEmpty {
                currentOffRouteDistance = RouteDeviationDetector.minDistance(from: location.coordinate, to: polylines)
            } else {
                currentOffRouteDistance = 0
            }
            
            // Unscheduled stop tracking (speed < 5 km/h for 3 mins continuous when >200m from destination)
            let distToDest = location.distance(from: destLocation)
            if speedKmh < 5.0 && distToDest > 200 {
                if stationaryStartTime == nil {
                    stationaryStartTime = Date()
                }
                checkStationaryTimeout()
            } else {
                stationaryStartTime = nil
                isUnscheduledStopDetected = false
            }
            
            // Track closest distance to destination achieved so far
            if minDistanceToDestination == nil || distToDest < minDistanceToDestination! {
                minDistanceToDestination = distToDest
            }
            
            // Moving away detection: distance has increased > 150m from closest point reached
            let isMovingAway = (minDistanceToDestination != nil) && (distToDest > minDistanceToDestination! + 150.0)
            let isOffRoute = currentOffRouteDistance > dynamicOffRouteThreshold
            let isDeviating = isMovingAway || isOffRoute
            
            var willFireDeviationAlert = false
            var deviationSeconds = 0
            
            if isDeviating {
                if deviationStartTime == nil {
                    deviationStartTime = Date()
                } else if let startTime = deviationStartTime {
                    deviationSeconds = Int(Date().timeIntervalSince(startTime) * simulationSpeedMultiplier)
                    if deviationSeconds >= 45 && !isRouteDeviated {
                        willFireDeviationAlert = true
                        isRouteDeviated = true
                        NotificationCenter.default.post(name: .routeDeviationDetected, object: nil)
                    }
                }
                
                // Dynamic Auto-Reroute Check (Option 2 & Convergence Gate)
                // When off-route without moving away from destination, attempt quiet dynamic rerouting
                if isOffRoute && !isMovingAway && Date().timeIntervalSince(lastAutoRerouteEvaluationTime) >= 30.0 {
                    evaluateDynamicReroute(from: location.coordinate, to: destLocation.coordinate, currentDistToDest: distToDest)
                }
            } else if currentOffRouteDistance < 200.0 && !isMovingAway {
                // Only reset when vehicle has genuinely returned to the planned route
                deviationStartTime = nil
            }
            
            if currentOffRouteDistance > 100 || isMovingAway {
                TripLogger.deviationUpdate(
                    offRouteMeters: currentOffRouteDistance,
                    isMovingAway: isMovingAway,
                    deviationSeconds: deviationSeconds,
                    isAlertFired: willFireDeviationAlert
                )
            }
            
            recalculateRouteAndETA()
        }
    }
    
    private func evaluateDynamicReroute(from currentCoord: CLLocationCoordinate2D, to destCoord: CLLocationCoordinate2D, currentDistToDest: CLLocationDistance) {
        lastAutoRerouteEvaluationTime = Date()
        
        // Capture minDistanceToDestination at call time so async closure has consistent snapshot
        let capturedMinDist = self.minDistanceToDestination
        
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: currentCoord))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destCoord))
        request.transportType = .automobile
        request.requestsAlternateRoutes = true
        
        let directions = MKDirections(request: request)
        directions.calculate { [weak self] response, error in
            guard let self = self, let routes = response?.routes, let bestNewRoute = routes.first else { return }
            DispatchQueue.main.async {
                let newTravelTime = bestNewRoute.expectedTravelTime
                let initialDuration = self.initialExpectedTravelTime ?? 600.0
                let maxAllowedIncrease = initialDuration * 0.15 // 15% of initial trip duration
                
                let oldETA = self.currentETA ?? Date().addingTimeInterval(initialDuration)
                let newETA = Date().addingTimeInterval(newTravelTime)
                let etaDelta = newETA.timeIntervalSince(oldETA)
                
                // Use captured snapshot: vehicle is converging if current dist <= snapshot min + 100m
                let isConverging = capturedMinDist != nil && currentDistToDest <= (capturedMinDist! + 100.0)
                let isAcceptableEta = etaDelta <= max(180, maxAllowedIncrease)
                
                if (isAcceptableEta || isConverging) && !self.isRouteDeviated {
                    let topRoutes = Array(routes.prefix(3))
                    self.approvedRoutes = topRoutes
                    self.approvedPolylines = topRoutes.map { $0.polyline }
                    self.originalRoute = bestNewRoute
                    self.originalPolyline = bestNewRoute.polyline
                    self.currentRoute = bestNewRoute
                    self.currentETA = newETA
                    self.currentOffRouteDistance = 0
                    self.deviationStartTime = nil
                    self.consecutiveAnomalyPings = 0
                    
                    let deltaMinutes = max(0, Int(round(etaDelta / 60.0)))
                    NotificationCenter.default.post(
                        name: .routeAutoAdjusted,
                        object: nil,
                        userInfo: [
                            "newRoute": bestNewRoute,
                            "newETA": newETA,
                            "deltaMinutes": deltaMinutes
                        ]
                    )
                }
            }
        }
    }
    
    func calculateRoute(to destination: CLLocationCoordinate2D, avoidTolls: Bool = false, completion: @escaping (MKRoute?, Date?, Error?) -> Void) {
        let currentLoc = currentLocation ?? CLLocation(latitude: -33.8688, longitude: 151.2093)
        
        if !avoidTolls {
            isCalculatingRoute = true
        }
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: currentLoc.coordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.transportType = .automobile
        request.requestsAlternateRoutes = true
        if avoidTolls {
            if #available(iOS 18.0, *) {
                request.tollPreference = .avoid
            }
        }
        
        let directions = MKDirections(request: request)
        directions.calculate { [weak self] response, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if !avoidTolls {
                    self.isCalculatingRoute = false
                }
                
                if let routes = response?.routes, !routes.isEmpty {
                    let topRoutes = Array(routes.prefix(3))
                    // Only populate approved corridor bundle on initial route calculation,
                    // not on periodic recalculations (which would discard the original corridors)
                    if !avoidTolls && self.approvedRoutes.isEmpty {
                        self.approvedRoutes = topRoutes
                        self.approvedPolylines = topRoutes.map { $0.polyline }
                    }
                    let primaryRoute = topRoutes[0]
                    let eta = Date().addingTimeInterval(primaryRoute.expectedTravelTime)
                    completion(primaryRoute, eta, nil)
                } else {
                    completion(nil, nil, error ?? NSError(domain: "LocationManager", code: -2, userInfo: [NSLocalizedDescriptionKey: "No routes found"]))
                }
            }
        }
    }
    
    private var lastRecalculationTime = Date.distantPast
    private var lastExpectedTravelTime: TimeInterval?
    var initialExpectedTravelTime: TimeInterval?
    
    var etaDelayThreshold: TimeInterval = 60
    
    func recalculateRouteAndETA(force: Bool = false, isAcceptedDetour: Bool = false) {
        guard let dest = destinationCoordinate else { return }
        if !force && consecutiveRouteFailures >= maxRouteRetries {
            return
        }
        if !force && currentETA != nil && Date().timeIntervalSince(lastRecalculationTime) < 30 {
            return
        }
        lastRecalculationTime = Date()
        
        // Default route
        calculateRoute(to: dest) { [weak self] route, eta, error in
            guard let self = self else { return }
            if let route = route, let eta = eta {
                if let oldRoute = self.currentRoute, oldRoute !== route {
                    if !self.routeHistory.contains(where: { $0 === oldRoute }) {
                        self.routeHistory.append(oldRoute)
                    }
                }
                // Lock or Re-anchor original route baseline on accepted detour
                if isAcceptedDetour || self.originalRoute == nil {
                    self.originalRoute = route
                    self.originalPolyline = route.polyline
                    self.initialRouteDistance = self.cumulativeDistanceTraveled + route.distance
                    self.initialExpectedTravelTime = route.expectedTravelTime
                    if let loc = self.currentLocation {
                        self.minDistanceToDestination = loc.distance(from: CLLocation(latitude: dest.latitude, longitude: dest.longitude))
                    }
                    self.isRouteDeviated = false
                    self.deviationStartTime = nil
                    self.movingAwayStartTime = nil
                    self.currentOffRouteDistance = 0
                    self.consecutiveAnomalyPings = 0
                }
                self.currentRoute = route
                self.routeError = nil
                self.consecutiveRouteFailures = 0
                
                // Option A: Suppress traffic delay timer extensions whenever off-route > 300m OR when moving away
                let isMovingAwayNow = (self.minDistanceToDestination != nil) && (self.currentLocation != nil) && (self.currentLocation!.distance(from: CLLocation(latitude: dest.latitude, longitude: dest.longitude)) > self.minDistanceToDestination! + 150.0)
                let isOffRouteOrDiverging = self.isRouteDeviated || isMovingAwayNow || self.currentOffRouteDistance > 300.0
                
                if !isOffRouteOrDiverging {
                    // Compare remaining expected driving duration to detect ACTUAL traffic delays
                    var didFireIncremental = false
                    if let prevTravelTime = self.lastExpectedTravelTime, route.expectedTravelTime > prevTravelTime + self.etaDelayThreshold {
                        let durationIncrease = route.expectedTravelTime - prevTravelTime
                        didFireIncremental = true
                        NotificationCenter.default.post(
                            name: .etaDelayed,
                            object: nil,
                            userInfo: ["delay": durationIncrease, "newETA": eta]
                        )
                    }
                    
                    // Cumulative drift check (2x threshold)
                    if !didFireIncremental,
                       let initial = self.initialExpectedTravelTime,
                       route.expectedTravelTime > initial + (self.etaDelayThreshold * 2) {
                        let cumulativeDrift = route.expectedTravelTime - initial
                        NotificationCenter.default.post(
                            name: .etaDelayed,
                            object: nil,
                            userInfo: ["delay": cumulativeDrift, "newETA": eta]
                        )
                        self.initialExpectedTravelTime = route.expectedTravelTime
                    }
                }
                
                // Timer recovery check (traffic clearing)
                if let prevTravelTime = self.lastExpectedTravelTime,
                   prevTravelTime > route.expectedTravelTime + self.etaDelayThreshold {
                    let improvement = prevTravelTime - route.expectedTravelTime
                    NotificationCenter.default.post(
                        name: .etaImproved,
                        object: nil,
                        userInfo: ["improvement": improvement, "newETA": eta]
                    )
                }
                
                self.lastExpectedTravelTime = route.expectedTravelTime
                self.currentETA = eta
                if self.initialETA == nil {
                    self.initialETA = eta
                    self.initialExpectedTravelTime = route.expectedTravelTime
                }
            } else {
                self.currentRoute = nil
                self.currentETA = nil
                self.consecutiveRouteFailures += 1
                self.routeError = error?.localizedDescription ?? "Directions unavailable for this location"
            }
        }
        
        // Toll-free route in parallel
        calculateRoute(to: dest, avoidTolls: true) { [weak self] route, eta, error in
            guard let self = self else { return }
            if let route = route, let eta = eta {
                self.tollFreeRoute = route
                self.tollFreeETA = eta
            }
        }
    }
    
    func retryRouteCalculation() {
        consecutiveRouteFailures = 0
        recalculateRouteAndETA(force: true)
    }
    
    func debugSimulateNewRoute() {
        guard let current = currentRoute, let dest = destinationCoordinate else { return }
        
        if !routeHistory.contains(where: { $0 === current }) {
            routeHistory.append(current)
        }
        
        let currentLoc = currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        let offsetStep = Double(routeHistory.count) * 0.005 + 0.005
        let offsetLoc = CLLocationCoordinate2D(
            latitude: currentLoc.latitude + offsetStep,
            longitude: currentLoc.longitude - offsetStep
        )
        
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: offsetLoc))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: dest))
        request.transportType = .automobile
        request.requestsAlternateRoutes = true
        
        let directions = MKDirections(request: request)
        directions.calculate { [weak self] response, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let newRoute = response?.routes.first {
                    self.currentRoute = newRoute
                    self.currentETA = Date().addingTimeInterval(newRoute.expectedTravelTime)
                }
            }
        }
    }
}

extension Notification.Name {
    static let etaDelayed = Notification.Name("etaDelayed")
    static let etaImproved = Notification.Name("etaImproved")
    static let arrivedAtDestination = Notification.Name("arrivedAtDestination")
    static let routeDeviationDetected = Notification.Name("routeDeviationDetected")
    static let unscheduledStopDetected = Notification.Name("unscheduledStopDetected")
    static let inefficientRideDetected = Notification.Name("inefficientRideDetected")
    static let routeAutoAdjusted = Notification.Name("routeAutoAdjusted")
}

