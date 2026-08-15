import Foundation
import UserNotifications

@Observable
class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    var isNotificationAuthorized = false
    
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
        checkStatus()
        cancelAllAlerts()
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
        
        // Use standard system notification sound
        content.sound = UNNotificationSound.default
        
        let timeInterval = date.timeIntervalSince(Date())
        guard timeInterval > 0 else { return }
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: timeInterval, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiExpirationAlert", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Failed to add notification: \(error)")
            }
        }
    }
    
    func cancelAllAlerts() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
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
        content.body = "Everything okay with your ride? You've been stopped for 3 minutes."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiUnscheduledStop", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleRouteDeviationNotification() {
        let content = UNMutableNotificationContent()
        content.title = "⚠️ Route Deviation Detected"
        content.body = "Your ride has departed the expected route. Open SaferTaxi to check in (auto-escalating in 30s)."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiRouteDeviation", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleEmergencySOSNotification() {
        let content = UNMutableNotificationContent()
        content.title = "🚨 EMERGENCY SOS ENGAGED"
        content.body = "Trip expired or emergency triggered. Emergency contacts notified with your live GPS location."
        content.sound = UNNotificationSound.default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        let request = UNNotificationRequest(identifier: "SaferTaxiEmergencySOS", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    func scheduleInefficientRideNotification(details: String) {
        let content = UNMutableNotificationContent()
        content.title = "⚠️ Inefficient Route Alert"
        content.body = details.isEmpty ? "Driver is taking an excessively long or circuitous route (+30% distance vs optimal)." : details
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
        // Post notification when user taps Alert to ensure foreground escalation
        if response.notification.request.content.categoryIdentifier == "ST_EXPIRATION_ALERT" {
            NotificationCenter.default.post(name: .alertTapped, object: nil)
        }
        completionHandler()
    }
}

extension Notification.Name {
    static let alertTapped = Notification.Name("alertTapped")
}
