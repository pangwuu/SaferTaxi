import Foundation
import CoreLocation

struct FavoriteDestination: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    var iconName: String // e.g. "house.fill", "briefcase.fill", "heart.fill", "star.fill"
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
