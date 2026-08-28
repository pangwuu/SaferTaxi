import Foundation
import UserNotifications

@Observable
class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    var isNotificationAuthorized = false
    
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
        checkStatus()
    }
    
    func checkStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.isNotificationAuthorized = (settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional)
            }
        }
    }
    
    func requestPermissions(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            center.getNotificationSettings { settings in
                DispatchQueue.main.async {
                    self.isNotificationAuthorized = granted
                    completion(granted)
                }
            }
        }
    }
    
    func scheduleAlert(at date: Date, soundName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Trip Timer Expired"
        content.body = "Are you safe? Open SaferTaxi immediately to confirm."
        content.categoryIdentifier = "ST_EXPIRATION_ALERT"
        content.sound = UNNotificationSound.default
        
        let timeInterval = date.timeIntervalSince(Date())
        guard timeInterval > 0 else { return }
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: timeInterval, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiExpirationAlert", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleEscalationGraceNotification(at date: Date, durationSeconds: Int, soundName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Safety Check: Trip Timer Expired"
        content.body = "Confirm you are safe within \(durationSeconds) seconds to prevent emergency escalation."
        content.categoryIdentifier = "ST_EXPIRATION_ALERT"
        content.sound = UNNotificationSound.default
        
        let timeInterval = max(0.1, date.timeIntervalSince(Date()))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: timeInterval, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiEscalationGraceAlert", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func cancelAllAlerts() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
    
    func cancelPendingSOSNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["SaferTaxiEmergencySOS"])
    }
    
    func cancelEscalationAlerts() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [
            "SaferTaxiExpirationAlert",
            "SaferTaxiEscalationGraceAlert",
            "SaferTaxiEmergencySOS"
        ])
    }
    
    func scheduleETAPushNotification(newETA: Date) {
        let content = UNMutableNotificationContent()
        content.title = "Ride Timer Extended"
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        content.body = "Traffic delayed arrival. Safety timer extended to \(formatter.string(from: newETA))."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiETAExtension", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleTestPushNotification() {
        let content = UNMutableNotificationContent()
        content.title = "[TEST] SaferTaxi Safety Alert"
        content.body = "This is a sample test notification. Your emergency alerts and alarm sounds are configured properly."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiTestNotification", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleArrivalReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Destination Reached"
        content.body = "It looks like you've arrived. Open SaferTaxi to confirm you're safe."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiArrivalReminder", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleUnscheduledStopNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Unscheduled Stop Detected"
        content.body = "Vehicle stopped for >3 mins. Open app to check in."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiUnscheduledStop", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleRouteDeviationNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Route Deviation Detected"
        content.body = "Off planned route. Open app to confirm you're safe (SOS in 30s)."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiRouteDeviation", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleEmergencySOSNotification(at date: Date? = nil) {
        let content = UNMutableNotificationContent()
        content.title = "EMERGENCY SOS ENGAGED"
        content.body = "Emergency SOS active. Live GPS location shared with emergency contacts."
        content.categoryIdentifier = "ST_EMERGENCY_SOS"
        content.sound = UNNotificationSound.default
        
        let timeInterval: TimeInterval
        if let targetDate = date {
            timeInterval = max(0.1, targetDate.timeIntervalSince(Date()))
        } else {
            timeInterval = 0.1
        }
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: timeInterval, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiEmergencySOS", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleInefficientRideNotification(details: String) {
        let content = UNMutableNotificationContent()
        content.title = "Long Detour Detected"
        content.body = details.isEmpty ? "Possible detour detected (+30% longer than expected)." : details
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiInefficientRide", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    // UNUserNotificationCenterDelegate
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let category = response.notification.request.content.categoryIdentifier
        if category == "ST_EXPIRATION_ALERT" || category == "ST_EMERGENCY_SOS" {
            NotificationCenter.default.post(name: .alertTapped, object: nil)
        }
        completionHandler()
    }
}

extension Notification.Name {
    static let alertTapped = Notification.Name("alertTapped")
}
