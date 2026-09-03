import Foundation
import CoreLocation
import MapKit
import Observation

@Observable
class LocationManager: NSObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()
    
    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var currentLocation: CLLocation?
    var currentHeading: CLHeading?
    
    // Active trip routing details
    var destinationCoordinate: CLLocationCoordinate2D? {
        didSet {
            consecutiveRouteFailures = 0
            hasNotifiedArrival = false
            initialExpectedTravelTime = nil
            isRouteDeviated = false
            deviationStartTime = nil
            routeHistory = []
            currentOffRouteDistance = 0
            stationaryStartTime = nil
            isUnscheduledStopDetected = false
            cumulativeDistanceTraveled = 0
            lastLocationForDistance = nil
            isInefficientRideDetected = false
            inefficientRideDetails = ""
            initialRouteDistance = 0
            hasRealRouteBaseline = false
            expectedRouteSinuosity = 1.0
            tripStartTime = nil
            currentGPSPolyline = []
            anomalyEvidenceScore = 0.0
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
        if smoothedSpeedKmh <= AppConstants.SpeedThresholds.lowSpeedKmh {
            return AppConstants.DistanceThresholds.offRouteLowMeters
        } else if smoothedSpeedKmh >= AppConstants.SpeedThresholds.highSpeedKmh {
            return AppConstants.DistanceThresholds.offRouteHighMeters
        } else {
            let factor = (smoothedSpeedKmh - AppConstants.SpeedThresholds.lowSpeedKmh) / (AppConstants.SpeedThresholds.highSpeedKmh - AppConstants.SpeedThresholds.lowSpeedKmh)
            return AppConstants.DistanceThresholds.offRouteLowMeters + (factor * (AppConstants.DistanceThresholds.offRouteHighMeters - AppConstants.DistanceThresholds.offRouteLowMeters))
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
    var hasRealRouteBaseline: Bool = false
    var expectedRouteSinuosity: Double = 1.0
    var tripStartTime: Date? = nil
    var currentGPSPolyline: [CLLocationCoordinate2D] = []
    var anomalyEvidenceScore: Double = 0.0
    
    // Locked Baseline Route (Does not change on recalculation)
    var originalRoute: MKRoute? = nil
    var originalPolyline: MKPolyline? = nil
    
    var isLocationAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }
    
    var isLocationAvailable: Bool {
        isLocationAuthorized && currentLocation != nil
    }
    
    // Energy Optimization Tracking
    private var lastEfficiencyEvaluationTime: Date = .distantPast
    
    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.headingFilter = 3.0
        locationManager.headingOrientation = .portrait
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
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(resumeHeadingUpdates),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(pauseHeadingUpdates),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }
    
    @objc private func pauseHeadingUpdates() {
        locationManager.stopUpdatingHeading()
    }
    
    @objc private func resumeHeadingUpdates() {
        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }
    
    // MARK: - Adaptive Location Modes
    
    func configureForActiveTrip() {
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        locationManager.distanceFilter = 12.0
        locationManager.activityType = .automotiveNavigation
        locationManager.headingFilter = 3.0
        locationManager.headingOrientation = .portrait
        if CLLocationManager.headingAvailable() && UIApplication.shared.applicationState != .background {
            locationManager.startUpdatingHeading()
        }
    }
    
    func configureForIdle() {
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 50.0
        locationManager.activityType = .other
        locationManager.headingFilter = 3.0
        locationManager.headingOrientation = .portrait
        if CLLocationManager.headingAvailable() && UIApplication.shared.applicationState != .background {
            locationManager.startUpdatingHeading()
        }
    }
    
    func checkStationaryTimeout() {
        guard let startTime = stationaryStartTime, !isUnscheduledStopDetected else { return }
        if (Date().timeIntervalSince(startTime) * simulationSpeedMultiplier) >= AppConstants.Timeouts.stationaryTimeoutSeconds {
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
            if self.isLocationAuthorized {
                self.locationManager.startUpdatingLocation()
            }
        }
    }
    
    func requestPermissions() {
        switch authorizationStatus {
        case .notDetermined:
            // Request WhenInUse first — iOS will present the upgrade prompt
            // to "Always Allow" immediately after if we follow up in the delegate
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            // User previously granted WhenInUse — ask to upgrade to Always
            // so iOS can relaunch a terminated app during an active trip
            locationManager.requestAlwaysAuthorization()
        case .denied, .restricted:
            openAppSettings()
        default:
            break
        }
        
        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }
    
    func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
    
    func startUpdatingLocation() {
        locationManager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }
    
    func stopUpdatingLocation() {
        locationManager.stopUpdatingLocation()
        locationManager.stopUpdatingHeading()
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
        hasRealRouteBaseline = false
        expectedRouteSinuosity = 1.0
        tripStartTime = nil
        stationaryStartTime = nil
        isUnscheduledStopDetected = false
        deviationStartTime = nil
        isRouteDeviated = false
        minDistanceToDestination = nil
        movingAwayStartTime = nil
        anomalyEvidenceScore = 0.0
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
        currentHeading = nil
        isGPXSimulationActive = false
    }
    
    var isGPXSimulationActive: Bool = false
    
    // CLLocationManagerDelegate
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorizationStatus = manager.authorizationStatus
        }
        
        // After WhenInUse is granted, immediately request upgrade to Always.
        // iOS presents this as a second system prompt ("Change to Always Allow?").
        // If the user declines, we gracefully continue with WhenInUse.
        if manager.authorizationStatus == .authorizedWhenInUse {
            manager.requestAlwaysAuthorization()
        }
        
        refreshAuthorizationStatus()
    }
    
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        if let last = currentHeading {
            let diff = abs(newHeading.trueHeading - last.trueHeading)
            if diff >= 2.0 || abs(newHeading.magneticHeading - last.magneticHeading) >= 2.0 {
                self.currentHeading = newHeading
            }
        } else {
            self.currentHeading = newHeading
        }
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
        guard location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 65.0 else { return }
        self.currentLocation = location
        let speedKmh = location.speed > 0 ? location.speed * 3.6 : 0.0
        
        if let dest = destinationCoordinate {
            let destLocation = CLLocation(latitude: dest.latitude, longitude: dest.longitude)
            let distToDest = location.distance(from: destLocation)
            
            if !hasNotifiedArrival {
                if distToDest <= AppConstants.DistanceThresholds.arrivalImmediateMeters || (distToDest <= AppConstants.DistanceThresholds.arrivalApproachMeters && speedKmh < AppConstants.SpeedThresholds.arrivalSpeedKmh) {
                    hasNotifiedArrival = true
                    NotificationCenter.default.post(name: .arrivedAtDestination, object: nil)
                }
            } else if distToDest > AppConstants.DistanceThresholds.departureResetMeters && speedKmh > AppConstants.SpeedThresholds.departureSpeedKmh {
                // Vehicle moved away from destination after arrival was flagged
                hasNotifiedArrival = false
            }
            
            // Accumulate actual driving distance (gate against stationary jitter at traffic lights)
            if let lastDist = lastLocationForDistance {
                let delta = location.distance(from: lastDist)
                let isMoving = location.speed >= 0.8 || delta >= 15.0
                if isMoving && delta >= 3.0 && delta < 600 {
                    cumulativeDistanceTraveled += delta
                }
                // Always update reference point on significant movement to prevent
                // cascading GPS jump rejections that permanently stall accumulation
                if delta >= 3.0 {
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
            
            // Track initial optimal distance if set (retry until real route distance arrives)
            if initialRouteDistance == 0 || !hasRealRouteBaseline {
                if let routeDist = currentRoute?.distance {
                    initialRouteDistance = routeDist
                    hasRealRouteBaseline = true
                } else if initialRouteDistance == 0 {
                    initialRouteDistance = 2000.0
                }
            }
            
            // Log GPS Location Telemetry
            TripLogger.gpsUpdate(
                coordinate: location.coordinate,
                speedKmh: speedKmh,
                cumulativeDistMeters: cumulativeDistanceTraveled,
                initialRouteDistMeters: initialRouteDistance
            )
            
            // Evaluate Core ML & Heuristic Efficiency (throttled to every 30 seconds or on GPX simulation)
            let shouldEvaluateEfficiency = isGPXSimulationActive || Date().timeIntervalSince(lastEfficiencyEvaluationTime) >= AppConstants.Timeouts.efficiencyEvaluationIntervalSeconds
            if hasRealRouteBaseline, initialRouteDistance > 100, let startTime = tripStartTime, shouldEvaluateEfficiency {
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
                    currentOffRouteDistanceMeters: currentOffRouteDistance,
                    expectedRouteSinuosity: expectedRouteSinuosity
                )
                
                var willFireScamAlert = false
                if eval.isInefficient {
                    let evidenceWeight = eval.isCoreMLAnomalous ? AppConstants.AnomalyDetection.mlEvidenceWeight : AppConstants.AnomalyDetection.heuristicEvidenceWeight
                    anomalyEvidenceScore += evidenceWeight
                    if anomalyEvidenceScore >= AppConstants.AnomalyDetection.evidenceThreshold && !isInefficientRideDetected {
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
                    anomalyEvidenceScore = max(0, anomalyEvidenceScore - AppConstants.AnomalyDetection.normalDecayRate)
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
                    anomalyEvidenceScore: anomalyEvidenceScore,
                    isAlertFired: willFireScamAlert
                )
            }
            
            // Speedometer: instant zero on stop (< 1.5 km/h or invalid accuracy) + responsive 0.35 EMA filter
            if speedKmh < 1.5 || location.speedAccuracy < 0 {
                smoothedSpeedKmh = 0.0
            } else if smoothedSpeedKmh == 0.0 {
                smoothedSpeedKmh = speedKmh
            } else {
                smoothedSpeedKmh = (0.35 * speedKmh) + (0.65 * smoothedSpeedKmh)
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
                
                // If traveling along one of the alternate approved routes, snap currentRoute to that closest route
                if approvedRoutes.count > 1 {
                    var closestRoute: MKRoute? = nil
                    var closestDist: Double = .greatestFiniteMagnitude
                    for (index, r) in approvedRoutes.enumerated() {
                        let poly = (index < approvedPolylines.count) ? approvedPolylines[index] : r.polyline
                        let d = RouteDeviationDetector.distance(from: location.coordinate, to: poly)
                        if d < closestDist {
                            closestDist = d
                            closestRoute = r
                        }
                    }
                    if let closest = closestRoute, closestDist <= dynamicOffRouteThreshold {
                        self.currentRoute = closest
                    }
                }
            } else {
                currentOffRouteDistance = 0
            }
            
            // Unscheduled stop tracking (speed < 5 km/h for 3 mins continuous when >40m from destination)
            if speedKmh < AppConstants.SpeedThresholds.stationaryKmh && distToDest > AppConstants.DistanceThresholds.stationaryMinDistanceToDestMeters {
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
            
            // Highway Curve Immunity & Speed-Scaled Moving Away Threshold:
            // Only check 'moving away' if vehicle is ALREADY outside the approved corridor bundle (or no polylines loaded)
            let isOffRoute = currentOffRouteDistance > dynamicOffRouteThreshold
            let movingAwayThreshold = dynamicOffRouteThreshold * 1.5
            let isMovingAway = (isOffRoute || polylines.isEmpty) && (minDistanceToDestination != nil) && (distToDest > minDistanceToDestination! + movingAwayThreshold)
            let isDeviating = isOffRoute || isMovingAway
            
            var willFireDeviationAlert = false
            var deviationSeconds = 0
            
            if isDeviating {
                if deviationStartTime == nil {
                    deviationStartTime = Date()
                } else if let startTime = deviationStartTime {
                    deviationSeconds = Int(Date().timeIntervalSince(startTime) * simulationSpeedMultiplier)
                    if deviationSeconds >= AppConstants.Timeouts.routeDeviationGraceSeconds && !isRouteDeviated {
                        willFireDeviationAlert = true
                        isRouteDeviated = true
                        NotificationCenter.default.post(name: .routeDeviationDetected, object: nil)
                    }
                }
                
                // Dynamic Auto-Reroute Check: When off-route, attempt quiet dynamic rerouting
                if isOffRoute && !isMovingAway && Date().timeIntervalSince(lastAutoRerouteEvaluationTime) >= AppConstants.Timeouts.autoRerouteCooldownSeconds {
                    evaluateDynamicReroute(from: location.coordinate, to: destLocation.coordinate, currentDistToDest: distToDest)
                }
            } else if currentOffRouteDistance < AppConstants.DistanceThresholds.onRouteRecoveryMeters {
                // Vehicle has genuinely returned to/remained inside the approved corridor bundle
                deviationStartTime = nil
                if isRouteDeviated {
                    isRouteDeviated = false
                    NotificationCenter.default.post(name: .routeDeviationResolved, object: nil)
                }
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
        
        // Notify observers (e.g. AppViewModel) on every location update
        // so wall-clock state sync runs even when the app is backgrounded
        NotificationCenter.default.post(name: .locationDidUpdate, object: nil)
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
                    self.currentRoute = bestNewRoute
                    self.currentETA = newETA
                    self.currentOffRouteDistance = 0
                    self.deviationStartTime = nil
                    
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
    
    private var activeDirectionsTask: MKDirections?
    private var activeTollFreeDirectionsTask: MKDirections?
    
    func cancelActiveRouteCalculations() {
        activeDirectionsTask?.cancel()
        activeDirectionsTask = nil
        activeTollFreeDirectionsTask?.cancel()
        activeTollFreeDirectionsTask = nil
        isCalculatingRoute = false
    }
    
    func calculateRoute(to destination: CLLocationCoordinate2D, avoidTolls: Bool = false, completion: @escaping (MKRoute?, Date?, Error?) -> Void) {
        let currentLoc = currentLocation ?? CLLocation(latitude: -33.8688, longitude: 151.2093)
        
        if !avoidTolls {
            isCalculatingRoute = true
            activeDirectionsTask?.cancel()
        } else {
            activeTollFreeDirectionsTask?.cancel()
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
        if avoidTolls {
            activeTollFreeDirectionsTask = directions
        } else {
            activeDirectionsTask = directions
        }
        
        directions.calculate { [weak self] response, error in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if avoidTolls {
                    guard self.activeTollFreeDirectionsTask === directions else { return }
                    self.activeTollFreeDirectionsTask = nil
                } else {
                    guard self.activeDirectionsTask === directions else { return }
                    self.activeDirectionsTask = nil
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
    
    func recalculateRouteAndETA(force: Bool = false, isAcceptedDetour: Bool = false, completion: ((MKRoute?, Date?) -> Void)? = nil) {
        guard let dest = destinationCoordinate else {
            completion?(nil, nil)
            return
        }
        if force && !isAcceptedDetour {
            self.approvedRoutes = []
            self.approvedPolylines = []
        }
        if !force && isGPXSimulationActive {
            completion?(currentRoute, currentETA)
            return
        }
        if !force && consecutiveRouteFailures >= maxRouteRetries {
            completion?(nil, nil)
            return
        }
        if !force && currentETA != nil && Date().timeIntervalSince(lastRecalculationTime) < 30 {
            completion?(currentRoute, currentETA)
            return
        }
        lastRecalculationTime = Date()
        
        // Default route
        calculateRoute(to: dest) { [weak self] route, eta, error in
            guard let self = self else {
                completion?(nil, nil)
                return
            }
            if let route = route, let eta = eta {
                if isAcceptedDetour, let oldRoute = self.currentRoute, oldRoute !== route {
                    if !self.routeHistory.contains(where: { $0 === oldRoute }) {
                        self.routeHistory = [oldRoute] // Keep at most 1 previous route
                    }
                }
                // Lock or Re-anchor original route baseline on accepted detour
                if isAcceptedDetour || self.originalRoute == nil {
                    self.originalRoute = route
                    self.originalPolyline = route.polyline
                    self.initialRouteDistance = self.cumulativeDistanceTraveled + route.distance
                    self.initialExpectedTravelTime = route.expectedTravelTime
                    self.hasRealRouteBaseline = true
                    if let loc = self.currentLocation {
                        let dispKm = RideEfficiencyDetector.haversineDistanceKm(from: loc.coordinate, to: dest)
                        let routeKm = route.distance / 1000.0
                        self.expectedRouteSinuosity = dispKm > 0.05 ? max(1.0, routeKm / dispKm) : 1.0
                        self.minDistanceToDestination = loc.distance(from: CLLocation(latitude: dest.latitude, longitude: dest.longitude))
                    }
                    self.isRouteDeviated = false
                    self.deviationStartTime = nil
                    self.movingAwayStartTime = nil
                    self.currentOffRouteDistance = 0
                    self.anomalyEvidenceScore = 0.0
                }
                self.currentRoute = route
                self.routeError = nil
                self.consecutiveRouteFailures = 0
                
                self.lastExpectedTravelTime = route.expectedTravelTime
                self.currentETA = eta
                if self.initialETA == nil {
                    self.initialETA = eta
                    self.initialExpectedTravelTime = route.expectedTravelTime
                }
                completion?(route, eta)
            } else {
                self.currentRoute = nil
                self.currentETA = nil
                self.consecutiveRouteFailures += 1
                self.routeError = error?.localizedDescription ?? "Directions unavailable for this location"
                completion?(nil, nil)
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
            routeHistory = [current]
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

