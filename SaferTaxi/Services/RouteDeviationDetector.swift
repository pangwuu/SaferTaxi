import Foundation
import CoreLocation
import MapKit

enum RouteDeviationDetector {
    /// Computes the minimum perpendicular (cross-track) distance in meters from a coordinate to any line segment of an MKPolyline.
    static func distance(from coordinate: CLLocationCoordinate2D, to polyline: MKPolyline) -> CLLocationDistance {
        let pointCount = polyline.pointCount
        guard pointCount >= 2 else { return 0 }
        
        let targetPoint = MKMapPoint(coordinate)
        let pointsPointer = polyline.points()
        
        // Spatial Windowing Optimization:
        // Filter polyline segments whose bounding box is within ~3.5km (MKMapPoints) of targetPoint
        let searchWindowMapPoints = 35000.0
        let minX = targetPoint.x - searchWindowMapPoints
        let maxX = targetPoint.x + searchWindowMapPoints
        let minY = targetPoint.y - searchWindowMapPoints
        let maxY = targetPoint.y + searchWindowMapPoints
        
        var minDistanceMapPoints = Double.greatestFiniteMagnitude
        var checkedSegments = 0
        
        for i in 0..<(pointCount - 1) {
            let p1 = pointsPointer[i]
            let p2 = pointsPointer[i + 1]
            
            // Fast bounding box reject
            let segMinX = min(p1.x, p2.x)
            let segMaxX = max(p1.x, p2.x)
            let segMinY = min(p1.y, p2.y)
            let segMaxY = max(p1.y, p2.y)
            
            if segMaxX < minX || segMinX > maxX || segMaxY < minY || segMinY > maxY {
                continue
            }
            
            checkedSegments += 1
            let dist = distanceToSegment(p: targetPoint, a: p1, b: p2)
            if dist < minDistanceMapPoints {
                minDistanceMapPoints = dist
            }
        }
        
        // Fallback: If no segments were inside 3.5km window (e.g. far off route), check all segments
        if checkedSegments == 0 {
            for i in 0..<(pointCount - 1) {
                let dist = distanceToSegment(p: targetPoint, a: pointsPointer[i], b: pointsPointer[i + 1])
                if dist < minDistanceMapPoints {
                    minDistanceMapPoints = dist
                }
            }
        }
        
        // Convert MKMapPoint distance to meters at target latitude
        let metersPerMapPoint = MKMetersPerMapPointAtLatitude(coordinate.latitude)
        return minDistanceMapPoints * metersPerMapPoint
    }
    
    /// Computes the minimum perpendicular distance in meters from a coordinate across a bundle of approved polylines.
    static func minDistance(from coordinate: CLLocationCoordinate2D, to polylines: [MKPolyline]) -> CLLocationDistance {
        guard !polylines.isEmpty else { return 0 }
        var lowestDist: CLLocationDistance = .greatestFiniteMagnitude
        for polyline in polylines {
            let dist = distance(from: coordinate, to: polyline)
            if dist < lowestDist {
                lowestDist = dist
            }
        }
        return lowestDist == .greatestFiniteMagnitude ? 0 : lowestDist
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
