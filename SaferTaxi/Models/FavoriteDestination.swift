import Foundation
import CoreLocation
import MapKit

struct FavoriteDestination: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    var iconName: String // e.g. "house.fill", "briefcase.fill", "heart.fill", "star.fill"
    var address: String? = nil
    var isVisibleOnMap: Bool = true
    
    init(
        id: UUID = UUID(),
        name: String,
        latitude: Double,
        longitude: Double,
        iconName: String,
        address: String? = nil,
        isVisibleOnMap: Bool = true
    ) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.iconName = iconName
        self.address = address
        self.isVisibleOnMap = isVisibleOnMap
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, latitude, longitude, iconName, address, isVisibleOnMap
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decode(String.self, forKey: .name)
        self.latitude = try container.decode(Double.self, forKey: .latitude)
        self.longitude = try container.decode(Double.self, forKey: .longitude)
        self.iconName = try container.decode(String.self, forKey: .iconName)
        self.address = try container.decodeIfPresent(String.self, forKey: .address)
        self.isVisibleOnMap = try container.decodeIfPresent(Bool.self, forKey: .isVisibleOnMap) ?? true
    }
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    var mapItem: MKMapItem {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = name
        return item
    }
}

