import SwiftUI
import CoreLocation

// MARK: - Native Directional Navigation Puck View with Rotating Cone Beam & Arrow

struct NativeNavigationPuckView: View {
    var locationManager: LocationManager?
    var location: CLLocation?
    var heading: CLHeading?
    let destinationCoordinate: CLLocationCoordinate2D?
    let isActive: Bool
    
    init(
        locationManager: LocationManager,
        destinationCoordinate: CLLocationCoordinate2D?,
        isActive: Bool
    ) {
        self.locationManager = locationManager
        self.location = nil
        self.heading = nil
        self.destinationCoordinate = destinationCoordinate
        self.isActive = isActive
    }
    
    init(
        location: CLLocation?,
        heading: CLHeading?,
        destinationCoordinate: CLLocationCoordinate2D?,
        isActive: Bool
    ) {
        self.locationManager = nil
        self.location = location
        self.heading = heading
        self.destinationCoordinate = destinationCoordinate
        self.isActive = isActive
    }
    
    private var effectiveLocation: CLLocation? {
        locationManager?.currentLocation ?? location
    }
    
    private var effectiveHeading: CLHeading? {
        locationManager?.currentHeading ?? heading
    }
    
    /// Live true bearing in degrees (0...360) where phone/vehicle is oriented
    private var bearing: Double {
        if let h = effectiveHeading, h.trueHeading >= 0 {
            return h.trueHeading
        } else if let h = effectiveHeading, h.magneticHeading >= 0 {
            return h.magneticHeading
        } else if let loc = effectiveLocation, loc.course >= 0 {
            return loc.course
        } else if let loc = effectiveLocation, let dest = destinationCoordinate {
            // Tangent bearing towards destination
            let dLon = (dest.longitude - loc.coordinate.longitude) * .pi / 180.0
            let lat1 = loc.coordinate.latitude * .pi / 180.0
            let lat2 = dest.latitude * .pi / 180.0
            let y = sin(dLon) * cos(lat2)
            let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
            let rawBearing = atan2(y, x) * 180.0 / .pi
            return (rawBearing + 360.0).truncatingRemainder(dividingBy: 360.0)
        }
        return 0.0 // Default North
    }
    
    var body: some View {
        ZStack {
            // MARK: - 1. Native Directional Field-of-View Cone (The Flashlight Beam)
            HeadingBeamShape(aperture: 65)
                .fill(
                    RadialGradient(
                        gradient: Gradient(stops: [
                            .init(color: Color.cyan.opacity(0.60), location: 0.08),
                            .init(color: Color.cyan.opacity(0.25), location: 0.45),
                            .init(color: Color.cyan.opacity(0.00), location: 1.0)
                        ]),
                        center: .center,
                        startRadius: 6,
                        endRadius: 54
                    )
                )
                .frame(width: 108, height: 108)
                .rotationEffect(.degrees(bearing))
                .animation(.easeOut(duration: 0.15), value: bearing)
            
            // MARK: - 2. Accuracy Glow & High-Contrast Halo
            Circle()
                .fill(Color.cyan.opacity(0.18))
                .frame(width: 38, height: 38)
            
            Circle()
                .fill(Color.white)
                .frame(width: 24, height: 24)
                .shadow(color: Color.black.opacity(0.35), radius: 4, x: 0, y: 2)
            
            // MARK: - 3. Royal Blue / Cyan Core
            Circle()
                .fill(Color(red: 0.0, green: 0.48, blue: 1.0))
                .frame(width: 18, height: 18)
            
            // MARK: - 4. Direction Navigation Arrow
            Image(systemName: "location.north.fill")
                .font(.system(size: 10, weight: .black))
                .foregroundStyle(.white)
                .rotationEffect(.degrees(bearing))
                .animation(.easeOut(duration: 0.15), value: bearing)
        }
    }
}

// MARK: - Native Directional Heading Beam Geometry

struct HeadingBeamShape: Shape {
    let aperture: Double // Angular span in degrees (e.g. 65°)
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2.0
        
        // North is -90 degrees in SwiftUI standard coordinate space
        let halfSpan = aperture / 2.0
        let startAngle = Angle.degrees(-90.0 - halfSpan)
        let endAngle = Angle.degrees(-90.0 + halfSpan)
        
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}
