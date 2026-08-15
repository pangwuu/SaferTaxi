import Foundation
import CoreLocation
import MapKit

enum RouteDeviationDetector {
    /// Computes the minimum perpendicular (cross-track) distance in meters from a coordinate to any line segment of an MKPolyline.
    static func distance(from coordinate: CLLocationCoordinate2D, to polyline: MKPolyline) -> CLLocationDistance {
        let pointCount = polyline.pointCount
        guard pointCount >= 2 else { return 0 }
        
        let targetPoint = MKMapPoint(coordinate)
        var minDistanceMapPoints = Double.greatestFiniteMagnitude
        
        let pointsPointer = polyline.points()
        for i in 0..<(pointCount - 1) {
            let p1 = pointsPointer[i]
            let p2 = pointsPointer[i + 1]
            let dist = distanceToSegment(p: targetPoint, a: p1, b: p2)
            if dist < minDistanceMapPoints {
                minDistanceMapPoints = dist
            }
        }
        
        // Convert MKMapPoint distance to meters at target latitude
        let metersPerMapPoint = MKMetersPerMapPointAtLatitude(coordinate.latitude)
        return minDistanceMapPoints * metersPerMapPoint
    }
    
    private static func distanceToSegment(p: MKMapPoint, a: MKMapPoint, b: MKMapPoint) -> Double {
        let dx = b.x - a.x
        let dy = b.y - a.y
        
        let l2 = dx * dx + dy * dy
        if l2 == 0 {
            // Segment is a single point
            let px = p.x - a.x
            let py = p.y - a.y
            return (px * px + py * py).squareRoot()
        }
        
        // Projection factor t along line segment
        var t = ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2
        t = max(0, min(1, t))
        
        let projX = a.x + t * dx
        let projY = a.y + t * dy
        
        let diffX = p.x - projX
        let diffY = p.y - projY
        return (diffX * diffX + diffY * diffY).squareRoot()
    }
}
