import Foundation

enum TripState: String, Codable, Hashable {
    case onboarding
    case idle
    case active
    case escalation
    case sos
}
