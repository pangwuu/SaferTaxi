import Foundation
import CoreLocation

struct FavoriteDestination: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    var iconName: String // e.g. "house.fill", "briefcase.fill", "heart.fill", "star.fill"
    var address: String? = nil
    
    init(id: UUID = UUID(), name: String, latitude: Double, longitude: Double, iconName: String, address: String? = nil) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.iconName = iconName
        self.address = address
    }
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
