import Foundation
import CoreLocation

enum TripSharingManager {
    
    // MARK: - Date Formatting Helper
    
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()
    
    static func formatTime(_ date: Date) -> String {
        timeFormatter.string(from: date)
    }
    
    // MARK: - Map Route URL Builders
    
    static func buildAppleMapsRouteURL(origin: CLLocationCoordinate2D?, destination: CLLocationCoordinate2D) -> String {
        if let origin = origin {
            return "https://maps.apple.com/?saddr=\(origin.latitude),\(origin.longitude)&daddr=\(destination.latitude),\(destination.longitude)&dirflg=d"
        } else {
            return "https://maps.apple.com/?daddr=\(destination.latitude),\(destination.longitude)&dirflg=d"
        }
    }
    
    static func buildGoogleMapsRouteURL(origin: CLLocationCoordinate2D?, destination: CLLocationCoordinate2D) -> String {
        if let origin = origin {
            return "https://www.google.com/maps/dir/?api=1&origin=\(origin.latitude),\(origin.longitude)&destination=\(destination.latitude),\(destination.longitude)&travelmode=driving"
        } else {
            return "https://www.google.com/maps/dir/?api=1&destination=\(destination.latitude),\(destination.longitude)&travelmode=driving"
        }
    }
    
    // MARK: - Safety Message Generators
    
    static func generateTripDepartureMessage(
        destination: String,
        destinationCoordinate: CLLocationCoordinate2D?,
        eta: Date,
        safetyBufferMinutes: Int = 5,
        originCoordinate: CLLocationCoordinate2D? = nil,
        originAddress: String? = nil,
        includeGoogleMaps: Bool = true
    ) -> String {
        let etaTimeStr = formatTime(eta)
        let travelMinutes = max(1, Int(ceil(eta.timeIntervalSince(Date()) / 60.0)))
        let destName = destination.isEmpty ? "my destination" : destination
        
        var message = "🚕 SaferTaxi Safety Tracking:\n"
        message += "I am traveling to \(destName).\n"
        message += "• Estimated Arrival: \(etaTimeStr) (approx. \(travelMinutes) min)\n"
        message += "• Tracking: Safety timer is active with a \(safetyBufferMinutes)-min buffer.\n"
        
        if let originAddress = originAddress, !originAddress.isEmpty {
            message += "• Departed From: \(originAddress)\n"
        }
        
        if let destCoord = destinationCoordinate {
            let appleMapsURL = buildAppleMapsRouteURL(origin: originCoordinate, destination: destCoord)
            message += "\n📍 Apple Maps Route:\n\(appleMapsURL)"
            
            if includeGoogleMaps {
                let googleMapsURL = buildGoogleMapsRouteURL(origin: originCoordinate, destination: destCoord)
                message += "\n\n🗺️ Google Maps:\n\(googleMapsURL)"
            }
        }
        
        message += "\n\nIf my timer expires without checking in, SaferTaxi will alert me and escalate for emergency assistance."
        return message
    }
    
    static func generateLiveETAMessage(
        destination: String,
        destinationCoordinate: CLLocationCoordinate2D?,
        eta: Date,
        currentLocation: CLLocationCoordinate2D? = nil,
        includeGoogleMaps: Bool = true
    ) -> String {
        let etaTimeStr = formatTime(eta)
        let remainingMinutes = max(1, Int(ceil(eta.timeIntervalSince(Date()) / 60.0)))
        let destName = destination.isEmpty ? "my destination" : destination
        
        var message = "🚕 SaferTaxi Live ETA Update:\n"
        message += "Traveling to \(destName).\n"
        message += "• Updated ETA: \(etaTimeStr) (approx. \(remainingMinutes) min remaining)\n"
        
        if let destCoord = destinationCoordinate {
            let appleMapsURL = buildAppleMapsRouteURL(origin: currentLocation, destination: destCoord)
            message += "\n📍 Apple Maps Route:\n\(appleMapsURL)"
            
            if includeGoogleMaps {
                let googleMapsURL = buildGoogleMapsRouteURL(origin: currentLocation, destination: destCoord)
                message += "\n\n🗺️ Google Maps:\n\(googleMapsURL)"
            }
        }
        
        return message
    }
    
    static func generateArrivalConfirmationMessage(
        destination: String,
        arrivalTime: Date = Date()
    ) -> String {
        let timeStr = formatTime(arrivalTime)
        let destName = destination.isEmpty ? "my destination" : destination
        return "✅ SaferTaxi Update:\nI have arrived safely at \(destName) (\(timeStr))."
    }
}
