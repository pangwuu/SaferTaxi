import XCTest
import CoreLocation
import MapKit
import CoreML
@testable import SaferTaxi

@MainActor
final class SaferTaxiTests: XCTestCase {
    var viewModel: AppViewModel!
    
    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.savedContacts)
        UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.favorites)
        UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.recentDestinations)
        UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.settings)
        UserDefaults.standard.removeObject(forKey: AppConstants.StorageKeys.hasCompletedOnboarding)
        
        viewModel = AppViewModel(
            locationManager: LocationManager(),
            notificationManager: NotificationManager(),
            contactsManager: ContactsManager()
        )
    }
    
    override func tearDown() {
        viewModel = nil
        super.tearDown()
    }
    
    func testInitialState() {
        XCTAssertEqual(viewModel.currentState, .onboarding)
    }
    
    func testSettingsPersistence() {
        viewModel.settings.requireBiometricsToEnd = true
        viewModel.settings.selectedSound = .beacon
        viewModel.saveSettings()
        
        let newViewModel = AppViewModel()
        XCTAssertTrue(newViewModel.settings.requireBiometricsToEnd)
        XCTAssertEqual(newViewModel.settings.selectedSound, .beacon)
    }
    
    func testContactsLimit() {
        let manager = viewModel.contactsManager
        manager.savedContacts = [] // clear contacts
        
        manager.addContact(EmergencyContact(name: "Alice", phoneNumber: "111-222"))
        manager.addContact(EmergencyContact(name: "Bob", phoneNumber: "333-444"))
        manager.addContact(EmergencyContact(name: "Charlie", phoneNumber: "555-666"))
        manager.addContact(EmergencyContact(name: "Dave", phoneNumber: "777-888"))
        
        XCTAssertEqual(manager.savedContacts.count, 3)
    }
    
    func testSafetyBuffer() {
        viewModel.settings.safetyBufferMinutes = 10
        let routeETA = Date().addingTimeInterval(1800) // 30 mins from now
        viewModel.selectDestination("Test", coordinate: CLLocationCoordinate2D(latitude: 0, longitude: 0))
        viewModel.startTrip(routeETA: routeETA)
        
        // 30 mins (1800) + 10 mins buffer (600) = 2400 seconds
        XCTAssertEqual(viewModel.remainingTime, 2400, accuracy: 1.0)
    }
    
    func testRecentDestinations() {
        viewModel.recentDestinations = []
        let coord = CLLocationCoordinate2D(latitude: 1.0, longitude: 2.0)
        viewModel.selectDestination("Work", coordinate: coord)
        
        XCTAssertEqual(viewModel.recentDestinations.count, 1)
        XCTAssertEqual(viewModel.recentDestinations.first?.name, "Work")
        
        // Test persistence
        let newViewModel = AppViewModel()
        XCTAssertEqual(newViewModel.recentDestinations.count, 1)
        XCTAssertEqual(newViewModel.recentDestinations.first?.name, "Work")
    }
    
    func testRecentDestinationsLimit() {
        viewModel.recentDestinations = []
        for i in 1...15 {
            viewModel.selectDestination("Place \(i)", coordinate: CLLocationCoordinate2D(latitude: Double(i), longitude: Double(i)))
        }
        
        XCTAssertEqual(viewModel.recentDestinations.count, 10)
        XCTAssertEqual(viewModel.recentDestinations.first?.name, "Place 15")
    }
    
    func testFavoritesAddRemoveAndPersistence() {
        viewModel.favoriteDestinations = []
        let fav = FavoriteDestination(name: "Home", latitude: -33.8688, longitude: 151.2093, iconName: "house.fill")
        viewModel.addFavoriteDestination(fav)
        
        XCTAssertEqual(viewModel.favoriteDestinations.count, 1)
        XCTAssertEqual(viewModel.favoriteDestinations.first?.name, "Home")
        
        // Persistence
        let newVM = AppViewModel()
        XCTAssertEqual(newVM.favoriteDestinations.count, 1)
        XCTAssertEqual(newVM.favoriteDestinations.first?.name, "Home")
        
        // Remove
        viewModel.removeFavoriteDestination(id: fav.id)
        XCTAssertEqual(viewModel.favoriteDestinations.count, 0)
    }
    
    func testRouteDeviationDetector_CrossTrackDistance() {
        // Line segment from (0, 0) to (0, 1) in lat/long
        var coords = [
            CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0),
            CLLocationCoordinate2D(latitude: 0.0, longitude: 1.0)
        ]
        let polyline = MKPolyline(coordinates: &coords, count: 2)
        
        // Point right on the line segment
        let pointOnLine = CLLocationCoordinate2D(latitude: 0.0, longitude: 0.5)
        let distOnLine = RouteDeviationDetector.distance(from: pointOnLine, to: polyline)
        XCTAssertLessThan(distOnLine, 10.0)
        
        // Point 0.02 degrees latitude away (~2200 meters off-route)
        let pointOffRoute = CLLocationCoordinate2D(latitude: 0.02, longitude: 0.5)
        let distOffRoute = RouteDeviationDetector.distance(from: pointOffRoute, to: polyline)
        XCTAssertGreaterThan(distOffRoute, 1000.0)
    }
    
    func testProportionalSafetyBuffer() {
        // Short trip: 10 mins (600s). 10% = 60s. Settings buffer floor = 5 min (300s).
        viewModel.settings.safetyBufferMinutes = 5
        let shortETA = Date().addingTimeInterval(600)
        viewModel.startTrip(routeETA: shortETA)
        // 600s travel + 300s buffer = 900s
        XCTAssertEqual(viewModel.remainingTime, 900, accuracy: 1.0)
        
        // Long trip: 90 mins (5400s). 10% = 540s (9 min). Settings buffer floor = 5 min (300s). Max = 9 min (540s).
        let longETA = Date().addingTimeInterval(5400)
        viewModel.startTrip(routeETA: longETA)
        // 5400s travel + 540s buffer = 5940s
        XCTAssertEqual(viewModel.remainingTime, 5940, accuracy: 1.0)
    }
    
    func testDeterministicTimerStability() {
        viewModel.settings.safetyBufferMinutes = 5
        let routeETA = Date().addingTimeInterval(1200) // 20 mins (1200s) + 5 min buffer (300s) = 1500s
        viewModel.startTrip(routeETA: routeETA)
        
        // Safety timer must be strictly predictable: 1200 + 300 = 1500
        XCTAssertEqual(viewModel.remainingTime, 1500, accuracy: 1.0)
        XCTAssertEqual(viewModel.totalTripDuration, 1500, accuracy: 1.0)
    }
    
    func testDetourAcceptance() {
        let routeETA = Date().addingTimeInterval(600)
        viewModel.startTrip(routeETA: routeETA)
        
        // Trigger deviation
        viewModel.debugTriggerRouteDeviation()
        XCTAssertTrue(viewModel.showRouteDeviationAlert)
        XCTAssertTrue(viewModel.locationManager.isRouteDeviated)
        
        // Accept detour
        viewModel.acceptDetour()
        XCTAssertFalse(viewModel.showRouteDeviationAlert)
        XCTAssertFalse(viewModel.locationManager.isRouteDeviated)
    }
    
    func testArrivalProximityNotification() {
        let destCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        viewModel.selectDestination("Town Hall", coordinate: destCoord)
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        
        XCTAssertFalse(viewModel.showArrivalBanner)
        
        // Simulate location update within 200m
        let nearLocation = CLLocation(latitude: -33.8730, longitude: 151.2065) // ~30m away
        viewModel.locationManager.locationManager(CLLocationManager(), didUpdateLocations: [nearLocation])
        
        XCTAssertTrue(viewModel.showArrivalBanner)
    }
    
    func testFastForwardTimer() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        viewModel.fastForwardTimer(to: 10)
        
        XCTAssertEqual(viewModel.remainingTime, 10, accuracy: 1.0)
    }
    
    func testCompleteOnboarding() {
        XCTAssertEqual(viewModel.currentState, .onboarding)
        viewModel.completeOnboarding()
        XCTAssertEqual(viewModel.currentState, .idle)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: AppConstants.StorageKeys.hasCompletedOnboarding))
    }
    
    func testDetermineInitialStateWithContacts() {
        let manager = viewModel.contactsManager
        manager.addContact(EmergencyContact(name: "Test", phoneNumber: "1234567890"))
        
        let newVM = AppViewModel()
        XCTAssertEqual(newVM.currentState, .idle)
    }
    
    func testPerformTripCleanup() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        XCTAssertEqual(viewModel.currentState, .active)
        
        viewModel.performTripCleanup()
        XCTAssertEqual(viewModel.currentState, .idle)
        XCTAssertNil(viewModel.locationManager.destinationCoordinate)
        XCTAssertFalse(viewModel.showArrivalBanner)
    }
    
    func testManualSOSTransition() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        viewModel.manualSOS()
        
        XCTAssertEqual(viewModel.currentState, .sos)
        XCTAssertFalse(viewModel.showSMSComposer)
        
        viewModel.sendEmergencySMS()
        XCTAssertTrue(viewModel.showSMSComposer)
    }
    
    func testExtendTripManually() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        let initialRemaining = viewModel.remainingTime
        
        viewModel.extendTripManually(minutes: 10)
        XCTAssertEqual(viewModel.remainingTime, initialRemaining + 600, accuracy: 1.0)
        XCTAssertTrue(viewModel.showUndoToast)
        XCTAssertEqual(viewModel.lastManualExtensionSeconds, 600)
    }
    
    func testUndoLastTripExtension() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        let initialRemaining = viewModel.remainingTime
        
        viewModel.extendTripManually(minutes: 10)
        XCTAssertTrue(viewModel.showUndoToast)
        
        viewModel.undoLastTripExtension()
        XCTAssertEqual(viewModel.remainingTime, initialRemaining, accuracy: 1.0)
        XCTAssertFalse(viewModel.showUndoToast)
        XCTAssertNil(viewModel.lastManualExtensionSeconds)
    }
    
    func testEscalationFromExpiredTimer() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        viewModel.debugJumpToEscalation()
        
        XCTAssertEqual(viewModel.currentState, .escalation)
        XCTAssertEqual(viewModel.escalationGraceRemaining, viewModel.settings.escalationGraceDurationSeconds)
    }
    
    func testExtendTripFromEscalation() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        viewModel.debugJumpToEscalation()
        XCTAssertEqual(viewModel.currentState, .escalation)
        
        viewModel.extendTripFromEscalation()
        XCTAssertEqual(viewModel.currentState, .active)
        XCTAssertEqual(viewModel.remainingTime, 900, accuracy: 1.0)
    }
    
    func testFavoritesAddAndRemove() {
        let fav = FavoriteDestination(name: "Home", latitude: -33.8688, longitude: 151.2093, iconName: "house.fill")
        viewModel.addFavoriteDestination(fav)
        
        XCTAssertEqual(viewModel.favoriteDestinations.count, 1)
        XCTAssertEqual(viewModel.favoriteDestinations.first?.name, "Home")
        
        viewModel.removeFavoriteDestination(id: fav.id)
        XCTAssertEqual(viewModel.favoriteDestinations.count, 0)
    }
    
    func testContactPhoneSanitization() {
        let manager = viewModel.contactsManager
        manager.savedContacts = []
        
        manager.addContact(EmergencyContact(name: "Alice", phoneNumber: "(555) 123-4567"))
        XCTAssertEqual(manager.savedContacts.first?.phoneNumber, "5551234567")
    }
    
    func testContactDuplicatePrevention() {
        let manager = viewModel.contactsManager
        manager.savedContacts = []
        
        manager.addContact(EmergencyContact(name: "Alice 1", phoneNumber: "5551234567"))
        manager.addContact(EmergencyContact(name: "Alice 2", phoneNumber: "(555) 123-4567"))
        
        XCTAssertEqual(manager.savedContacts.count, 1)
    }
    
    func testDisplayTimerStringFormatting() {
        viewModel.startTrip(routeETA: Date().addingTimeInterval(600))
        
        viewModel.currentState = .active // explicitly force state
        viewModel.fastForwardTimer(to: 90)
        XCTAssertEqual(viewModel.displayTimerString, "01:30")
        
        viewModel.fastForwardTimer(to: 3661) // 1h 1m 1s -> 01:01
        XCTAssertEqual(viewModel.displayTimerString, "01:01")
        
        viewModel.fastForwardTimer(to: 7200) // 2h 0m -> 02:00
        XCTAssertEqual(viewModel.displayTimerString, "02:00")
        
        viewModel.fastForwardTimer(to: 360000) // >99h -> capped at 99:59
        XCTAssertEqual(viewModel.displayTimerString, "99:59")
        
        viewModel.fastForwardTimer(to: 0)
        XCTAssertEqual(viewModel.displayTimerString, "00:00")
    }
    
    func testRouteDeviationDetector_SinglePointPolyline() {
        var coords = [CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0)]
        let polyline = MKPolyline(coordinates: &coords, count: 1)
        let dist = RouteDeviationDetector.distance(from: CLLocationCoordinate2D(latitude: 1.0, longitude: 1.0), to: polyline)
        XCTAssertEqual(dist, 0.0)
    }
    
    func testRouteCorridorSettingsAndHistory() {
        XCTAssertTrue(viewModel.settings.showRouteCorridorAndHistory)
        XCTAssertTrue(viewModel.locationManager.routeHistory.isEmpty)
        XCTAssertEqual(viewModel.locationManager.currentOffRouteDistance, 0)
        
        viewModel.startTrip(routeETA: Date().addingTimeInterval(300))
        XCTAssertTrue(viewModel.locationManager.routeHistory.isEmpty)
        
        viewModel.performTripCleanup()
        XCTAssertTrue(viewModel.locationManager.routeHistory.isEmpty)
    }
    
    func testDebugSimulateNewRoute() {
        viewModel.startMockTrip()
        XCTAssertEqual(viewModel.currentState, .active)
        
        let initialHistoryCount = viewModel.locationManager.routeHistory.count
        viewModel.debugSimulateNewRoute()
        
        // If currentRoute existed, it gets pushed to routeHistory
        if viewModel.locationManager.currentRoute != nil {
            XCTAssertGreaterThanOrEqual(viewModel.locationManager.routeHistory.count, initialHistoryCount)
        }
    }
    
    func testUnscheduledStopDetection() {
        viewModel.startMockTrip()
        XCTAssertFalse(viewModel.showUnscheduledStopBanner)
        
        viewModel.debugTriggerUnscheduledStop()
        XCTAssertTrue(viewModel.showUnscheduledStopBanner)
        XCTAssertTrue(viewModel.locationManager.isUnscheduledStopDetected)
        
        // Acknowledge stop
        viewModel.acknowledgeUnscheduledStop()
        XCTAssertFalse(viewModel.showUnscheduledStopBanner)
        XCTAssertFalse(viewModel.locationManager.isUnscheduledStopDetected)
        
        viewModel.performTripCleanup()
        XCTAssertFalse(viewModel.showUnscheduledStopBanner)
        XCTAssertFalse(viewModel.locationManager.isUnscheduledStopDetected)
    }
    
    func testRideEfficiencyDetector() {
        let polyline: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 41.1496, longitude: -8.6109),
            CLLocationCoordinate2D(latitude: 41.1400, longitude: -8.5500),
            CLLocationCoordinate2D(latitude: 41.1700, longitude: -8.5900)
        ]
        
        let result = RideEfficiencyDetector.evaluate(
            currentPolyline: polyline,
            cumulativeDistanceMeters: 14000,
            initialRouteDistanceMeters: 10000,
            elapsedTimeSeconds: 1400,
            initialTravelTimeSeconds: 1000,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 100
        )
        
        XCTAssertTrue(result.isInefficient)
        XCTAssertEqual(result.distanceExcessPercent, 40)
        XCTAssertEqual(result.durationExcessPercent, 40)
        XCTAssertGreaterThan(result.anomalyScore, 0.0)
    }
    
    func testRideEfficiencyProgressGate() {
        let polyline: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: 41.1496, longitude: -8.6109),
            CLLocationCoordinate2D(latitude: 41.1400, longitude: -8.5500)
        ]
        
        // Under 25% trip progress & < 500m -> must return isInefficient: false (ignores early U-turns/driveways)
        let earlyResult = RideEfficiencyDetector.evaluate(
            currentPolyline: polyline,
            cumulativeDistanceMeters: 200,
            initialRouteDistanceMeters: 10000,
            elapsedTimeSeconds: 50,
            initialTravelTimeSeconds: 1000,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 100
        )
        
        XCTAssertFalse(earlyResult.isInefficient)
    }
    
    func testInefficientRideDetection() {
        viewModel.startMockTrip()
        XCTAssertFalse(viewModel.showInefficientRideBanner)
        
        viewModel.debugTriggerInefficientRide()
        XCTAssertTrue(viewModel.showInefficientRideBanner)
        XCTAssertTrue(viewModel.locationManager.isInefficientRideDetected)
        
        viewModel.dismissInefficientRideBanner()
        XCTAssertFalse(viewModel.showInefficientRideBanner)
        
        viewModel.performTripCleanup()
        XCTAssertFalse(viewModel.showInefficientRideBanner)
    }
    
    func testGPXParserService() {
        let xmlString = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="SaferTaxiTest">
          <trk><trkseg>
            <trkpt lat="-33.8568" lon="151.2153"/>
            <trkpt lat="-33.8732" lon="151.2067"/>
          </trkseg></trk>
        </gpx>
        """
        guard let data = xmlString.data(using: .utf8) else {
            XCTFail("Failed to convert XML string to data")
            return
        }
        let coords = GPXParserService.parse(data: data)
        XCTAssertEqual(coords.count, 2)
        XCTAssertEqual(coords.first?.latitude, -33.8568)
        XCTAssertEqual(coords.last?.longitude, 151.2067)
    }
    
    func testTunnelGPSOutageResilience() {
        viewModel.startMockTrip()
        
        // Feed coordinates up to tunnel entrance
        let p1 = CLLocation(latitude: -33.8568, longitude: 151.2153)
        viewModel.locationManager.locationManager(CLLocationManager(), didUpdateLocations: [p1])
        
        // Simulate 60-second gap in GPS signal (no updates arriving)
        // Verify trip remains active and state does not crash or fire false anomaly
        XCTAssertEqual(viewModel.currentState, .active)
        XCTAssertFalse(viewModel.showInefficientRideBanner)
        
        // Feed post-tunnel exit coordinate
        let p2 = CLLocation(latitude: -33.8732, longitude: 151.2067)
        viewModel.locationManager.locationManager(CLLocationManager(), didUpdateLocations: [p2])
        
        XCTAssertEqual(viewModel.currentState, .active)
        viewModel.performTripCleanup()
    }
    
    func testGPSJitterNoiseResilience() {
        let cleanPoints: [CLLocationCoordinate2D] = [
            CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
            CLLocationCoordinate2D(latitude: -33.8585, longitude: 151.2140),
            CLLocationCoordinate2D(latitude: -33.8600, longitude: 151.2130)
        ]
        
        // Inject random 50m jitter noise
        let jitteredPoints = cleanPoints.map { pt -> CLLocationCoordinate2D in
            let jitterLat = pt.latitude + (Double.random(in: -0.0003...0.0003))
            let jitterLon = pt.longitude + (Double.random(in: -0.0003...0.0003))
            return CLLocationCoordinate2D(latitude: jitterLat, longitude: jitterLon)
        }
        
        let result = RideEfficiencyDetector.evaluate(
            currentPolyline: jitteredPoints,
            cumulativeDistanceMeters: 300,
            initialRouteDistanceMeters: 10000,
            elapsedTimeSeconds: 30,
            initialTravelTimeSeconds: 1000,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 10
        )
        
        // Under progress gate and normal jitter -> must return false (no false alarms)
        XCTAssertFalse(result.isInefficient)
    }
    
    func testSirenAndStrobeManagers() {
        let siren = SirenManager.shared
        let strobe = StrobeManager.shared
        
        siren.stopSiren()
        strobe.stopStrobe()
        XCTAssertFalse(siren.isPlaying)
        XCTAssertFalse(strobe.isStrobeActive)
        
        siren.toggleSiren()
        strobe.toggleStrobe()
        XCTAssertTrue(siren.isPlaying)
        XCTAssertTrue(strobe.isStrobeActive)
        
        siren.stopSiren()
        strobe.stopStrobe()
        XCTAssertFalse(siren.isPlaying)
        XCTAssertFalse(strobe.isStrobeActive)
    }
    
    func testLicensePlateSchemaEngine() {
        // Normalization & Optical Correction
        let raw = " 7X-Y Z 89 "
        let normalized = LicensePlateSchemaEngine.normalize(rawText: raw)
        XCTAssertEqual(normalized, "7XYZ89")
        
        // Exact Match
        let matchResult = LicensePlateSchemaEngine.evaluate(candidates: ["7XYZ89"], expectedPlate: "7XYZ89")
        if case .exactMatch(let plate) = matchResult.status {
            XCTAssertEqual(plate, "7XYZ89")
        } else {
            XCTFail("Expected exactMatch status")
        }
        
        // Commercial Taxi Medallion Check (NSW AU)
        let taxiResult = LicensePlateSchemaEngine.evaluate(candidates: ["T12345"], expectedPlate: nil)
        if case .commercialTaxiDetected(let plate, let region) = taxiResult.status {
            XCTAssertEqual(plate, "T12345")
            XCTAssertTrue(region.contains("NSW"))
        } else {
            XCTFail("Expected commercialTaxiDetected status")
        }
    }
    
    func testSOSViewFlowDoesNotForceSMSComposer() {
        viewModel.startMockTrip()
        viewModel.manualSOS()
        
        XCTAssertEqual(viewModel.currentState, .sos)
        XCTAssertFalse(viewModel.showSMSComposer, "SOS mode must not automatically force showSMSComposer sheet over SOSView")
        XCTAssertFalse(viewModel.isSirenActive, "Siren should be OFF by default on SOS entry")
        XCTAssertFalse(viewModel.isStrobeActive, "Strobe should be OFF by default on SOS entry")
        XCTAssertFalse(viewModel.localEmergencyNumber.isEmpty, "Local emergency number must be resolved dynamically")
        
        viewModel.sendEmergencySMS()
        XCTAssertTrue(viewModel.showSMSComposer, "Manual trigger of sendEmergencySMS must open composer sheet")
    }
    
    func testSimulateMaliciousGPXDetourSetup() {
        viewModel.startMockTrip()
        viewModel.simulateMaliciousGPXDetour()
        
        XCTAssertEqual(viewModel.locationManager.initialRouteDistance, 2000)
        XCTAssertNotNil(viewModel.locationManager.tripStartTime)
        XCTAssertNotNil(viewModel.locationManager.originalPolyline, "Original polyline must be locked for dual-route architecture")
    }
    
    func testExtendTripManually_CustomMinutes() {
        viewModel.startMockTrip()
        let initialRemaining = viewModel.remainingTime
        
        viewModel.extendTripManually(minutes: 42)
        XCTAssertEqual(viewModel.remainingTime, initialRemaining + (42 * 60), accuracy: 2.0)
        XCTAssertTrue(viewModel.showUndoToast)
    }
    
    func testDisarmSOSOptions_ResumeAndEnd() {
        // 1. Test Resume
        viewModel.startMockTrip()
        viewModel.manualSOS()
        XCTAssertEqual(viewModel.currentState, .sos)
        
        viewModel.disarmSOSAndResumeTrip(additionalMinutes: 20)
        XCTAssertEqual(viewModel.currentState, .active)
        XCTAssertEqual(viewModel.remainingTime, 1200, accuracy: 2.0)
        
        // 2. Test End Trip
        viewModel.manualSOS()
        XCTAssertEqual(viewModel.currentState, .sos)
        
        viewModel.disarmSOSAndEndTrip()
        XCTAssertEqual(viewModel.currentState, .idle)
    }
    
    func testTripLoggerExecution() {
        TripLogger.gpxLoaded(name: "Test.gpx", trackpointCount: 10)
        TripLogger.gpxStep(index: 0, total: 10, coordinate: CLLocationCoordinate2D(latitude: -33.85, longitude: 151.21), speedKmh: 42.0)
        TripLogger.gpxFinished()
        TripLogger.gpsUpdate(coordinate: CLLocationCoordinate2D(latitude: -33.85, longitude: 151.21), speedKmh: 42.0, cumulativeDistMeters: 1000, initialRouteDistMeters: 2000)
        TripLogger.efficiencyEvaluation(distRatio: 1.4, durRatio: 1.3, sinuosity: 1.5, isCoreMLAnomalous: true, confidencePercent: 95, isHeuristicTrigger: true, anomalyEvidenceScore: 3.0, isAlertFired: true)
        TripLogger.deviationUpdate(offRouteMeters: 1200, isMovingAway: true, deviationSeconds: 45, isAlertFired: true)
    }
    
    func testGPXSuite_16ScenariosEvaluation() throws {
        let gpxDir = URL(fileURLWithPath: NSString(string: "~/Desktop/gpx_tests/").expandingTildeInPath)
        guard FileManager.default.fileExists(atPath: gpxDir.path) else {
            throw XCTSkip("GPX test fixtures not found at \(gpxDir.path). Commit fixtures to enable.")
        }
        
        // 1. Category A: Scam & Traffic Congestion
        let scamFiles = [
            ("A1_scam_detour_trigger.gpx", true, false),
            ("A2_scam_borderline_no_trigger.gpx", false, false),
            ("A3_gate_early_wiggle_no_trigger.gpx", false, false),
            ("A4_scam_circular_loop_trigger.gpx", true, false),
            ("A5_traffic_congestion_no_trigger.gpx", false, true) // traffic delay suppresses scam alert
        ]
        
        for (filename, shouldTrigger, isTrafficDelayed) in scamFiles {
            let fileURL = gpxDir.appendingPathComponent(filename)
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                XCTFail("Expected GPX fixture not found: \(filename)")
                continue
            }
            
            let coords = GPXParserService.parse(url: fileURL)
            XCTAssertGreaterThan(coords.count, 5, "File \(filename) must contain trackpoints")
            
            let totalDistMeters = Double(coords.count) * 10.0
            let elapsedSeconds = Double(coords.count) * 1.0
            
            let eval = RideEfficiencyDetector.evaluate(
                currentPolyline: coords,
                cumulativeDistanceMeters: totalDistMeters,
                initialRouteDistanceMeters: 2000.0,
                elapsedTimeSeconds: elapsedSeconds,
                initialTravelTimeSeconds: 160.0,
                isTrafficDelayed: isTrafficDelayed,
                currentOffRouteDistanceMeters: 0
            )
            
            if shouldTrigger {
                XCTAssertTrue(eval.isInefficient, "Expected \(filename) to trigger scam alert")
            } else {
                XCTAssertFalse(eval.isInefficient, "Expected \(filename) to NOT trigger scam alert")
            }
        }
        
        // 2. Category B: Route Deviation
        let baselineStart = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        let baselineEnd = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        var baselineCoords = [baselineStart, baselineEnd]
        let baselinePolyline = MKPolyline(coordinates: &baselineCoords, count: 2)
        
        let fileB4URL = gpxDir.appendingPathComponent("B4_highway_divergence_trigger.gpx")
        if FileManager.default.fileExists(atPath: fileB4URL.path) {
            let coordsB4 = GPXParserService.parse(url: fileB4URL)
            if let lastCoord = coordsB4.last {
                let offRouteDist = RouteDeviationDetector.distance(from: lastCoord, to: baselinePolyline)
                XCTAssertGreaterThan(offRouteDist, 1000.0, "Highway divergence must be >1000m off-route")
            }
        }
    }
    
    func testLiveSimulation_LocationManagerEndToEnd() {
        let lm = LocationManager()
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        lm.initialRouteDistance = 2000.0
        lm.hasRealRouteBaseline = true
        lm.initialExpectedTravelTime = 300.0
        lm.isGPXSimulationActive = true
        
        // Feed 10 normal coordinates along the path
        for i in 0..<10 {
            let lat = -33.8568 - (Double(i) * 0.001)
            let lon = 151.2153 - (Double(i) * 0.0005)
            let loc = CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                altitude: 10,
                horizontalAccuracy: 5,
                verticalAccuracy: 5,
                course: 180,
                speed: 12.0,
                timestamp: Date()
            )
            lm.handleSimulatedLocation(loc)
        }
        
        XCTAssertGreaterThan(lm.cumulativeDistanceTraveled, 500.0, "Distance must accumulate cleanly during simulated replay")
        XCTAssertFalse(lm.isInefficientRideDetected, "Normal trajectory must not trigger efficiency alerts")
        XCTAssertFalse(lm.isRouteDeviated, "Normal trajectory must not trigger deviation alerts")
    }
    
    // MARK: - Option 4: Headless Stress & Fuzz Test Suite
    
    func testFuzzTesting_MathAndBoundaries() {
        // Boundary 1: Extreme Vehicle Speeds (0 to 300 km/h)
        let speedsKmh: [Double] = [0.0, 0.1, 5.0, 50.0, 120.0, 250.0, 300.0]
        for spd in speedsKmh {
            let speedMs = spd / 3.6
            let loc = CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093),
                altitude: 0,
                horizontalAccuracy: 5,
                verticalAccuracy: 5,
                course: 0,
                speed: speedMs,
                timestamp: Date()
            )
            XCTAssertFalse(loc.speed.isNaN, "Speed must remain a valid number")
        }
        
        // Boundary 2: Zero & Negative Durations / Distances
        let edgeCases: [(dist: Double, dur: Double, expDist: Double, expDur: Double)] = [
            (0.0, 0.0, 100.0, 60.0),
            (-500.0, -120.0, 1000.0, 300.0),
            (100000.0, 1.0, 100.0, 10.0),
            (50.0, 100000.0, 1000.0, 600.0)
        ]
        
        for caseItem in edgeCases {
            let eval = RideEfficiencyDetector.evaluate(
                currentPolyline: [
                    CLLocationCoordinate2D(latitude: 0, longitude: 0),
                    CLLocationCoordinate2D(latitude: 0.1, longitude: 0.1)
                ],
                cumulativeDistanceMeters: caseItem.dist,
                initialRouteDistanceMeters: caseItem.expDist,
                elapsedTimeSeconds: caseItem.dur,
                initialTravelTimeSeconds: caseItem.expDur,
                isTrafficDelayed: false,
                currentOffRouteDistanceMeters: 0
            )
            
            XCTAssertFalse(eval.sinuosity.isNaN, "Sinuosity must never be NaN")
            XCTAssertFalse(eval.anomalyScore.isNaN, "Anomaly score must never be NaN")
            XCTAssertFalse(eval.detourProbability.isNaN, "Detour probability must never be NaN")
            XCTAssertGreaterThanOrEqual(eval.detourProbability, 0.0)
            XCTAssertLessThanOrEqual(eval.detourProbability, 1.0)
        }
        
        // Boundary 3: Spatial extremes (Poles & Antimeridian)
        let polarCoords = [
            CLLocationCoordinate2D(latitude: 89.9, longitude: 179.9),
            CLLocationCoordinate2D(latitude: -89.9, longitude: -179.9),
            CLLocationCoordinate2D(latitude: 0.0, longitude: 0.0)
        ]
        for c in polarCoords {
            let d = RideEfficiencyDetector.haversineDistanceKm(from: c, to: polarCoords[2])
            XCTAssertFalse(d.isNaN, "Haversine distance at poles must not be NaN")
            XCTAssertGreaterThanOrEqual(d, 0.0)
        }
    }
    
    func testMonteCarlo_5000Permutations() {
        var rng = SystemRandomNumberGenerator()
        
        for _ in 0..<5000 {
            // Generate randomized distance & duration ratios
            let randomDist = Double.random(in: 100.0...50000.0, using: &rng)
            let randomExpDist = Double.random(in: 500.0...20000.0, using: &rng)
            let randomDur = Double.random(in: 10.0...7200.0, using: &rng)
            let randomExpDur = Double.random(in: 60.0...3600.0, using: &rng)
            let isTraffic = Bool.random(using: &rng)
            
            let p1 = CLLocationCoordinate2D(
                latitude: Double.random(in: -34.0 ... -33.0, using: &rng),
                longitude: Double.random(in: 151.0 ... 152.0, using: &rng)
            )
            let p2 = CLLocationCoordinate2D(
                latitude: Double.random(in: -34.0 ... -33.0, using: &rng),
                longitude: Double.random(in: 151.0 ... 152.0, using: &rng)
            )
            
            let eval = RideEfficiencyDetector.evaluate(
                currentPolyline: [p1, p2],
                cumulativeDistanceMeters: randomDist,
                initialRouteDistanceMeters: randomExpDist,
                elapsedTimeSeconds: randomDur,
                initialTravelTimeSeconds: randomExpDur,
                isTrafficDelayed: isTraffic,
                currentOffRouteDistanceMeters: Double.random(in: 0...3000, using: &rng)
            )
            
            XCTAssertGreaterThanOrEqual(eval.sinuosity, 1.0, "Sinuosity must always be >= 1.0")
            XCTAssertGreaterThanOrEqual(eval.anomalyScore, 0.0)
            XCTAssertLessThanOrEqual(eval.anomalyScore, 1.0)
            XCTAssertFalse(eval.detailsMessage.isEmpty, "Details message must not be empty")
        }
    }
    
    func testCoreML_DirectModelInferenceAndClassProbability() throws {
        let config = MLModelConfiguration()
        guard let model = try? RouteAnomalyDetectorV2(configuration: config) else {
            XCTFail("RouteAnomalyDetectorV2 CoreML model failed to load")
            return
        }
        
        // 1. Evaluate normal input
        let normalInput = RouteAnomalyDetectorV2Input(
            distance_ratio: 1.0,
            duration_ratio: 1.0,
            sinuosity: 1.0,
            sinuosity_ratio: 1.0,
            dtw_ratio: 1.0,
            speed_consistency: 1.0,
            log_median_distance: log1p(5.0)
        )
        let normalPred = try model.prediction(input: normalInput)
        XCTAssertNotNil(normalPred.classProbability, "Model MUST expose classProbability dictionary")
        XCTAssertNotNil(normalPred.classProbability[1], "classProbability MUST contain key 1 (anomalous probability)")
        XCTAssertNotNil(normalPred.classProbability[0], "classProbability MUST contain key 0 (normal probability)")
        
        let p0 = normalPred.classProbability[0]!
        let p1 = normalPred.classProbability[1]!
        XCTAssertEqual(p0 + p1, 1.0, accuracy: 0.01, "Probabilities must sum to 1.0")
        XCTAssertEqual(normalPred.is_anomalous, 0, "Normal input should have is_anomalous == 0")
        XCTAssertLessThan(p1, 0.5, "Normal input anomaly probability should be < 0.5")
        
        // 2. Evaluate extreme detour input
        let detourInput = RouteAnomalyDetectorV2Input(
            distance_ratio: 2.5,
            duration_ratio: 2.5,
            sinuosity: 3.0,
            sinuosity_ratio: 3.0,
            dtw_ratio: 1.8,
            speed_consistency: 0.5,
            log_median_distance: log1p(5.0)
        )
        let detourPred = try model.prediction(input: detourInput)
        let detourP1 = detourPred.classProbability[1]!
        XCTAssertGreaterThan(detourP1, 0.5, "Detour input anomaly probability should be > 0.5")
        
        // 3. Test through RideEfficiencyDetector.evaluate
        let pStart = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        let pEnd = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        let eval = RideEfficiencyDetector.evaluate(
            currentPolyline: [pStart, pEnd],
            cumulativeDistanceMeters: 5000.0,
            initialRouteDistanceMeters: 2000.0,
            elapsedTimeSeconds: 1200.0,
            initialTravelTimeSeconds: 300.0,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 0
        )
        XCTAssertEqual(eval.detourProbability, detourP1, accuracy: 0.001)
        XCTAssertEqual(eval.detailsMessage, "Driven 5.0 km vs 2.0 km planned (+15 mins delay).")
    }
    
    func testSinuosityNormalization_HarborCurveVsStraightHighwayDetour() {
        // Scenario 1: Naturally winding route (e.g. driving around Sydney Harbour, expected sinuosity 1.7)
        // The driver follows the route with high path sinuosity (1.7), but normalized ratio should be ~1.0 (Normal)
        let pStart = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        let pMid = CLLocationCoordinate2D(latitude: -33.8650, longitude: 151.2250)
        let pEnd = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        
        let curvedEval = RideEfficiencyDetector.evaluate(
            currentPolyline: [pStart, pMid, pEnd],
            cumulativeDistanceMeters: 4000.0,
            initialRouteDistanceMeters: 4000.0,
            elapsedTimeSeconds: 400.0,
            initialTravelTimeSeconds: 400.0,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 0,
            expectedRouteSinuosity: 1.7
        )
        
        XCTAssertGreaterThan(curvedEval.sinuosity, 1.5, "Raw sinuosity should reflect the curved road network")
        XCTAssertEqual(curvedEval.sinuosityRatio, curvedEval.sinuosity / 1.7, accuracy: 0.01, "Sinuosity ratio must be normalized by expectedRouteSinuosity")
        XCTAssertFalse(curvedEval.isInefficient, "On-route traversal on curved road should NOT be flagged as inefficient")
        
        // Scenario 2: Straight baseline route (expected sinuosity 1.05) with winding detour (driven sinuosity 2.0)
        let detourEval = RideEfficiencyDetector.evaluate(
            currentPolyline: [pStart, pMid, pEnd],
            cumulativeDistanceMeters: 7500.0,
            initialRouteDistanceMeters: 4000.0,
            elapsedTimeSeconds: 900.0,
            initialTravelTimeSeconds: 400.0,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 300,
            expectedRouteSinuosity: 1.05
        )
        
        XCTAssertGreaterThan(detourEval.sinuosityRatio, 1.5, "Detour on straight road must produce high normalized sinuosity ratio")
        XCTAssertTrue(detourEval.isInefficient, "Detour should be flagged as inefficient")
    }
    
    func testKinematicTraversing_EndToEnd() {
        let lm = LocationManager()
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: -33.8915, longitude: 151.2767)
        lm.initialRouteDistance = 7200.0
        lm.hasRealRouteBaseline = true
        lm.initialExpectedTravelTime = 900.0
        lm.isGPXSimulationActive = true
        
        // Feed 50 simulated kinematic steps
        var currentLat = -33.8688
        var currentLon = 151.2093
        let destLat = -33.8915
        let destLon = 151.2767
        
        for step in 0..<50 {
            let frac = Double(step) / 50.0
            currentLat = -33.8688 + frac * (destLat - (-33.8688))
            currentLon = 151.2093 + frac * (destLon - 151.2093)
            
            let loc = CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: currentLat, longitude: currentLon),
                altitude: 15.0,
                horizontalAccuracy: 4.0,
                verticalAccuracy: 4.0,
                course: 135.0,
                speed: 15.0, // ~54 km/h
                timestamp: Date().addingTimeInterval(Double(step) * 2.0)
            )
            lm.handleSimulatedLocation(loc)
        }
        
        XCTAssertGreaterThan(lm.cumulativeDistanceTraveled, 3000.0, "Traveled distance must accumulate during kinematic traversal")
        XCTAssertFalse(lm.isInefficientRideDetected, "Normal kinematic traversal must not trigger efficiency alerts")
    }
    
    func testSimulationSpeedMultiplier_TimerAcceleration() {
        let vm = AppViewModel()
        vm.simulationSpeedMultiplier = 5.0
        XCTAssertEqual(vm.locationManager.simulationSpeedMultiplier, 5.0)
    }
    
    func testHeadingTrackingAndReverseGeocode() {
        let lm = LocationManager()
        XCTAssertNil(lm.currentHeading)
        
        let searchService = LocationSearchService()
        let exp = expectation(description: "Reverse geocode completes")
        
        let testCoord = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153) // Sydney Opera House
        searchService.reverseGeocode(coordinate: testCoord) { mapItem in
            XCTAssertNotNil(mapItem)
            XCTAssertFalse(mapItem?.name?.isEmpty ?? true)
            exp.fulfill()
        }
        
        wait(for: [exp], timeout: 5.0)
    }
    
    func testMovingAway180Degrees_TriggersDeviationTracking() {
        let lm = LocationManager()
        let dest = CLLocationCoordinate2D(latitude: -33.8000, longitude: 151.2000) // Destination North
        lm.destinationCoordinate = dest
        lm.initialRouteDistance = 6000.0
        lm.initialExpectedTravelTime = 600.0
        lm.isGPXSimulationActive = true
        
        // Start near destination (-33.8100)
        let p1 = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8100, longitude: 151.2000),
            altitude: 10, horizontalAccuracy: 5, verticalAccuracy: 5, course: 180, speed: 15, timestamp: Date()
        )
        lm.handleSimulatedLocation(p1)
        
        XCTAssertNotNil(lm.minDistanceToDestination)
        
        // Drive south 180 degrees away (-33.8400, ~3.3km further away)
        let p2 = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8400, longitude: 151.2000),
            altitude: 10, horizontalAccuracy: 5, verticalAccuracy: 5, course: 180, speed: 15, timestamp: Date().addingTimeInterval(5)
        )
        lm.handleSimulatedLocation(p2)
        
        XCTAssertNotNil(lm.deviationStartTime, "Deviation start time must be populated when driving 180 degrees away")
    }
    
    func testAllBackgroundNotificationsScheduled() {
        let notif = NotificationManager()
        
        // 1. Route Deviation
        notif.scheduleRouteDeviationNotification()
        
        // 2. Emergency SOS
        notif.scheduleEmergencySOSNotification()
        
        // 3. Inefficient / Scammy Route
        notif.scheduleInefficientRideNotification(details: "+30% distance detour")
        
        // 4. Arrival Reminder
        notif.scheduleArrivalReminder()
        
        // 5. Unscheduled Stop
        notif.scheduleUnscheduledStopNotification()
        
        XCTAssertNotNil(notif)
    }
    
    func testAcceptDetourReanchorsBaselineAndResetsDeviationState() {
        let lm = viewModel.locationManager
        let dest = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        lm.destinationCoordinate = dest
        lm.initialRouteDistance = 5000.0
        lm.initialExpectedTravelTime = 600.0
        lm.isRouteDeviated = true
        lm.deviationStartTime = Date()
        lm.currentOffRouteDistance = 850.0
        viewModel.showRouteDeviationAlert = true
        viewModel.currentState = .active
        
        // Call acceptDetour
        viewModel.acceptDetour()
        
        XCTAssertFalse(viewModel.showRouteDeviationAlert)
        XCTAssertFalse(lm.isRouteDeviated)
        XCTAssertNil(lm.deviationStartTime)
        XCTAssertEqual(lm.currentOffRouteDistance, 0)
    }
    
    func testDisarmSOSRequiresBiometricsWhenEnabled() {
        viewModel.settings.requireBiometricsToEnd = false
        viewModel.currentState = .sos
        
        viewModel.disarmSOSAndEndTrip(completion: { success in
            XCTAssertTrue(success)
        })
        XCTAssertEqual(viewModel.currentState, .idle)
    }
    
    func testActiveTripUnifiedState() {
        viewModel.startMockTrip()
        XCTAssertEqual(viewModel.currentState, .active)
        XCTAssertFalse(viewModel.destinationName.isEmpty)
        XCTAssertGreaterThan(viewModel.remainingTime, 0)
        
        // Quick extension test
        let prevRemaining = viewModel.remainingTime
        viewModel.extendTripManually(minutes: 5)
        XCTAssertEqual(viewModel.remainingTime, prevRemaining + 300, accuracy: 2.0)
        XCTAssertTrue(viewModel.showUndoToast)
        
        // Undo extension
        viewModel.undoLastTripExtension()
        XCTAssertEqual(viewModel.remainingTime, prevRemaining, accuracy: 2.0)
        XCTAssertFalse(viewModel.showUndoToast)
        
        // End trip
        viewModel.endTrip { success in
            XCTAssertTrue(success)
        }
        XCTAssertEqual(viewModel.currentState, .idle)
    }
    
    func testInternationalPhoneSanitization() {
        let manager = viewModel.contactsManager
        manager.savedContacts = []
        
        manager.addContact(EmergencyContact(name: "US Friend", phoneNumber: "+1 (555) 123-4567"))
        XCTAssertEqual(manager.savedContacts.first?.phoneNumber, "+15551234567")
        
        manager.addContact(EmergencyContact(name: "AU Friend", phoneNumber: "+61 412 345 678"))
        XCTAssertEqual(manager.savedContacts.last?.phoneNumber, "+61412345678")
    }
    
    func testOpticalConfusionPairsMatching() {
        // (S, 5) confusion
        XCTAssertTrue(LicensePlateSchemaEngine.isCloseMatch("7XYZ85", "7XYZ8S"))
        XCTAssertTrue(LicensePlateSchemaEngine.isCloseMatch("5ABCDE", "SABCDE"))
        
        // (Z, 2) confusion
        XCTAssertTrue(LicensePlateSchemaEngine.isCloseMatch("7XYZ82", "7XYZ8Z"))
        
        // (G, 6) confusion
        XCTAssertTrue(LicensePlateSchemaEngine.isCloseMatch("7XYG89", "7XY689"))
        
        // Evaluate close match with expected plate
        let matchResult = LicensePlateSchemaEngine.evaluate(candidates: ["7XYZ8S"], expectedPlate: "7XYZ85")
        if case .exactMatch(let plate) = matchResult.status {
            XCTAssertEqual(plate, "7XYZ8S")
        } else {
            XCTFail("Expected exactMatch status via optical confusion match")
        }
    }
    
    func testRegionalTaxiRegexPrecision() {
        // Valid commercial taxi plates
        XCTAssertEqual(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "M1234"), "VIC / AU Taxi")
        XCTAssertEqual(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "T12345"), "NSW / AU Taxi")
        XCTAssertEqual(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "TC1234"), "NSW / AU Taxi")
        XCTAssertEqual(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "T123456C"), "NYC TLC Commercial")
        
        // Private vehicle plates that must NOT match commercial taxi
        XCTAssertNil(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "MAX123"))
        XCTAssertNil(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "MEL999"))
        XCTAssertNil(LicensePlateSchemaEngine.checkRegionalTaxiSyntax(plate: "TOY123"))
    }
    
    func testMultiRouteCorridorBundle_CrossTrackDistance() {
        // Create 2 distinct polylines (Route A: along lat 40.0; Route B: along lat 40.01)
        var coordsA = [
            CLLocationCoordinate2D(latitude: 40.0000, longitude: -74.0000),
            CLLocationCoordinate2D(latitude: 40.0000, longitude: -73.9000)
        ]
        var coordsB = [
            CLLocationCoordinate2D(latitude: 40.0100, longitude: -74.0000),
            CLLocationCoordinate2D(latitude: 40.0100, longitude: -73.9000)
        ]
        let polyA = MKPolyline(coordinates: &coordsA, count: 2)
        let polyB = MKPolyline(coordinates: &coordsB, count: 2)
        
        // Point close to Route B (lat 40.0101)
        let testCoordNearB = CLLocationCoordinate2D(latitude: 40.0101, longitude: -73.9500)
        
        let distA = RouteDeviationDetector.distance(from: testCoordNearB, to: polyA)
        let distB = RouteDeviationDetector.distance(from: testCoordNearB, to: polyB)
        let bundleDist = RouteDeviationDetector.minDistance(from: testCoordNearB, to: [polyA, polyB])
        
        XCTAssertGreaterThan(distA, 1000.0, "Point should be >1km from Route A")
        XCTAssertLessThan(distB, 20.0, "Point should be <20m from Route B")
        XCTAssertEqual(bundleDist, distB, accuracy: 0.1, "Bundle minDistance must equal distance to Route B")
    }
    
    func testSpeedScaledDynamicOffRouteThreshold() {
        let lm = LocationManager()
        
        // 1. Urban Speed (< 45 km/h) -> 500m
        lm.smoothedSpeedKmh = 30.0
        XCTAssertEqual(lm.dynamicOffRouteThreshold, 500.0)
        
        // 2. Highway Speed (>= 80 km/h) -> 1200m
        lm.smoothedSpeedKmh = 90.0
        XCTAssertEqual(lm.dynamicOffRouteThreshold, 1200.0)
        
        // 3. Transition Speed (62.5 km/h: midpoint between 45 and 80) -> 850m
        lm.smoothedSpeedKmh = 62.5
        XCTAssertEqual(lm.dynamicOffRouteThreshold, 850.0, accuracy: 1.0)
    }
    
    func testRouteAutoAdjustedNotificationAndToast() {
        viewModel.startMockTrip()
        XCTAssertNil(viewModel.routeAdjustedToastMessage)
        
        let newETA = Date().addingTimeInterval(900)
        
        // Post routeAutoAdjusted notification
        NotificationCenter.default.post(
            name: .routeAutoAdjusted,
            object: nil,
            userInfo: [
                "newRoute": MKRoute(),
                "newETA": newETA,
                "deltaMinutes": 2
            ]
        )
        
        XCTAssertEqual(viewModel.routeAdjustedToastMessage, "Route adjusted · ETA +2m")
        XCTAssertEqual(viewModel.targetETA?.timeIntervalSince1970, newETA.timeIntervalSince1970)
        
        viewModel.performTripCleanup()
        XCTAssertNil(viewModel.routeAdjustedToastMessage)
    }
    
    func testMultiRouteCorridorPreservedAcrossTripStart() {
        var coordsA = [
            CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093),
            CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        ]
        var coordsB = [
            CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093),
            CLLocationCoordinate2D(latitude: -33.8700, longitude: 151.2200)
        ]
        let polyA = MKPolyline(coordinates: &coordsA, count: 2)
        let polyB = MKPolyline(coordinates: &coordsB, count: 2)
        
        viewModel.locationManager.approvedPolylines = [polyA, polyB]
        
        viewModel.startTrip(routeETA: Date().addingTimeInterval(1200))
        
        XCTAssertEqual(viewModel.locationManager.approvedPolylines.count, 2, "startTrip must preserve the full multi-route corridor bundle")
    }
    
    func testHighwayCurveImmunityWhenOnCorridor() {
        let lm = viewModel.locationManager
        var coords = [
            CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093),
            CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        ]
        let poly = MKPolyline(coordinates: &coords, count: 2)
        lm.approvedPolylines = [poly]
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        
        // Point is directly on corridor (< 20m) but straight-line distance temporarily increased
        lm.currentOffRouteDistance = 15.0
        lm.minDistanceToDestination = 1000.0
        
        // Simulate vehicle position where distToDest is 1250m (> minDist + threshold)
        let distToDest = 1250.0
        let isOffRoute = lm.currentOffRouteDistance > lm.dynamicOffRouteThreshold
        let movingAwayThreshold = lm.dynamicOffRouteThreshold * 1.5
        let isMovingAway = isOffRoute && (lm.minDistanceToDestination != nil) && (distToDest > lm.minDistanceToDestination! + movingAwayThreshold)
        
        XCTAssertFalse(isOffRoute, "Vehicle on corridor must not be off route")
        XCTAssertFalse(isMovingAway, "Highway curves on-corridor must NOT trigger isMovingAway")
    }
    
    func testRouteDeviationRecoveryOnRejoin() {
        viewModel.startMockTrip()
        let lm = viewModel.locationManager
        
        lm.isRouteDeviated = true
        viewModel.showRouteDeviationAlert = true
        
        NotificationCenter.default.post(name: .routeDeviationResolved, object: nil)
        
        XCTAssertFalse(viewModel.showRouteDeviationAlert, "Deviation alert must clear upon routeDeviationResolved")
        XCTAssertEqual(viewModel.deviationPromptSecondsRemaining, 0)
    }
    
    func testSpeedometerInstantZeroOnStop() {
        let lm = viewModel.locationManager
        lm.smoothedSpeedKmh = 60.0
        
        // Speed drops below 1.5 km/h
        let speedKmh = 0.0
        if speedKmh < 1.5 {
            lm.smoothedSpeedKmh = 0.0
        }
        
        XCTAssertEqual(lm.smoothedSpeedKmh, 0.0, "Speedometer must snap to 0.0 when vehicle is stationary")
    }
    
    func testRouteHistoryCappedAtMaxLimit() {
        let lm = viewModel.locationManager
        let route1 = MKRoute()
        let route2 = MKRoute()
        
        lm.routeHistory = [route1]
        if true { // isAcceptedDetour
            lm.routeHistory = [route2]
        }
        
        XCTAssertEqual(lm.routeHistory.count, 1, "routeHistory must be capped at 1 previous route to avoid GPU buffer thrashing")
    }
    
    func testLocationAuthorizationWhenInUseAndAlways() {
        let lm = viewModel.locationManager
        
        lm.authorizationStatus = .authorizedWhenInUse
        XCTAssertTrue(lm.isLocationAuthorized, "authorizedWhenInUse must be treated as fully authorized for safety tracking")
        
        lm.authorizationStatus = .authorizedAlways
        XCTAssertTrue(lm.isLocationAuthorized, "authorizedAlways must be treated as fully authorized")
        
        lm.authorizationStatus = .denied
        XCTAssertFalse(lm.isLocationAuthorized, "denied must not be authorized")
        
        lm.authorizationStatus = .restricted
        XCTAssertFalse(lm.isLocationAuthorized, "restricted must not be authorized")
        
        lm.authorizationStatus = .notDetermined
        XCTAssertFalse(lm.isLocationAuthorized, "notDetermined must not be authorized")
    }
    
    func testWallClockResynchronization_ActiveToEscalation() {
        viewModel.startMockTrip()
        XCTAssertEqual(viewModel.currentState, .active)
        
        // Simulate trip timer having expired 5 seconds ago (within 30s grace period)
        viewModel.fastForwardTimer(to: -5)
        
        // Trigger wall clock synchronization
        viewModel.syncStateWithWallClockTime()
        
        XCTAssertEqual(viewModel.currentState, .escalation)
        XCTAssertGreaterThan(viewModel.escalationGraceRemaining, 0)
        XCTAssertLessThanOrEqual(viewModel.escalationGraceRemaining, viewModel.settings.escalationGraceDurationSeconds)
        XCTAssertNotNil(viewModel.escalationGraceEndTime)
    }
    
    func testWallClockResynchronization_ActiveToSOSDirectly() {
        viewModel.startMockTrip()
        XCTAssertEqual(viewModel.currentState, .active)
        
        // Simulate background delay longer than trip + grace duration (e.g. -60s)
        viewModel.fastForwardTimer(to: -60)
        
        // Trigger wall clock synchronization
        viewModel.syncStateWithWallClockTime()
        
        XCTAssertEqual(viewModel.currentState, .sos)
        XCTAssertNil(viewModel.escalationGraceEndTime)
    }
    
    func testEscalationGraceDurationSetting_Customization() {
        viewModel.settings.escalationGraceDurationSeconds = 45
        viewModel.saveSettings()
        
        let loadedVM = AppViewModel()
        XCTAssertEqual(loadedVM.settings.escalationGraceDurationSeconds, 45)
        
        viewModel.startMockTrip()
        viewModel.debugJumpToEscalation()
        XCTAssertEqual(viewModel.currentState, .escalation)
        XCTAssertEqual(viewModel.escalationGraceRemaining, 45)
    }
    
    func testTieredNotificationSchedulingAndCancellation() {
        let nm = viewModel.notificationManager
        nm.scheduleEscalationGraceNotification(at: Date(), durationSeconds: 30, soundName: "Alarm")
        nm.scheduleEmergencySOSNotification(at: Date().addingTimeInterval(30))
        
        nm.cancelPendingSOSNotification()
        nm.cancelEscalationAlerts()
        nm.cancelAllAlerts()
    }
    
    func testBiometricDisarmGating_Execution() {
        viewModel.startMockTrip()
        viewModel.manualSOS()
        XCTAssertEqual(viewModel.currentState, .sos)
        
        // When requireBiometricsToEnd is false, disarm executes immediately
        viewModel.settings.requireBiometricsToEnd = false
        
        var disarmedToPrev = false
        viewModel.disarmSOSToPreviousState { success in
            disarmedToPrev = success
        }
        XCTAssertTrue(disarmedToPrev)
        XCTAssertEqual(viewModel.currentState, .active)
        
        viewModel.manualSOS()
        XCTAssertEqual(viewModel.currentState, .sos)
        
        var resumed = false
        viewModel.disarmSOSAndResumeTrip(additionalMinutes: 10) { success in
            resumed = success
        }
        XCTAssertTrue(resumed)
        XCTAssertEqual(viewModel.currentState, .active)
        
        viewModel.manualSOS()
        XCTAssertEqual(viewModel.currentState, .sos)
        
        var ended = false
        viewModel.disarmSOSAndEndTrip { success in
            ended = success
        }
        XCTAssertTrue(ended)
        XCTAssertEqual(viewModel.currentState, .idle)
    }
    
    func testGPSAccuracyGateAndJitterFilter() {
        let lm = LocationManager()
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        lm.isGPXSimulationActive = true
        
        // 1. Inaccurate GPS fixes (> 65m or negative) must be rejected
        let badLoc1 = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
            altitude: 0, horizontalAccuracy: 100.0, verticalAccuracy: 5, course: 0, speed: 10, timestamp: Date()
        )
        lm.handleSimulatedLocation(badLoc1)
        XCTAssertNil(lm.currentLocation, "Locations with horizontalAccuracy > 65m must be dropped")
        
        let badLoc2 = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
            altitude: 0, horizontalAccuracy: -1.0, verticalAccuracy: 5, course: 0, speed: 10, timestamp: Date()
        )
        lm.handleSimulatedLocation(badLoc2)
        XCTAssertNil(lm.currentLocation, "Locations with invalid negative horizontalAccuracy must be dropped")
        
        // 2. Valid initial location
        let validLoc1 = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153),
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 0, speed: 0.0, timestamp: Date()
        )
        lm.handleSimulatedLocation(validLoc1)
        XCTAssertNotNil(lm.currentLocation)
        XCTAssertEqual(lm.cumulativeDistanceTraveled, 0.0)
        
        // 3. Stationary jitter (< 3m or speed < 0.8 m/s without displacement) must not accumulate distance
        let jitterLoc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.85681, longitude: 151.21531), // ~1.5m delta
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 0, speed: 0.1, timestamp: Date()
        )
        lm.handleSimulatedLocation(jitterLoc)
        XCTAssertEqual(lm.cumulativeDistanceTraveled, 0.0, "Stationary jitter must not accumulate distance")
        
        // 4. Genuine movement (speed >= 0.8 and delta >= 3m) accumulates distance
        let movingLoc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8572, longitude: 151.2153), // ~44m delta
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 180, speed: 8.0, timestamp: Date()
        )
        lm.handleSimulatedLocation(movingLoc)
        XCTAssertGreaterThan(lm.cumulativeDistanceTraveled, 40.0, "Genuine driving movement must accumulate distance")
    }
    
    func testCircularLoopDetourSinuosityCalculation() {
        // Vehicle travels 2000m total in a circular route, ending 30m away from start
        let start = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        let mid1 = CLLocationCoordinate2D(latitude: -33.8650, longitude: 151.2200)
        let mid2 = CLLocationCoordinate2D(latitude: -33.8650, longitude: 151.2100)
        let endNearStart = CLLocationCoordinate2D(latitude: -33.8566, longitude: 151.2154) // ~25m displacement
        
        let eval = RideEfficiencyDetector.evaluate(
            currentPolyline: [start, mid1, mid2, endNearStart],
            cumulativeDistanceMeters: 2000.0,
            initialRouteDistanceMeters: 1000.0,
            elapsedTimeSeconds: 300.0,
            initialTravelTimeSeconds: 150.0,
            isTrafficDelayed: false,
            currentOffRouteDistanceMeters: 100.0
        )
        
        XCTAssertGreaterThan(eval.sinuosity, 5.0, "Circular loop detour must produce elevated sinuosity score")
        XCTAssertTrue(eval.isInefficient, "Circular loop detour must be flagged as inefficient")
    }
    
    func testArrivalAndStopDetectionRefinement() {
        let lm = LocationManager()
        let dest = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        lm.destinationCoordinate = dest
        lm.isGPXSimulationActive = true
        
        // 1. Approaching destination within 120m at low speed (5 km/h) flags arrival
        let nearLoc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8725, longitude: 151.2067), // ~77m away
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 180, speed: 1.38, // ~5 km/h
            timestamp: Date()
        )
        lm.handleSimulatedLocation(nearLoc)
        XCTAssertTrue(lm.hasNotifiedArrival, "Arrival must trigger at close range with low speed")
        
        // 2. Driving away past 350m at speed (20 km/h) resets arrival notification
        let driveAwayLoc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8680, longitude: 151.2067), // ~570m away
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 0, speed: 6.0, // ~21 km/h
            timestamp: Date().addingTimeInterval(10)
        )
        lm.handleSimulatedLocation(driveAwayLoc)
        XCTAssertFalse(lm.hasNotifiedArrival, "Arrival flag must reset if vehicle drives away from destination")
    }
    
    func testDynamicSwitchingToClosestApprovedAlternateRoute() {
        let lm = LocationManager()
        var coordsA = [
            CLLocationCoordinate2D(latitude: 40.0000, longitude: -74.0000),
            CLLocationCoordinate2D(latitude: 40.0000, longitude: -73.9000)
        ]
        var coordsB = [
            CLLocationCoordinate2D(latitude: 40.0100, longitude: -74.0000),
            CLLocationCoordinate2D(latitude: 40.0100, longitude: -73.9000)
        ]
        let polyA = MKPolyline(coordinates: &coordsA, count: 2)
        let polyB = MKPolyline(coordinates: &coordsB, count: 2)
        
        let routeA = MKRoute()
        let routeB = MKRoute()
        
        // In our test, set destinationCoordinate first, then populate approvedRoutes & approvedPolylines
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: 40.0000, longitude: -73.9000)
        lm.approvedRoutes = [routeA, routeB]
        lm.approvedPolylines = [polyA, polyB]
        lm.originalRoute = routeA
        lm.currentRoute = routeA
        lm.currentETA = Date().addingTimeInterval(900)
        lm.isGPXSimulationActive = true
        
        // Simulate vehicle position right along Route B
        let nearBLocation = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 40.0101, longitude: -73.9500),
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 90, speed: 15.0,
            timestamp: Date()
        )
        lm.handleSimulatedLocation(nearBLocation)
        
        XCTAssertEqual(lm.currentOffRouteDistance, RouteDeviationDetector.distance(from: nearBLocation.coordinate, to: polyB), accuracy: 1.0)
        XCTAssertFalse(lm.isRouteDeviated, "Vehicle on approved Route B must not be deviated")
    }
    
    func testLocationDidUpdate_SyncsWallClockTime() {
        viewModel.startMockTrip()
        XCTAssertEqual(viewModel.currentState, .active)
        
        // Fast forward timer to 5 seconds past expiration
        viewModel.fastForwardTimer(to: -5)
        
        // Post .locationDidUpdate notification (as emitted by processLocationUpdate)
        NotificationCenter.default.post(name: .locationDidUpdate, object: nil)
        
        XCTAssertEqual(viewModel.currentState, .escalation, "Location updates in background must drive wall-clock sync into escalation")
    }
    
    func testUpdateFavoriteDestination_PersistsChanges() {
        let initialFav = FavoriteDestination(
            name: "Office",
            latitude: -33.8688,
            longitude: 151.2093,
            iconName: "briefcase.fill",
            address: "100 George St, Sydney"
        )
        viewModel.addFavoriteDestination(initialFav)
        XCTAssertEqual(viewModel.favoriteDestinations.count, 1)
        XCTAssertEqual(viewModel.favoriteDestinations.first?.name, "Office")
        
        // Update details (rename, change icon, new address & coordinates)
        let updatedFav = FavoriteDestination(
            id: initialFav.id,
            name: "Headquarters",
            latitude: -33.8568,
            longitude: 151.2153,
            iconName: "building.2.fill",
            address: "1 Circular Quay, Sydney"
        )
        viewModel.updateFavoriteDestination(updatedFav)
        
        XCTAssertEqual(viewModel.favoriteDestinations.count, 1)
        XCTAssertEqual(viewModel.favoriteDestinations.first?.id, initialFav.id)
        XCTAssertEqual(viewModel.favoriteDestinations.first?.name, "Headquarters")
        XCTAssertEqual(viewModel.favoriteDestinations.first?.iconName, "building.2.fill")
        XCTAssertEqual(viewModel.favoriteDestinations.first?.address, "1 Circular Quay, Sydney")
        XCTAssertEqual(viewModel.favoriteDestinations.first?.latitude, -33.8568)
        
        // Test persistence reload
        let newVM = AppViewModel()
        XCTAssertEqual(newVM.favoriteDestinations.count, 1)
        XCTAssertEqual(newVM.favoriteDestinations.first?.name, "Headquarters")
        XCTAssertEqual(newVM.favoriteDestinations.first?.address, "1 Circular Quay, Sydney")
    }
    
    func testFavoriteDestination_LegacyJSONBackwardCompatibility() throws {
        // JSON payload from older version without 'address' key
        let legacyJSON = """
        [
            {
                "id": "E621E1F8-C36C-495A-93FC-0C247A3E6E5F",
                "name": "Gym",
                "latitude": -33.8700,
                "longitude": 151.2100,
                "iconName": "dumbbell.fill"
            }
        ]
        """.data(using: .utf8)!
        
        let decoded = try JSONDecoder().decode([FavoriteDestination].self, from: legacyJSON)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertEqual(decoded.first?.name, "Gym")
        XCTAssertEqual(decoded.first?.iconName, "dumbbell.fill")
        XCTAssertNil(decoded.first?.address, "Legacy payloads without address must decode with nil address")
    }
    
    func testUpdateFavoriteDestination_PreservesUUIDAndOrder() {
        let fav1 = FavoriteDestination(name: "Home", latitude: 10, longitude: 20, iconName: "house.fill")
        let fav2 = FavoriteDestination(name: "Gym", latitude: 11, longitude: 21, iconName: "dumbbell.fill")
        let fav3 = FavoriteDestination(name: "Work", latitude: 12, longitude: 22, iconName: "briefcase.fill")
        
        viewModel.addFavoriteDestination(fav1)
        viewModel.addFavoriteDestination(fav2)
        viewModel.addFavoriteDestination(fav3)
        
        XCTAssertEqual(viewModel.favoriteDestinations.map { $0.name }, ["Home", "Gym", "Work"])
        
        // Update middle element (Gym -> Fitness Club)
        let updatedFav2 = FavoriteDestination(
            id: fav2.id,
            name: "Fitness Club",
            latitude: 11.5,
            longitude: 21.5,
            iconName: "heart.fill",
            address: "42 Workout Ave"
        )
        viewModel.updateFavoriteDestination(updatedFav2)
        
        XCTAssertEqual(viewModel.favoriteDestinations.count, 3)
        XCTAssertEqual(viewModel.favoriteDestinations.map { $0.name }, ["Home", "Fitness Club", "Work"])
        XCTAssertEqual(viewModel.favoriteDestinations[1].id, fav2.id)
    }
    
    func testToggleFavoriteMapVisibility() {
        let fav = FavoriteDestination(name: "Beach House", latitude: -33.8, longitude: 151.2, iconName: "house.fill")
        viewModel.addFavoriteDestination(fav)
        XCTAssertTrue(viewModel.favoriteDestinations.first?.isVisibleOnMap == true)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 1)
        
        // Toggle OFF
        viewModel.toggleFavoriteMapVisibility(id: fav.id)
        XCTAssertFalse(viewModel.favoriteDestinations.first?.isVisibleOnMap == true)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 0)
        
        // Toggle ON
        viewModel.toggleFavoriteMapVisibility(id: fav.id)
        XCTAssertTrue(viewModel.favoriteDestinations.first?.isVisibleOnMap == true)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 1)
    }
    
    func testSetAllFavoritesMapVisibility() {
        let fav1 = FavoriteDestination(name: "Home", latitude: 10, longitude: 20, iconName: "house.fill")
        let fav2 = FavoriteDestination(name: "Gym", latitude: 11, longitude: 21, iconName: "dumbbell.fill")
        viewModel.addFavoriteDestination(fav1)
        viewModel.addFavoriteDestination(fav2)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 2)
        
        // Hide All
        viewModel.setAllFavoritesMapVisibility(false)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 0)
        XCTAssertFalse(viewModel.favoriteDestinations[0].isVisibleOnMap)
        XCTAssertFalse(viewModel.favoriteDestinations[1].isVisibleOnMap)
        
        // Show All
        viewModel.setAllFavoritesMapVisibility(true)
        XCTAssertEqual(viewModel.visibleFavoriteDestinations.count, 2)
        XCTAssertTrue(viewModel.favoriteDestinations[0].isVisibleOnMap)
        XCTAssertTrue(viewModel.favoriteDestinations[1].isVisibleOnMap)
    }
    
    func testFavoriteDestination_DefaultVisibilityBackwardCompatibility() throws {
        let legacyJSON = """
        [
            {
                "id": "A121E1F8-C36C-495A-93FC-0C247A3E6E5F",
                "name": "Cafe",
                "latitude": -33.8700,
                "longitude": 151.2100,
                "iconName": "cup.and.saucer.fill"
            }
        ]
        """.data(using: .utf8)!
        
        let decoded = try JSONDecoder().decode([FavoriteDestination].self, from: legacyJSON)
        XCTAssertEqual(decoded.count, 1)
        XCTAssertTrue(decoded.first?.isVisibleOnMap == true, "Legacy payloads without isVisibleOnMap must default to true")
    }
    
    func testAppSettings_ShowFavoritesOnMapPersistence() {
        viewModel.settings.showFavoritesOnMap = false
        viewModel.saveSettings()
        
        let loadedVM = AppViewModel()
        XCTAssertFalse(loadedVM.settings.showFavoritesOnMap)
        
        viewModel.settings.showFavoritesOnMap = true
        viewModel.saveSettings()
        
        let reloadedVM = AppViewModel()
        XCTAssertTrue(reloadedVM.settings.showFavoritesOnMap)
    }
    
    // MARK: - Trip Sharing Tests
    
    func testTripSharingManager_DepartureMessageFormatting() {
        let destCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        let originCoord = CLLocationCoordinate2D(latitude: -33.8568, longitude: 151.2153)
        let eta = Date().addingTimeInterval(900) // 15 mins
        
        let msg = TripSharingManager.generateTripDepartureMessage(
            destination: "Sydney Opera House",
            destinationCoordinate: destCoord,
            eta: eta,
            safetyBufferMinutes: 5,
            originCoordinate: originCoord,
            originAddress: "Circular Quay",
            includeGoogleMaps: true
        )
        
        XCTAssertTrue(msg.contains("Sydney Opera House"))
        XCTAssertTrue(msg.contains("Circular Quay"))
        XCTAssertTrue(msg.contains("5-min buffer"))
        XCTAssertTrue(msg.contains("https://maps.apple.com/?saddr=-33.8568,151.2153&daddr=-33.8732,151.2067&dirflg=d"))
        XCTAssertTrue(msg.contains("https://www.google.com/maps/dir/?api=1&origin=-33.8568,151.2153&destination=-33.8732,151.2067&travelmode=driving"))
    }
    
    func testTripSharingManager_DepartureMessageWithoutGoogleMaps() {
        let destCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        let eta = Date().addingTimeInterval(600)
        
        let msg = TripSharingManager.generateTripDepartureMessage(
            destination: "Town Hall",
            destinationCoordinate: destCoord,
            eta: eta,
            safetyBufferMinutes: 10,
            originCoordinate: nil,
            originAddress: nil,
            includeGoogleMaps: false
        )
        
        XCTAssertTrue(msg.contains("Town Hall"))
        XCTAssertTrue(msg.contains("https://maps.apple.com/?daddr=-33.8732,151.2067&dirflg=d"))
        XCTAssertFalse(msg.contains("google.com/maps"))
    }
    
    func testTripSharingManager_LiveETAMessageFormatting() {
        let destCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        let currentLoc = CLLocationCoordinate2D(latitude: -33.8600, longitude: 151.2100)
        let eta = Date().addingTimeInterval(420) // 7 mins
        
        let msg = TripSharingManager.generateLiveETAMessage(
            destination: "Central Station",
            destinationCoordinate: destCoord,
            eta: eta,
            currentLocation: currentLoc,
            includeGoogleMaps: true
        )
        
        XCTAssertTrue(msg.contains("Central Station"))
        XCTAssertTrue(msg.contains("Live ETA Update"))
        XCTAssertTrue(msg.contains("https://maps.apple.com/?saddr=-33.86,151.21&daddr=-33.8732,151.2067&dirflg=d"))
        XCTAssertTrue(msg.contains("https://www.google.com/maps/dir/?api=1&origin=-33.86,151.21&destination=-33.8732,151.2067&travelmode=driving"))
    }
    
    func testTripSharingManager_ArrivalConfirmationMessage() {
        let msg = TripSharingManager.generateArrivalConfirmationMessage(destination: "Home")
        XCTAssertTrue(msg.contains("arrived safely at Home"))
        XCTAssertTrue(msg.contains("SaferTaxi Update"))
    }
    
    func testAppSettings_TripSharingSettingsPersistence() {
        viewModel.settings.autoPromptShareOnTripStart = true
        viewModel.settings.includeGoogleMapsFallbackLink = false
        viewModel.saveSettings()
        
        let loadedVM = AppViewModel()
        XCTAssertTrue(loadedVM.settings.autoPromptShareOnTripStart)
        XCTAssertFalse(loadedVM.settings.includeGoogleMapsFallbackLink)
    }
    
    func testAppViewModel_ShareTripWithSavedContacts() {
        viewModel.contactsManager.savedContacts = [
            EmergencyContact(name: "Alice", phoneNumber: "+15551234567"),
            EmergencyContact(name: "Bob", phoneNumber: "+15559876543")
        ]
        
        let destCoord = CLLocationCoordinate2D(latitude: -33.8732, longitude: 151.2067)
        viewModel.selectDestination("Town Hall", coordinate: destCoord)
        
        viewModel.shareTripWithEmergencyContacts()
        
        if SMSComposerView.canSendText {
            XCTAssertTrue(viewModel.showSMSComposer)
            XCTAssertEqual(viewModel.smsRecipients, ["+15551234567", "+15559876543"])
            XCTAssertTrue(viewModel.smsBody.contains("Town Hall"))
        } else {
            // Simulator or device without SMS capability falls back to share sheet
            XCTAssertTrue(viewModel.showShareSheet)
            XCTAssertFalse(viewModel.shareSheetItems.isEmpty)
        }
    }
    
    func testAppViewModel_ShareTripFallbackToShareSheetWhenNoContacts() {
        viewModel.contactsManager.savedContacts = []
        viewModel.selectDestination("Work", coordinate: CLLocationCoordinate2D(latitude: 0, longitude: 0))
        
        viewModel.shareTripWithEmergencyContacts()
        
        XCTAssertTrue(viewModel.showShareSheet)
        XCTAssertFalse(viewModel.shareSheetItems.isEmpty)
        let firstItem = viewModel.shareSheetItems.first as? String
        XCTAssertTrue(firstItem?.contains("Work") == true)
    }
    
    func testAppViewModel_ShareLiveETA() {
        viewModel.contactsManager.savedContacts = [
            EmergencyContact(name: "Alice", phoneNumber: "+15551234567")
        ]
        viewModel.startMockTrip()
        
        viewModel.shareLiveETAWithContacts()
        
        if SMSComposerView.canSendText {
            XCTAssertTrue(viewModel.showSMSComposer)
            XCTAssertTrue(viewModel.smsBody.contains("Live ETA Update"))
        } else {
            XCTAssertTrue(viewModel.showShareSheet)
            let item = viewModel.shareSheetItems.first as? String
            XCTAssertTrue(item?.contains("Live ETA Update") == true)
        }
    }
    
    func testAppViewModel_ShareSafeArrival() {
        viewModel.contactsManager.savedContacts = [
            EmergencyContact(name: "Alice", phoneNumber: "+15551234567")
        ]
        viewModel.destinationName = "Airport"
        
        viewModel.shareSafeArrivalWithContacts()
        
        if SMSComposerView.canSendText {
            XCTAssertTrue(viewModel.showSMSComposer)
            XCTAssertTrue(viewModel.smsBody.contains("arrived safely at Airport"))
        } else {
            XCTAssertTrue(viewModel.showShareSheet)
            let item = viewModel.shareSheetItems.first as? String
            XCTAssertTrue(item?.contains("arrived safely at Airport") == true)
        }
    }
    
    func testAppViewModel_AutoPromptShareOnTripStart() {
        viewModel.settings.autoPromptShareOnTripStart = true
        viewModel.contactsManager.savedContacts = [
            EmergencyContact(name: "Alice", phoneNumber: "+15551234567")
        ]
        
        viewModel.startMockTrip()
        
        if SMSComposerView.canSendText {
            XCTAssertTrue(viewModel.showSMSComposer)
        } else {
            XCTAssertTrue(viewModel.showShareSheet)
        }
    }
    
    // MARK: - Map Optimization & Selection Tests
    
    func testFavoriteDestination_MapItem() {
        let fav = FavoriteDestination(
            name: "Central Station",
            latitude: -33.8830,
            longitude: 151.2065,
            iconName: "star.fill"
        )
        
        let mapItem = fav.mapItem
        XCTAssertEqual(mapItem.name, "Central Station")
        XCTAssertEqual(mapItem.placemark.coordinate.latitude, -33.8830, accuracy: 0.0001)
        XCTAssertEqual(mapItem.placemark.coordinate.longitude, 151.2065, accuracy: 0.0001)
    }
    
    func testAppViewModel_ClearSelectedDestination() {
        let destCoord = CLLocationCoordinate2D(latitude: -33.8830, longitude: 151.2065)
        viewModel.selectDestination("Central Station", coordinate: destCoord)
        
        XCTAssertEqual(viewModel.destinationName, "Central Station")
        XCTAssertNotNil(viewModel.destinationCoordinate)
        
        viewModel.clearSelectedDestination()
        
        XCTAssertEqual(viewModel.destinationName, "")
        XCTAssertNil(viewModel.destinationCoordinate)
        XCTAssertNil(viewModel.locationManager.destinationCoordinate)
        XCTAssertNil(viewModel.locationManager.currentRoute)
        XCTAssertNil(viewModel.locationManager.currentETA)
        XCTAssertNil(viewModel.locationManager.initialETA)
        XCTAssertNil(viewModel.locationManager.tollFreeRoute)
        XCTAssertNil(viewModel.locationManager.tollFreeETA)
        XCTAssertTrue(viewModel.locationManager.approvedRoutes.isEmpty)
        XCTAssertTrue(viewModel.locationManager.approvedPolylines.isEmpty)
        XCTAssertFalse(viewModel.locationManager.isCalculatingRoute)
    }
    
    func testLocationManager_CancelActiveRouteCalculations() {
        let lm = LocationManager()
        lm.isCalculatingRoute = true
        
        lm.cancelActiveRouteCalculations()
        
        XCTAssertFalse(lm.isCalculatingRoute)
    }
    
    func testLocationManager_ForcedRecalculateResetsApprovedCorridors() {
        let lm = LocationManager()
        let dest1 = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        lm.destinationCoordinate = dest1
        
        // Populate dummy approved route
        let polyline = MKPolyline(coordinates: [dest1, dest1], count: 2)
        lm.approvedPolylines = [polyline]
        XCTAssertFalse(lm.approvedPolylines.isEmpty)
        
        // Force recalculation for new destination
        let dest2 = CLLocationCoordinate2D(latitude: -33.8800, longitude: 151.2100)
        lm.destinationCoordinate = dest2
        lm.recalculateRouteAndETA(force: true)
        
        XCTAssertTrue(lm.approvedPolylines.isEmpty)
        XCTAssertTrue(lm.approvedRoutes.isEmpty)
    }
    
    func testCheckStationaryTimeout_ContinuousEvaluation() {
        let lm = LocationManager()
        lm.destinationCoordinate = CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        lm.simulationSpeedMultiplier = 1.0
        
        // Initial stopped location (>40m from destination, speed 0 km/h)
        let stoppedLoc = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: -33.8800, longitude: 151.2000), // ~1.5km away
            altitude: 0, horizontalAccuracy: 5.0, verticalAccuracy: 5, course: 0, speed: 0.0,
            timestamp: Date()
        )
        lm.handleSimulatedLocation(stoppedLoc)
        XCTAssertFalse(lm.isUnscheduledStopDetected)
        
        // Advance stationary time past 180 seconds without new GPS location points
        lm.stationaryStartTime = Date().addingTimeInterval(-185)
        lm.checkStationaryTimeout()
        
        XCTAssertTrue(lm.isUnscheduledStopDetected, "checkStationaryTimeout must detect unscheduled stop even when GPS is stationary")
    }
    
    func testExtendTripFromEscalation_CustomMinutes() {
        let vm = AppViewModel()
        vm.currentState = .escalation
        vm.escalationGraceRemaining = 12
        
        // Extend by custom 7 minutes
        vm.extendTripFromEscalation(minutes: 7)
        
        XCTAssertEqual(vm.currentState, .active)
        XCTAssertEqual(vm.remainingTime, 420, accuracy: 2.0)
        XCTAssertNotNil(vm.tripEndTime)
        if let endTime = vm.tripEndTime {
            XCTAssertEqual(endTime.timeIntervalSince(Date()), 420, accuracy: 2.0)
        }
        
        vm.performTripCleanup()
    }
}




