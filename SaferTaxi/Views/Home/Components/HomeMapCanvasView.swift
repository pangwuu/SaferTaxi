import SwiftUI
import MapKit
import CoreLocation

// MARK: - Isolated Map Canvas View
// Owns ALL GPS-frequency observation to prevent parent re-evaluation cascades

struct HomeMapCanvasView: View {
    @Binding var position: MapCameraPosition
    @Binding var selectedMapItem: MKMapItem?
    var scope: Namespace.ID
    var locationManager: LocationManager
    var searchService: LocationSearchService
    let destinationCoordinate: CLLocationCoordinate2D?
    let destinationName: String
    let isActive: Bool
    let showRouteCorridor: Bool
    let showFavoritesOnMap: Bool
    let favoriteDestinations: [FavoriteDestination]
    let showRouteDeviationAlert: Bool
    let displayedRoute: MKRoute?
    let onSelectDestination: (MKMapItem) -> Void
    
    // Computed internally from locationManager — NOT in HomeMapView.body
    private var corridorColor: Color {
        let dist = locationManager.currentOffRouteDistance
        let threshold = locationManager.dynamicOffRouteThreshold
        if showRouteDeviationAlert || dist >= threshold * 2.0 {
            return .red
        } else if dist >= threshold {
            return .orange
        } else {
            return .cyan
        }
    }
    
    private var drivenPathColor: Color {
        if locationManager.currentOffRouteDistance >= locationManager.dynamicOffRouteThreshold {
            return corridorColor
        } else {
            return Color(red: 0.0, green: 0.48, blue: 1.0)
        }
    }
    
    var body: some View {
        MapReader { proxy in
            Map(position: $position, selection: $selectedMapItem, scope: scope) {
                // MARK: - Native Directional Navigation Puck with Live Rotating Beam & Arrow
                if let curLoc = locationManager.currentLocation {
                    Annotation("My Location", coordinate: curLoc.coordinate) {
                        NativeNavigationPuckView(
                            locationManager: locationManager,
                            destinationCoordinate: destinationCoordinate,
                            isActive: isActive
                        )
                    }
                } else {
                    UserAnnotation()
                }
                
                // MARK: - Selectable Favorite Destination Pins (Idle / Pre-Trip)
                if showFavoritesOnMap && !isActive {
                    ForEach(favoriteDestinations.filter { $0.isVisibleOnMap }) { fav in
                        Annotation(fav.name, coordinate: fav.coordinate) {
                            FavoriteTokenMarkerView(iconName: fav.iconName)
                                .onTapGesture {
                                    onSelectDestination(fav.mapItem)
                                }
                        }
                    }
                }
                
                // MARK: - Selected Destination Pin (Only render cyan pin if not already a visible favorite)
                if let selectedMapItem {
                    let isFavorite = showFavoritesOnMap && favoriteDestinations.contains { fav in
                        fav.isVisibleOnMap &&
                        (fav.name.caseInsensitiveCompare(selectedMapItem.name ?? "") == .orderedSame ||
                         (abs(fav.coordinate.latitude - selectedMapItem.placemark.coordinate.latitude) < 0.0001 &&
                          abs(fav.coordinate.longitude - selectedMapItem.placemark.coordinate.longitude) < 0.0001))
                    }
                    if !isFavorite && !isActive {
                        Annotation(selectedMapItem.name ?? "Destination", coordinate: selectedMapItem.placemark.coordinate) {
                            SelectedDestinationTokenMarkerView()
                        }
                    }
                } else if let destCoord = destinationCoordinate, isActive {
                    Annotation(destinationName.isEmpty ? "Destination" : destinationName, coordinate: destCoord) {
                        SelectedDestinationTokenMarkerView()
                    }
                }
                
                // MARK: - Route Polylines & Corridors (Only drawn during active trip or active selection)
                if (isActive || selectedMapItem != nil) {
                    if showRouteCorridor {
                        // Draw historical route as a faint dashed gray line if a detour was taken
                        if let previousRoute = locationManager.routeHistory.last {
                            MapPolyline(previousRoute)
                                .stroke(Color.gray.opacity(0.35), style: StrokeStyle(lineWidth: 3.5, dash: [6, 4]))
                        }
                        
                        // Draw alternative approved routes in the multi-route bundle as subtle dashed corridors
                        let alternateRoutes = locationManager.approvedRoutes.filter { alt in
                            guard let displayed = displayedRoute else { return true }
                            return alt.polyline != displayed.polyline
                        }
                        if !alternateRoutes.isEmpty {
                            ForEach(Array(alternateRoutes.enumerated()), id: \.offset) { _, altRoute in
                                MapPolyline(altRoute)
                                    .stroke(
                                        Color.cyan.opacity(0.40),
                                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round, dash: [6, 4])
                                    )
                            }
                        }
                        
                        // Draw primary safety corridor buffer along the active route
                        if let route = displayedRoute {
                            MapPolyline(route)
                                .stroke(
                                    corridorColor.opacity(0.22),
                                    style: StrokeStyle(lineWidth: 28, lineCap: .round, lineJoin: .round)
                                )
                        }
                    }
                    
                    // Primary planned route line ahead (Crisp Cyan)
                    if let route = displayedRoute {
                        MapPolyline(route)
                            .stroke(
                                Color.cyan.opacity(0.75),
                                style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
                            )
                    }
                }
                
                // Actual driven path (Vivid Royal Blue behind user; Orange/Red if deviating)
                if isActive && locationManager.currentGPSPolyline.count >= 2 {
                    MapPolyline(coordinates: locationManager.currentGPSPolyline)
                        .stroke(
                            drivenPathColor,
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round)
                        )
                }
            }
            .safeAreaPadding(.bottom, isActive ? 240 : (selectedMapItem != nil ? 220 : 0))
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .including([
                .airport, .amusementPark, .aquarium, .atm, .bakery, .bank, .beach,
                .brewery, .cafe, .campground, .carRental, .evCharger, .fireStation,
                .fitnessCenter, .foodMarket, .gasStation, .hospital, .hotel,
                .laundry, .library, .marina, .movieTheater, .museum, .nationalPark,
                .nightlife, .park, .parking, .pharmacy, .police, .postOffice,
                .publicTransport, .restaurant, .restroom, .school, .stadium,
                .store, .theater, .university, .winery, .zoo
            ])))
            .gesture(
                LongPressGesture(minimumDuration: 0.35)
                    .sequenced(before: DragGesture(minimumDistance: 0))
                    .onEnded { value in
                        switch value {
                        case .second(true, let drag):
                            if let location = drag?.location, !isActive, let coordinate = proxy.convert(location, from: .local) {
                                let generator = UIImpactFeedbackGenerator(style: .medium)
                                generator.prepare()
                                generator.impactOccurred()
                                
                                searchService.reverseGeocode(coordinate: coordinate) { mapItem in
                                    if let mapItem = mapItem {
                                        withAnimation(.easeInOut(duration: 0.25)) {
                                            self.onSelectDestination(mapItem)
                                        }
                                    }
                                }
                            }
                        default:
                            break
                        }
                    }
            )
            .onAppear {
                let center = locationManager.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
                searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
            }
        }
    }
}

// MARK: - Minimalist Glowing Favorite Token (32x32)

struct FavoriteTokenMarkerView: View {
    let iconName: String
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.yellow)
                .frame(width: 32, height: 32)
                .shadow(color: Color.yellow.opacity(0.45), radius: 6, x: 0, y: 2)
                .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 1.5)
            
            Image(systemName: iconName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.black)
        }
    }
}

// MARK: - Selected Non-Favorite Destination Token (32x32)

struct SelectedDestinationTokenMarkerView: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.cyan)
                .frame(width: 32, height: 32)
                .shadow(color: Color.cyan.opacity(0.45), radius: 6, x: 0, y: 2)
                .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 1.5)
            
            Image(systemName: "mappin")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Color.black)
        }
    }
}
