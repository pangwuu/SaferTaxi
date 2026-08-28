import Foundation

enum AlarmSound: String, CaseIterable, Codable, Hashable {
    case alarm = "Alarm"
    case apex = "Apex"
    case beacon = "Beacon"
    
    var systemSoundID: UInt32 {
        switch self {
        case .alarm: return 1304
        case .apex: return 1321
        case .beacon: return 1324
        }
    }
}

struct AppSettings: Codable, Hashable {
    var requireBiometricsToEnd: Bool = false
    var selectedSound: AlarmSound = .alarm
    var safetyBufferMinutes: Int = 5
    var etaDelayThresholdSeconds: Int = 60 // Default to 1 minute
    var showRouteCorridorAndHistory: Bool = true
    var routeCorridorBufferMeters: Double = 500.0
    var escalationGraceDurationSeconds: Int = 30
}
