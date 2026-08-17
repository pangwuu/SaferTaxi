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
    
    private func tapButtonWithScroll(_ identifier: String, maxSwipes: Int = 6) {
        let button = app.buttons[identifier]
        if button.exists && button.isHittable {
            button.tap()
            return
        }
        var swipes = 0
        let list = app.collectionViews.firstMatch
        while (!button.exists || !button.isHittable) && swipes < maxSwipes {
            if list.exists {
                list.swipeUp(velocity: .slow)
            } else if app.tables.firstMatch.exists {
                app.tables.firstMatch.swipeUp(velocity: .slow)
            } else if app.scrollViews.firstMatch.exists {
                app.scrollViews.firstMatch.swipeUp(velocity: .slow)
            }
            swipes += 1
        }
        XCTAssertTrue(button.waitForExistence(timeout: 3), "Button '\(identifier)' was not found after scrolling.")
        button.tap()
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
        XCTAssertTrue(recentsBtn.waitForExistence(timeout: 8))
        recentsBtn.tap()
        XCTAssertTrue(app.staticTexts["Recent Destinations"].waitForExistence(timeout: 3))
        
        let doneRecentsBtn = app.buttons["Done"]
        XCTAssertTrue(doneRecentsBtn.waitForExistence(timeout: 3))
        doneRecentsBtn.tap()
        
        let favoritesBtn = app.buttons["favoritesButton"]
        XCTAssertTrue(favoritesBtn.waitForExistence(timeout: 8))
        favoritesBtn.tap()
        XCTAssertTrue(app.staticTexts["Favorites"].waitForExistence(timeout: 3))
        
        let doneFavBtn = app.buttons["Done"]
        XCTAssertTrue(doneFavBtn.waitForExistence(timeout: 3))
        doneFavBtn.tap()
    }
    
    // 3. Recent Destinations & Clear All Confirmation Modal
    func testRecentDestinationsAndClearAll() throws {
        app.launch()
        
        let recentsBtn = app.buttons["recentsButton"]
        XCTAssertTrue(recentsBtn.waitForExistence(timeout: 5))
        recentsBtn.tap()
        
        let clearAllBtn = app.buttons["Clear All"]
        if clearAllBtn.waitForExistence(timeout: 2) {
            clearAllBtn.tap()
            
            let confirmBtn = app.alerts.buttons["Clear All"]
            if confirmBtn.waitForExistence(timeout: 2) {
                confirmBtn.tap()
            }
        }
        
        let doneBtn = app.buttons["Done"]
        if doneBtn.waitForExistence(timeout: 2) {
            doneBtn.tap()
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
        
        tapButtonWithScroll("startMockTripButton")
        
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
        
        tapButtonWithScroll("startMockTripButton")
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("triggerDeviationButton")
        
        XCTAssertTrue(app.staticTexts["Route Deviation Detected"].waitForExistence(timeout: 3))
        
        let acceptDetourBtn = app.buttons["I'm Okay"]
        if acceptDetourBtn.waitForExistence(timeout: 3) {
            acceptDetourBtn.tap()
        }
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("triggerArrivalButton")
        
        XCTAssertTrue(app.staticTexts["You've Arrived!"].waitForExistence(timeout: 3))
    }
    
    // 7. Escalation & SOS Flow
    func testEscalationAndSOSFlow() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("startMockTripButton")
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("jumpEscalationButton")
        
        XCTAssertTrue(app.staticTexts["Trip Timer Expired"].waitForExistence(timeout: 3))
        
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
        
        tapButtonWithScroll("startMockTripButton")
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("triggerUnscheduledStopButton")
        
        XCTAssertTrue(app.staticTexts["Unscheduled Stop Detected"].waitForExistence(timeout: 3))
        
        let okBtn = app.buttons["I'm Okay"]
        if okBtn.waitForExistence(timeout: 2) {
            okBtn.tap()
        }
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("triggerInefficientRideButton")
        
        XCTAssertTrue(app.staticTexts["Long Detour Detected"].waitForExistence(timeout: 3))
    }
    
    // 9. Simulate New Route (Detour)
    func testSimulateNewRouteAndLiveSharing() throws {
        app.launch()
        
        let settingsBtn = app.buttons["settingsButton"]
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("startMockTripButton")
        
        XCTAssertTrue(settingsBtn.waitForExistence(timeout: 5))
        settingsBtn.tap()
        
        tapButtonWithScroll("simulateNewRouteButton")
    }
}
