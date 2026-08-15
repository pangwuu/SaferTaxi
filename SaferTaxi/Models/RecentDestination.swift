import Foundation
import CoreLocation

struct RecentDestination: Codable, Hashable, Identifiable {
    var id = UUID()
    let name: String
    let latitude: Double
    let longitude: Double
    let date: Date
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
