import Foundation

struct EmergencyContact: Identifiable, Codable, Hashable {
    var id: String { phoneNumber }
    var name: String
    var phoneNumber: String
}
