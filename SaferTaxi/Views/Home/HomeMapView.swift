import SwiftUI
import MapKit

struct HomeMapView: View {
    var viewModel: AppViewModel
    
    @StateObject private var searchService = LocationSearchService()
    @State private var selectedMapItem: MKMapItem?
    @State private var showSettings = false
    @State private var showFavorites = false
    @State private var showRecents = false
    @State private var useTollFreeRoute = false
    @State private var showAlertError = false
    @State private var alertMessage = ""
    
    @FocusState private var isSearchFocused: Bool
    
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    
    /// The currently displayed route based on toll-free toggle
    private var displayedRoute: MKRoute? {
        if viewModel.currentState == .active {
            return viewModel.locationManager.originalRoute ?? viewModel.locationManager.currentRoute
        }
        if useTollFreeRoute {
            return viewModel.locationManager.tollFreeRoute ?? viewModel.locationManager.currentRoute
        }
        return viewModel.locationManager.currentRoute
    }
    
    private var corridorColor: Color {
        let dist = viewModel.locationManager.currentOffRouteDistance
        if viewModel.showRouteDeviationAlert || dist >= 1000 {
            return .red
        } else if dist >= 500 {
            return .orange
        } else {
            return .cyan
        }
    }
    
    var body: some View {
        ZStack {
            // MARK: - Map Layer
            Map(position: $position, selection: $selectedMapItem) {
                UserAnnotation()
                
                if let selectedMapItem {
                    Marker(selectedMapItem.name ?? "Destination", coordinate: selectedMapItem.placemark.coordinate)
                        .tint(.cyan)
                } else if let destCoord = viewModel.destinationCoordinate, viewModel.currentState == .active {
                    Marker(viewModel.destinationName.isEmpty ? "Destination" : viewModel.destinationName, coordinate: destCoord)
                        .tint(.cyan)
                }
                
                if viewModel.settings.showRouteCorridorAndHistory {
                    // Draw historical routes as progressively fainter dashed gray polylines
                    ForEach(Array(viewModel.locationManager.routeHistory.enumerated()), id: \.offset) { index, oldRoute in
                        let total = viewModel.locationManager.routeHistory.count
                        let opacity = max(0.12, 0.45 - Double(total - 1 - index) * 0.1)
                        MapPolyline(oldRoute)
                            .stroke(Color.gray.opacity(opacity), style: StrokeStyle(lineWidth: 4, dash: [6, 4]))
                    }
                    
                    // Draw dynamic safety corridor along the active route
                    if let route = displayedRoute {
                        MapPolyline(route)
                            .stroke(corridorColor.opacity(0.22), lineWidth: 32)
                    }
                }
                
                // Primary active baseline route line (Cyan)
                if let route = displayedRoute {
                    MapPolyline(route)
                        .stroke(Color.cyan, lineWidth: 5)
                }
                
                // Actual driven path (turns orange/red if deviating)
                if viewModel.currentState == .active && viewModel.locationManager.currentGPSPolyline.count >= 2 {
                    MapPolyline(coordinates: viewModel.locationManager.currentGPSPolyline)
                        .stroke(corridorColor, lineWidth: 4)
                }
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .mapStyle(.standard(elevation: .realistic))
            .mapControls {
                MapCompass()
            }
            .onTapGesture {
                isSearchFocused = false
                dismissKeyboard()
            }
            
            // MARK: - UI Overlay
            VStack(spacing: 0) {
                if viewModel.currentState == .active && viewModel.isDashboardMinimized {
                    // Minimized Active Trip Header Banner
                    activeTripHeaderBanner
                } else {
                    // Top Panel: Header + Search + Location Warnings + Recents
                    topPanel
                }
                
                Spacer()
                
                // Bottom-right locate button
                HStack {
                    Spacer()
                    locateButton
                }
                .padding(.trailing, 16)
                .padding(.bottom, viewModel.currentState == .active && viewModel.isDashboardMinimized ? 12 : (selectedMapItem != nil ? 8 : 16))
                
                // Active Trip Minimized Slider vs Destination Action Card
                if viewModel.currentState == .active && viewModel.isDashboardMinimized {
                    VStack(spacing: 12) {
                        SafeSlider {
                            viewModel.endTrip { success in
                                if !success {
                                    alertMessage = "Verification failed. Please try again."
                                    showAlertError = true
                                }
                            }
                        }
                    }
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let selectedMapItem {
                    destinationCard(for: selectedMapItem)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(viewModel: viewModel)
        }
        .sheet(isPresented: $showFavorites) {
            FavoritesView(viewModel: viewModel) { fav in
                showFavorites = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: fav.coordinate))
                    mapItem.name = fav.name
                    selectItem(mapItem)
                }
            }
        }
        .sheet(isPresented: $showRecents) {
            RecentDestinationsView(viewModel: viewModel) { dest in
                showRecents = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    selectRecentDestination(dest)
                }
            }
        }
        .sheet(isPresented: Bindable(viewModel).showLicensePlateScanner) {
            LicensePlateScannerView()
        }
        .alert("Authentication Error", isPresented: $showAlertError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .onAppear {
            let center = viewModel.locationManager.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
            searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
        }
        .onChange(of: viewModel.locationManager.currentLocation?.coordinate.latitude) { _, _ in
            if let center = viewModel.locationManager.currentLocation?.coordinate {
                searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
            }
        }
        .onChange(of: isSearchFocused) { _, newValue in
            if newValue && viewModel.currentState != .active {
                selectedMapItem = nil
            }
        }
    }
    
    // MARK: - Active Trip Header Banner
    
    private var activeTripHeaderBanner: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 10, height: 10)
                    Text("TRIP ACTIVE")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }
                
                Spacer()
                
                Text(viewModel.displayTimerString)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                
                Spacer()
                
                HStack(spacing: 8) {
                    Button(action: {
                        withAnimation { viewModel.extendTripManually(minutes: 10) }
                    }) {
                        Text("+10m")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.blue.opacity(0.4))
                            .clipShape(Capsule())
                    }
                    
                    Button(action: {
                        withAnimation {
                            viewModel.isDashboardMinimized = false
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                            Text("Expand")
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.cyan)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 6)
            
            if viewModel.showUndoToast, let lastSeconds = viewModel.lastManualExtensionSeconds {
                HStack(spacing: 8) {
                    let mins = Int(lastSeconds / 60)
                    Text("Added +\(mins)m")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                    Spacer()
                    Button("Undo") {
                        withAnimation { viewModel.undoLastTripExtension() }
                    }
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.cyan.opacity(0.2))
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.08))
                .cornerRadius(8)
                .padding(.horizontal, 16)
                .padding(.bottom, 4)
            }
            
            locationStatusHeaderBanner
        }
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 20,
                bottomTrailingRadius: 20,
                topTrailingRadius: 0
            )
        )
        .background(
            Color.appBackground
                .ignoresSafeArea(edges: .top)
        )
        .shadow(color: Color.panelShadow, radius: 12, x: 0, y: 4)
    }
    
    // MARK: - Top Panel
    
    private var topPanel: some View {
        VStack(spacing: 0) {
            // Header Bar
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "shield.righthalf.filled")
                        .font(.title3)
                        .foregroundStyle(.cyan)
                    Text("SaferTaxi")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                }
                
                Spacer()
                
                HStack(spacing: 10) {
                    Button(action: { viewModel.showLicensePlateScanner = true }) {
                        Image(systemName: "camera.viewfinder")
                            .font(.title3)
                            .foregroundStyle(.cyan)
                            .padding(10)
                            .background(Color.panelBackground)
                            .clipShape(Circle())
                    }
                    .accessibilityIdentifier("verifyTaxiButton")
                    
                    Button(action: { showRecents = true }) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.title3)
                            .foregroundStyle(.cyan)
                            .padding(10)
                            .background(Color.panelBackground)
                            .clipShape(Circle())
                    }
                    .accessibilityIdentifier("recentsButton")
                    
                    Button(action: { showFavorites = true }) {
                        Image(systemName: "star.fill")
                            .font(.title3)
                            .foregroundStyle(.yellow)
                            .padding(10)
                            .background(Color.panelBackground)
                            .clipShape(Circle())
                    }
                    .accessibilityIdentifier("favoritesButton")
                    
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.title3)
                            .foregroundStyle(Color.primaryText.opacity(0.8))
                            .padding(10)
                            .background(Color.panelBackground)
                            .clipShape(Circle())
                    }
                    .accessibilityIdentifier("settingsButton")
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 10)
            
            // Search Bar with Variable Sizing
            HStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.gray)
                    TextField("Where to? Enter destination...", text: $searchService.searchQuery)
                        .accessibilityIdentifier("searchField")
                        .focused($isSearchFocused)
                        .foregroundStyle(Color.primaryText)
                        .onSubmit {
                            if let first = searchService.completions.first {
                                selectCompletion(first)
                            }
                        }
                    if searchService.isSearching {
                        ProgressView()
                            .tint(.cyan)
                            .scaleEffect(0.8)
                    } else if !searchService.searchQuery.isEmpty {
                        Button(action: {
                            searchService.cancelSearch()
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.gray)
                        }
                    }
                }
                .padding(12)
                .background(Color.searchBarBackground)
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.cardBorder, lineWidth: 1)
                )
                
                if isSearchFocused {
                    Button("Cancel") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isSearchFocused = false
                            searchService.cancelSearch()
                            dismissKeyboard()
                        }
                    }
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.cyan)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            
            // Location Warning Banner Inside Solid Panel
            locationStatusHeaderBanner
            
            // Quick Access Favorites & Recents when Search is focused with empty query
            if isSearchFocused && searchService.searchQuery.isEmpty && (!viewModel.favoriteDestinations.isEmpty || !viewModel.recentDestinations.isEmpty) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        if !viewModel.favoriteDestinations.isEmpty {
                            Text("FAVORITES")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.top, 4)
                            
                            ForEach(viewModel.favoriteDestinations) { fav in
                                Button(action: {
                                    let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: fav.coordinate))
                                    mapItem.name = fav.name
                                    selectItem(mapItem)
                                }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: fav.iconName)
                                            .font(.body)
                                            .foregroundStyle(.yellow)
                                            .frame(width: 28, height: 28)
                                            .background(Color.yellow.opacity(0.15))
                                            .clipShape(Circle())
                                        
                                        Text(fav.name)
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(Color.primaryText)
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(.gray.opacity(0.5))
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 6)
                                }
                            }
                        }
                        
                        if !viewModel.recentDestinations.isEmpty {
                            Text("RECENT")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 16)
                                .padding(.top, 6)
                            
                            ForEach(viewModel.recentDestinations.prefix(4)) { dest in
                                Button(action: { selectRecentDestination(dest) }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.body)
                                            .foregroundStyle(.cyan)
                                            .frame(width: 28, height: 28)
                                            .background(Color.cyan.opacity(0.15))
                                            .clipShape(Circle())
                                        
                                        Text(dest.name)
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(Color.primaryText)
                                        
                                        Spacer()
                                        
                                        Image(systemName: "chevron.right")
                                            .font(.caption2)
                                            .foregroundStyle(.gray.opacity(0.5))
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 6)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .frame(maxHeight: 240)
                .scrollDismissesKeyboard(.interactively)
            }
            
            // Search Results
            if !searchService.completions.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(searchService.completions, id: \.self) { completion in
                            Button(action: { selectCompletion(completion) }) {
                                HStack(spacing: 12) {
                                    Image(systemName: "mappin.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.cyan)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(completion.title)
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(Color.primaryText)
                                        Text(completion.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.gray)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.gray.opacity(0.5))
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                            }
                            if completion != searchService.completions.last {
                                Divider()
                                    .background(Color.adaptiveDivider)
                                    .padding(.leading, 48)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                }
                .frame(maxHeight: 280)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .padding(.bottom, 12)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 20,
                bottomTrailingRadius: 20,
                topTrailingRadius: 0
            )
        )
        .background(
            Color.appBackground
                .ignoresSafeArea(edges: .top)
        )
        .shadow(color: Color.panelShadow, radius: 12, x: 0, y: 4)
    }
    
    // MARK: - Location Warning Banner inside Top Panel
    
    @ViewBuilder
    private var locationStatusHeaderBanner: some View {
        if !viewModel.networkMonitor.isConnected {
            HStack(spacing: 8) {
                Image(systemName: "wifi.slash")
                    .foregroundStyle(.red)
                Text("No Internet Connection. Search & live ETA tracking offline.")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primaryText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.2))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        let status = viewModel.locationManager.authorizationStatus
        if status == .denied || status == .restricted {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                Text("Location Access Denied. Emergency tracking disabled. Tap Settings to enable.")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primaryText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.2))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        } else if status == .authorizedWhenInUse {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(.orange)
                Text("Location set to 'While In Use'. Please don't close the app — check it periodically or set to 'Always' in Settings.")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primaryText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.2))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        } else if status == .notDetermined {
            HStack(spacing: 8) {
                Image(systemName: "questionmark.circle.fill")
                    .foregroundStyle(.orange)
                Text("Location set to 'Ask Next Time'. Please don't close the app — check it periodically or set to 'Always' in Settings.")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primaryText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.2))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        } else if viewModel.locationManager.currentLocation == nil {
            HStack(spacing: 8) {
                Image(systemName: "location.slash")
                    .foregroundStyle(.yellow)
                Text("Waiting for GPS location fix...")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.primaryText)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.yellow.opacity(0.15))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }
        
        // MARK: - Locate Me Button
        
        private var locateButton: some View {
            Button(action: {
                withAnimation {
                    position = .userLocation(fallback: .automatic)
                }
            }) {
                Image(systemName: "location.fill")
                    .font(.body)
                    .foregroundStyle(viewModel.locationManager.isLocationAvailable ? .cyan : .gray)
                    .padding(12)
                    .background(Color.panelBackground)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(Color.cardBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.panelShadow, radius: 4, x: 0, y: 2)
            }
            .disabled(!viewModel.locationManager.isLocationAvailable)
            .opacity(viewModel.locationManager.isLocationAvailable ? 1.0 : 0.4)
        }
        
        // MARK: - Destination Card
        
        private func destinationCard(for mapItem: MKMapItem) -> some View {
            VStack(spacing: 14) {
                // Header row with name + favorite toggle + dismiss
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(mapItem.name ?? "Destination")
                            .font(.headline)
                            .foregroundStyle(Color.primaryText)
                    }
                    Spacer()
                    
                    let destName = mapItem.name ?? "Destination"
                    let isFav = viewModel.favoriteDestinations.contains(where: { $0.name.caseInsensitiveCompare(destName) == .orderedSame })
                    Button(action: {
                        if let existing = viewModel.favoriteDestinations.first(where: { $0.name.caseInsensitiveCompare(destName) == .orderedSame }) {
                            viewModel.removeFavoriteDestination(id: existing.id)
                        } else {
                            let fav = FavoriteDestination(
                                name: destName,
                                latitude: mapItem.placemark.coordinate.latitude,
                                longitude: mapItem.placemark.coordinate.longitude,
                                iconName: "star.fill"
                            )
                            viewModel.addFavoriteDestination(fav)
                        }
                    }) {
                        Image(systemName: isFav ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundStyle(isFav ? .yellow : .gray)
                            .padding(6)
                    }
                    .accessibilityIdentifier("toggleFavoriteDestinationButton")
                    
                    Button(action: {
                        withAnimation {
                            self.selectedMapItem = nil
                            viewModel.locationManager.currentRoute = nil
                            viewModel.locationManager.currentETA = nil
                            viewModel.locationManager.destinationCoordinate = nil
                            viewModel.locationManager.tollFreeRoute = nil
                            viewModel.locationManager.tollFreeETA = nil
                            useTollFreeRoute = false
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.gray)
                    }
                }
                
                // Route Options
                if viewModel.locationManager.isCalculatingRoute {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(.cyan)
                            .scaleEffect(0.8)
                        Text("Calculating routes...")
                            .font(.subheadline)
                            .foregroundStyle(.cyan)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if let routeError = viewModel.locationManager.routeError {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Route Unavailable")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(Color.primaryText)
                            Text(routeError)
                                .font(.caption)
                                .foregroundStyle(Color.secondaryText)
                        }
                        Spacer()
                        Button(action: {
                            viewModel.locationManager.retryRouteCalculation()
                        }) {
                            Text("Retry")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.red)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.15))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.red.opacity(0.3), lineWidth: 1)
                    )
                } else {
                    VStack(spacing: 8) {
                        // Default route
                        routeOptionRow(
                            label: "Fastest Route",
                            eta: viewModel.locationManager.currentETA,
                            isSelected: !useTollFreeRoute,
                            action: { useTollFreeRoute = false }
                        )
                        
                        // Toll-free route (only show if it exists and differs from default)
                        if let tollFreeETA = viewModel.locationManager.tollFreeETA {
                            routeOptionRow(
                                label: "No Tolls",
                                eta: tollFreeETA,
                                isSelected: useTollFreeRoute,
                                action: { useTollFreeRoute = true }
                            )
                        }
                    }
                }
                
                // Start Monitoring Button
                Button(action: {
                    let selectedETA: Date
                    if useTollFreeRoute, let tollETA = viewModel.locationManager.tollFreeETA {
                        selectedETA = tollETA
                    } else {
                        selectedETA = viewModel.locationManager.currentETA ?? Date().addingTimeInterval(15 * 60)
                    }
                    withAnimation {
                        viewModel.startTrip(routeETA: selectedETA)
                    }
                }) {
                    Text(viewModel.locationManager.routeError != nil ? "Route Unavailable" : "Start Monitoring")
                        .font(.headline)
                        .fontWeight(.black)
                        .foregroundStyle(viewModel.locationManager.routeError != nil ? .white.opacity(0.6) : .black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(viewModel.locationManager.routeError != nil ? Color.gray.opacity(0.3) : Color.orange)
                        .clipShape(Capsule())
                }
                .disabled(viewModel.locationManager.routeError != nil)
            }
            .padding(20)
            .background(Color.panelBackground)
            .cornerRadius(24)
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(Color.cardBorder, lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        
        // MARK: - Route Option Row
        
        private func routeOptionRow(label: String, eta: Date?, isSelected: Bool, action: @escaping () -> Void) -> some View {
            Button(action: action) {
                HStack {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .font(.body)
                        .foregroundStyle(isSelected ? .cyan : .gray)
                    
                    Text(label)
                        .font(.subheadline)
                        .foregroundStyle(Color.primaryText)
                    
                    Spacer()
                    
                    if let eta {
                        let travelTime = max(1, Int(eta.timeIntervalSince(Date())) / 60)
                        Text("\(travelTime) min · \(formattedTime(eta))")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(isSelected ? .green : .gray)
                    } else {
                        Text("~15 min")
                            .font(.subheadline)
                            .foregroundStyle(.gray)
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(isSelected ? Color.cyan.opacity(0.08) : Color.clear)
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? Color.cyan.opacity(0.2) : Color.adaptiveDivider, lineWidth: 1)
                )
            }
        }
        
        // MARK: - Actions
        
        private func dismissKeyboard() {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
        
        @MainActor
        private func selectCompletion(_ completion: MKLocalSearchCompletion) {
            Task {
                if let item = await searchService.resolveCompletion(completion) {
                    selectItem(item)
                }
            }
        }
        
        private func selectItem(_ item: MKMapItem) {
            if viewModel.currentState == .active {
                viewModel.performTripCleanup()
            }
            viewModel.currentState = .idle
            self.selectedMapItem = item
            self.searchService.cancelSearch()
            self.searchService.searchQuery = ""
            self.useTollFreeRoute = false
            self.isSearchFocused = false
            dismissKeyboard()
            
            viewModel.selectDestination(item.name ?? "Destination", coordinate: item.placemark.coordinate)
            
            withAnimation {
                position = .camera(
                    MapCamera(
                        centerCoordinate: item.placemark.coordinate,
                        distance: 5000,
                        heading: 0,
                        pitch: 0
                    )
                )
            }
        }
        
        private func selectRecentDestination(_ dest: RecentDestination) {
            let placemark = MKPlacemark(coordinate: dest.coordinate)
            let mapItem = MKMapItem(placemark: placemark)
            mapItem.name = dest.name
            
            selectItem(mapItem)
        }
        
        private func formattedTime(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return formatter.string(from: date)
        }
    }
    

