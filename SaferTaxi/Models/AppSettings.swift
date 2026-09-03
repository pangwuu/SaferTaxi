import Foundation

enum AlarmSound: String, CaseIterable, Codable, Hashable {
    case alarm = "Alarm"
    case apex = "Apex"
    case beacon = "Beacon"
    
    var systemSoundID: UInt32 {
        switch self {
        case .alarm: return AppConstants.SoundIDs.alertSiren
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
    var showFavoritesOnMap: Bool = true
    var autoPromptShareOnTripStart: Bool = false
    var includeGoogleMapsFallbackLink: Bool = true
    
    init(
        requireBiometricsToEnd: Bool = false,
        selectedSound: AlarmSound = .alarm,
        safetyBufferMinutes: Int = 5,
        etaDelayThresholdSeconds: Int = 60,
        showRouteCorridorAndHistory: Bool = true,
        routeCorridorBufferMeters: Double = 500.0,
        escalationGraceDurationSeconds: Int = 30,
        showFavoritesOnMap: Bool = true,
        autoPromptShareOnTripStart: Bool = false,
        includeGoogleMapsFallbackLink: Bool = true
    ) {
        self.requireBiometricsToEnd = requireBiometricsToEnd
        self.selectedSound = selectedSound
        self.safetyBufferMinutes = safetyBufferMinutes
        self.etaDelayThresholdSeconds = etaDelayThresholdSeconds
        self.showRouteCorridorAndHistory = showRouteCorridorAndHistory
        self.routeCorridorBufferMeters = routeCorridorBufferMeters
        self.escalationGraceDurationSeconds = escalationGraceDurationSeconds
        self.showFavoritesOnMap = showFavoritesOnMap
        self.autoPromptShareOnTripStart = autoPromptShareOnTripStart
        self.includeGoogleMapsFallbackLink = includeGoogleMapsFallbackLink
    }
    
    enum CodingKeys: String, CodingKey {
        case requireBiometricsToEnd, selectedSound, safetyBufferMinutes, etaDelayThresholdSeconds
        case showRouteCorridorAndHistory, routeCorridorBufferMeters, escalationGraceDurationSeconds, showFavoritesOnMap
        case autoPromptShareOnTripStart, includeGoogleMapsFallbackLink
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.requireBiometricsToEnd = try container.decodeIfPresent(Bool.self, forKey: .requireBiometricsToEnd) ?? false
        self.selectedSound = try container.decodeIfPresent(AlarmSound.self, forKey: .selectedSound) ?? .alarm
        self.safetyBufferMinutes = try container.decodeIfPresent(Int.self, forKey: .safetyBufferMinutes) ?? 5
        self.etaDelayThresholdSeconds = try container.decodeIfPresent(Int.self, forKey: .etaDelayThresholdSeconds) ?? 60
        self.showRouteCorridorAndHistory = try container.decodeIfPresent(Bool.self, forKey: .showRouteCorridorAndHistory) ?? true
        self.routeCorridorBufferMeters = try container.decodeIfPresent(Double.self, forKey: .routeCorridorBufferMeters) ?? 500.0
        self.escalationGraceDurationSeconds = try container.decodeIfPresent(Int.self, forKey: .escalationGraceDurationSeconds) ?? 30
        self.showFavoritesOnMap = try container.decodeIfPresent(Bool.self, forKey: .showFavoritesOnMap) ?? true
        self.autoPromptShareOnTripStart = try container.decodeIfPresent(Bool.self, forKey: .autoPromptShareOnTripStart) ?? false
        self.includeGoogleMapsFallbackLink = try container.decodeIfPresent(Bool.self, forKey: .includeGoogleMapsFallbackLink) ?? true
    }
}

