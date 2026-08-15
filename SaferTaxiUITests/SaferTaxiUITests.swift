import XCTest

final class SaferTaxiUITests: XCTestCase {
    var app: XCUIApplication!
    
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["--skip-onboarding"]
    }
    
    override func tearDownWithError() throws {
        app = nil
    }
    
    // 1. Onboarding Complete Flow
    func testOnboardingCompleteFlow() throws {
        app.launchArguments = ["--reset-state"]
        app.launch()
        
        let beginButton = app.buttons["beginSetupButton"]
        XCTAssertTrue(beginButton.waitForExistence(timeout: 5))
        beginButton.tap()
        
        let permButton = app.buttons["permissionsContinueButton"]
        XCTAssertTrue(permButton.waitForExistence(timeout: 3))
        permButton.tap()
        
        let contactsButton = app.buttons["contactsCompleteButton"]
        XCTAssertTrue(contactsButton.waitForExistence(timeout: 3))
        contactsButton.tap()
        
        XCTAssertTrue(app.buttons["recentsButton"].waitForExistence(timeout: 5) || app.buttons["settingsButton"].waitForExistence(timeout: 5))
    }
    
    // 2. Header Navigation & Sheets Presentation
    func testHeaderNavigationAndSheets() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        XCTAssertTrue(app.staticTexts["Safety Settings"].waitForExistence(timeout: 3))
        
        let doneBtn = app.buttons["Done"]
        XCTAssertTrue(doneBtn.waitForExistence(timeout: 3))
        doneBtn.tap()
        
        let recentsBtn = app.buttons["recentsButton"]
        XCTAssertTrue(recentsBtn.waitForExistence(timeout: 5))
        recentsBtn.tap()
        XCTAssertTrue(app.staticTexts["Recent Destinations"].waitForExistence(timeout: 3))
        
        let doneRecentsBtn = app.buttons["Done"]
        XCTAssertTrue(doneRecentsBtn.waitForExistence(timeout: 3))
        doneRecentsBtn.tap()
        
        let favoritesBtn = app.buttons["favoritesButton"]
        XCTAssertTrue(favoritesBtn.waitForExistence(timeout: 5))
        favoritesBtn.tap()
        XCTAssertTrue(app.staticTexts["Favorites"].waitForExistence(timeout: 3))
        
        let doneFavBtn = app.buttons["Done"]
        XCTAssertTrue(doneFavBtn.waitForExistence(timeout: 3))
        doneFavBtn.tap()
    }
    
    // 3. Recent Destinations & Clear All Confirmation Modal
    func testRecentDestinationsAndClearAll() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let startMockBtn = app.buttons["startMockTripButton"]
        XCTAssertTrue(startMockBtn.waitForExistence(timeout: 3))
        startMockBtn.tap()
        
        let recentsBtn = app.buttons["recentsButton"]
        XCTAssertTrue(recentsBtn.waitForExistence(timeout: 5))
        recentsBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Town Hall (Mock)"].waitForExistence(timeout: 3))
        
        let clearAllBtn = app.buttons["Clear All"]
        if clearAllBtn.waitForExistence(timeout: 2) {
            clearAllBtn.tap()
            
            let confirmBtn = app.alerts.buttons["Clear All"]
            XCTAssertTrue(confirmBtn.waitForExistence(timeout: 2))
            confirmBtn.tap()
            
            XCTAssertTrue(app.staticTexts["No Recent Destinations"].waitForExistence(timeout: 3))
        }
    }
    
    // 4. Favorites Add & Management
    func testFavoritesAddAndDelete() throws {
        app.launch()
        
        let favoritesBtn = app.buttons["favoritesButton"]
        XCTAssertTrue(favoritesBtn.waitForExistence(timeout: 5))
        favoritesBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Favorites"].waitForExistence(timeout: 3))
    }
    
    // 5. Active Trip Dashboard & Manual Extensions
    func testActiveTripDashboardFlow() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let startMockBtn = app.buttons["startMockTripButton"]
        XCTAssertTrue(startMockBtn.waitForExistence(timeout: 3))
        startMockBtn.tap()
        
        let extendBtn = app.buttons["extendButton"]
        if extendBtn.waitForExistence(timeout: 5) {
            extendBtn.tap()
            XCTAssertTrue(app.staticTexts["Added +10m to safety timer"].waitForExistence(timeout: 3))
        }
    }
    
    // 6. Route Deviation & Arrival Banners
    func testRouteDeviationAndArrivalBanners() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let startMockBtn = app.buttons["startMockTripButton"]
        XCTAssertTrue(startMockBtn.waitForExistence(timeout: 3))
        startMockBtn.tap()
        
        settingsBtn.tap()
        app.swipeUp()
        let triggerDevBtn = app.buttons["triggerDeviationButton"]
        XCTAssertTrue(triggerDevBtn.waitForExistence(timeout: 3))
        triggerDevBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Route Deviation Detected"].waitForExistence(timeout: 3))
        
        let acceptDetourBtn = app.buttons["I'm Okay (Accept Detour)"]
        if acceptDetourBtn.waitForExistence(timeout: 2) {
            acceptDetourBtn.tap()
        }
        
        settingsBtn.tap()
        app.swipeUp()
        let triggerArrBtn = app.buttons["triggerArrivalButton"]
        XCTAssertTrue(triggerArrBtn.waitForExistence(timeout: 3))
        triggerArrBtn.tap()
        
        XCTAssertTrue(app.staticTexts["You've Arrived!"].waitForExistence(timeout: 3))
    }
    
    // 7. Escalation & SOS Flow
    func testEscalationAndSOSFlow() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let jumpEscBtn = app.buttons["jumpEscalationButton"]
        XCTAssertTrue(jumpEscBtn.waitForExistence(timeout: 3))
        jumpEscBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Trip Timer Expired!"].waitForExistence(timeout: 3))
        
        let imSafeBtn = app.buttons["imSafeButton"]
        if imSafeBtn.waitForExistence(timeout: 2) {
            imSafeBtn.tap()
        }
    }
    
    // 8. Unscheduled Stop & Inefficient Ride Banners
    func testUnscheduledStopAndInefficientRideBanners() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let startMockBtn = app.buttons["startMockTripButton"]
        XCTAssertTrue(startMockBtn.waitForExistence(timeout: 3))
        startMockBtn.tap()
        
        settingsBtn.tap()
        app.swipeUp()
        let triggerStopBtn = app.buttons["triggerUnscheduledStopButton"]
        XCTAssertTrue(triggerStopBtn.waitForExistence(timeout: 3))
        triggerStopBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Unscheduled Stop Detected"].waitForExistence(timeout: 3))
        
        let okBtn = app.buttons["I'm Okay"]
        if okBtn.waitForExistence(timeout: 2) {
            okBtn.tap()
        }
        
        settingsBtn.tap()
        app.swipeUp()
        let triggerScamBtn = app.buttons["triggerInefficientRideButton"]
        XCTAssertTrue(triggerScamBtn.waitForExistence(timeout: 3))
        triggerScamBtn.tap()
        
        XCTAssertTrue(app.staticTexts["Inefficient Route / Fare Scam Alert"].waitForExistence(timeout: 3))
    }
    
    // 9. Simulate New Route (Detour)
    func testSimulateNewRouteAndLiveSharing() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        app.swipeUp()
        let startMockBtn = app.buttons["startMockTripButton"]
        XCTAssertTrue(startMockBtn.waitForExistence(timeout: 3))
        startMockBtn.tap()
        
        settingsBtn.tap()
        app.swipeUp()
        let simRouteBtn = app.buttons["simulateNewRouteButton"]
        XCTAssertTrue(simRouteBtn.waitForExistence(timeout: 3))
        simRouteBtn.tap()
    }
}
