import SwiftUI
import MapKit

struct HomeMapView: View {
    var viewModel: AppViewModel
    
    @State private var searchService = LocationSearchService()
    @State private var selectedMapItem: MKMapItem?
    @State private var showSettings = false
    @State private var showFavorites = false
    @State private var showRecents = false
    @State private var useTollFreeRoute = false
    @State private var showAlertError = false
    @State private var alertMessage = ""
    @State private var hasDismissedNoContactsBanner = false
    
    @FocusState private var isSearchFocused: Bool
    
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @Namespace private var mapScope
    
    /// The currently displayed route based on toll-free toggle
    private var displayedRoute: MKRoute? {
        if viewModel.currentState == .active {
            return viewModel.locationManager.currentRoute ?? viewModel.locationManager.originalRoute
        }
        if useTollFreeRoute {
            return viewModel.locationManager.tollFreeRoute ?? viewModel.locationManager.currentRoute
        }
        return viewModel.locationManager.currentRoute
    }
    
    var body: some View {
        ZStack {
            // MARK: - Isolated Map Canvas Layer (Unlinked from 1Hz timer updates)
            HomeMapCanvasView(
                position: $position,
                selectedMapItem: $selectedMapItem,
                scope: mapScope,
                locationManager: viewModel.locationManager,
                searchService: searchService,
                destinationCoordinate: viewModel.destinationCoordinate,
                destinationName: viewModel.destinationName,
                isActive: viewModel.currentState == .active,
                showRouteCorridor: viewModel.settings.showRouteCorridorAndHistory,
                showFavoritesOnMap: viewModel.settings.showFavoritesOnMap,
                favoriteDestinations: viewModel.favoriteDestinations,
                showRouteDeviationAlert: viewModel.showRouteDeviationAlert,
                displayedRoute: displayedRoute,
                onMapTapped: {
                    isSearchFocused = false
                    dismissKeyboard()
                },
                onSelectDestination: { mapItem in
                    selectItem(mapItem)
                }
            )
            
            // MARK: - UI Overlay
            VStack(spacing: 0) {
                if viewModel.currentState == .active {
                    // Top Dynamic Safety Capsule (Isolated)
                    ActiveTripTopCapsuleView(viewModel: viewModel, onOpenSettings: { showSettings = true })
                        .padding(.top, 8)
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    // Top Panel: Header + Search + Location Warnings + Recents
                    topPanel
                }
                
                Spacer()
                
                // Trailing controls stack (Locate button)
                HStack {
                    Spacer()
                    locateButton
                }
                .padding(.trailing, 16)
                .padding(.bottom, viewModel.currentState == .active ? 8 : (selectedMapItem != nil ? 8 : 16))
                
                // Active Trip Bottom Drawer vs Destination Action Card
                if viewModel.currentState == .active {
                    ActiveTripBottomDrawerView(
                        viewModel: viewModel,
                        alertMessage: $alertMessage,
                        showAlertError: $showAlertError
                    )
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
        .sheet(isPresented: Bindable(viewModel).showTimeExtensionSheet) {
            TimeExtensionSheet(viewModel: viewModel)
                .presentationDetents([.fraction(0.62), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color.appBackground)
        }
//        .sheet(isPresented: Bindable(viewModel).showLicensePlateScanner) {
//            LicensePlateScannerView()
//        }
        .alert("Authentication Error", isPresented: $showAlertError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
        .onChange(of: isSearchFocused) { _, newValue in
            if newValue && viewModel.currentState != .active {
                selectedMapItem = nil
            }
        }
        .onChange(of: selectedMapItem) { _, newItem in
            if let item = newItem, viewModel.currentState != .active {
                let itemCoord = item.placemark.coordinate
                if viewModel.destinationCoordinate?.latitude != itemCoord.latitude || viewModel.destinationCoordinate?.longitude != itemCoord.longitude {
                    viewModel.selectDestination(item.name ?? "Destination", coordinate: itemCoord)
                }
            }
        }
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
//                    Button(action: { viewModel.showLicensePlateScanner = true }) {
//                        Image(systemName: "camera.viewfinder")
//                            .font(.title3)
//                            .foregroundStyle(.cyan)
//                            .padding(10)
//                            .background(Color.panelBackground)
//                            .clipShape(Circle())
//                    }
//                    .accessibilityIdentifier("verifyTaxiButton")
                    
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
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(fav.name)
                                                .font(.subheadline)
                                                .fontWeight(.semibold)
                                                .foregroundStyle(Color.primaryText)
                                            
                                            if let addr = fav.address, !addr.isEmpty {
                                                Text(addr)
                                                    .font(.caption2)
                                                    .foregroundStyle(.gray)
                                                    .lineLimit(1)
                                            }
                                        }
                                        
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
                Text("Location Denied: Enable in iOS Settings for safety tracking.")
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
        
        if viewModel.contactsManager.savedContacts.isEmpty && !hasDismissedNoContactsBanner {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.exclamationmark")
                    .foregroundStyle(.orange)
                
                Button(action: {
                    showSettings = true
                }) {
                    HStack(spacing: 4) {
                        Text("No SOS contacts added.")
                            .fontWeight(.semibold)
                        Text("Add contacts")
                            .fontWeight(.bold)
                            .underline()
                    }
                    .font(.caption)
                    .foregroundStyle(Color.primaryText)
                }
                .accessibilityIdentifier("addEmergencyContactsBannerButton")
                
                Spacer()
                
                Button(action: {
                    withAnimation {
                        hasDismissedNoContactsBanner = true
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.caption2)
                        .foregroundStyle(.gray)
                        .padding(4)
                }
                .accessibilityIdentifier("dismissNoContactsBannerButton")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.18))
            .cornerRadius(10)
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }
        
        // MARK: - Locate Me Button
        
        private var locateButton: some View {
            Button(action: {
                withAnimation {
                    if let userCoord = viewModel.locationManager.currentLocation?.coordinate {
                        position = .camera(
                            MapCamera(
                                centerCoordinate: userCoord,
                                distance: 2000,
                                heading: 0,
                                pitch: 0
                            )
                        )
                    } else {
                        position = .userLocation(fallback: .automatic)
                    }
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
                                iconName: "star.fill",
                                address: mapItem.placemark.title ?? mapItem.name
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
                let isRouteValid = viewModel.locationManager.currentETA != nil && viewModel.locationManager.routeError == nil && !viewModel.locationManager.isCalculatingRoute
                
                Button(action: {
                    if let selectedETA = (useTollFreeRoute ? viewModel.locationManager.tollFreeETA : viewModel.locationManager.currentETA) ?? viewModel.locationManager.currentETA {
                        withAnimation {
                            viewModel.startTrip(routeETA: selectedETA)
                        }
                    }
                }) {
                    Text(isRouteValid ? "Start Monitoring" : (viewModel.locationManager.isCalculatingRoute ? "Calculating Route..." : "Route Unavailable"))
                        .font(.headline)
                        .fontWeight(.black)
                        .foregroundStyle(isRouteValid ? .black : .white.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(isRouteValid ? Color.orange : Color.gray.opacity(0.3))
                        .clipShape(Capsule())
                }
                .disabled(!isRouteValid)
                
                if viewModel.locationManager.routeError != nil {
                    Button(action: {
                        let manualETA = Date().addingTimeInterval(15 * 60)
                        withAnimation {
                            viewModel.startTrip(routeETA: manualETA)
                        }
                    }) {
                        Text("Start Manual Safe Trip (15m Timer)")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.cyan)
                    }
                    .padding(.top, 2)
                }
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
    let onMapTapped: () -> Void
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
    
    private func historyOpacity(total: Int, index: Int) -> Double {
        let diff = Double(max(0, total - 1 - index))
        return max(0.12, 0.45 - diff * 0.1)
    }
    
    var body: some View {
        MapReader { proxy in
            Map(position: $position, selection: $selectedMapItem, scope: scope) {
                // MARK: - Native Directional Navigation Puck with Live Rotating Beam & Arrow
                if let curLoc = locationManager.currentLocation {
                    Annotation("My Location", coordinate: curLoc.coordinate) {
                        NativeNavigationPuckView(
                            location: curLoc,
                            heading: locationManager.currentHeading,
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
                        let favMapItem: MKMapItem = {
                            let item = MKMapItem(placemark: MKPlacemark(coordinate: fav.coordinate))
                            item.name = fav.name
                            return item
                        }()
                        
                        Marker(fav.name, systemImage: fav.iconName, coordinate: fav.coordinate)
                            .tint(.yellow)
                            .tag(favMapItem)
                    }
                }
                
                if let selectedMapItem {
                    Marker(selectedMapItem.name ?? "Destination", coordinate: selectedMapItem.placemark.coordinate)
                        .tint(.cyan)
                } else if let destCoord = destinationCoordinate, isActive {
                    Marker(destinationName.isEmpty ? "Destination" : destinationName, coordinate: destCoord)
                        .tint(.cyan)
                }
                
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
            .mapStyle(.standard(elevation: .flat))
            .onTapGesture {
                onMapTapped()
            }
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
            .onChange(of: locationManager.currentLocation?.coordinate.latitude) { _, _ in
                if let center = locationManager.currentLocation?.coordinate {
                    searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
                }
            }
        }
    }
}

// MARK: - Isolated Active Trip Top Capsule View

struct ActiveTripTopCapsuleView: View {
    var viewModel: AppViewModel
    var onOpenSettings: () -> Void
    
    var body: some View {
        if let toastMsg = viewModel.routeAdjustedToastMessage {
            // Priority 0: Auto-Reroute Non-Intrusive Pill
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(.cyan)
                    .font(.caption)
                Text(toastMsg)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.primaryText)
                Spacer()
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.cyan.opacity(0.4))
            .transition(.move(edge: .top).combined(with: .opacity))
            
        } else if viewModel.showRouteDeviationAlert {
            // Priority 1: Deviation Alert
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.red)
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Route Deviation Detected")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                        Text("Vehicle off planned route. SOS in \(viewModel.deviationPromptSecondsRemaining)s")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                }
                
                HStack(spacing: 10) {
                    Button(action: {
                        withAnimation {
                            viewModel.acceptDetour()
                        }
                    }) {
                        Text("I'm Okay")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.green)
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        viewModel.manualSOS()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.shield.fill")
                            Text("SOS")
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(14)
            .appleGlassCard(cornerRadius: 18, strokeColor: Color.red.opacity(0.5))
            .shadow(color: Color.red.opacity(0.3), radius: 10, x: 0, y: 4)
            
        } else if viewModel.showUnscheduledStopBanner {
            // Priority 2: Unscheduled Stop
            HStack(spacing: 10) {
                Image(systemName: "pause.circle.fill")
                    .foregroundStyle(.orange)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unscheduled Stop Detected")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                    Text("Vehicle stopped for >3 mins")
                        .font(.caption2)
                        .foregroundStyle(Color.secondaryText)
                }
                Spacer()
                Button(action: {
                    withAnimation { viewModel.acknowledgeUnscheduledStop() }
                }) {
                    Text("I'm Okay")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .appleGlassCard(cornerRadius: 16, strokeColor: Color.orange.opacity(0.4))
            
        } else if viewModel.showInefficientRideBanner {
            // Priority 3: Inefficient Route / Long Detour
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Long Detour Detected")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                    Text(viewModel.inefficientRideDetailsText.isEmpty ? "Ride is significantly longer than original route." : viewModel.inefficientRideDetailsText)
                        .font(.caption2)
                        .foregroundStyle(Color.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: {
                    withAnimation { viewModel.dismissInefficientRideBanner() }
                }) {
                    Text("Dismiss")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.primaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.cardBorder)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .appleGlassCard(cornerRadius: 16, strokeColor: Color.yellow.opacity(0.4))
            
        } else if viewModel.locationManager.currentOffRouteDistance >= viewModel.locationManager.dynamicOffRouteThreshold * 0.6 || viewModel.locationManager.movingAwayStartTime != nil {
            // Priority 4: Off-Route Notice (threshold scales with speed)
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text(viewModel.locationManager.currentOffRouteDistance >= viewModel.locationManager.dynamicOffRouteThreshold * 0.6 ? "Off Planned Route (+\(Int(viewModel.locationManager.currentOffRouteDistance))m) · Monitoring" : "Heading Away from Destination · Monitoring")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.orange)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.orange.opacity(0.3))
            
        } else {
            // Priority 5: Normal Secure Corridor Monitoring
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("ON ROUTE")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }
                
                Spacer()
                
                if let destCoord = viewModel.destinationCoordinate,
                   let curLoc = viewModel.locationManager.currentLocation {
                    let distKm = curLoc.distance(from: CLLocation(latitude: destCoord.latitude, longitude: destCoord.longitude)) / 1000.0
                    Text(String(format: "%.1f km left", distKm))
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                }
                
                if let spd = viewModel.locationManager.currentLocation?.speed, spd > 0 {
                    Text(String(format: "· %.0f km/h", spd * 3.6))
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                }
                
                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape.fill")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }
                .accessibilityIdentifier("settingsButton")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.green.opacity(0.3))
        }
    }
}

// MARK: - Isolated Active Trip Bottom Drawer View

struct ActiveTripBottomDrawerView: View {
    var viewModel: AppViewModel
    @Binding var alertMessage: String
    @Binding var showAlertError: Bool
    
    var body: some View {
        VStack(spacing: 12) {
            // Header Row: Destination + ETA + Red SOS
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "car.fill")
                            .foregroundStyle(.cyan)
                            .font(.subheadline)
                        Text(viewModel.destinationName.isEmpty ? "Destination" : viewModel.destinationName)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                            .lineLimit(1)
                    }
                    
                    if let currentETA = viewModel.locationManager.currentETA {
                        Text("ETA \(formattedTime(currentETA))")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.secondaryText)
                    }
                }
                
                Spacer()
                
                // Red SOS Button
                Button(action: { viewModel.manualSOS() }) {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.shield.fill")
                            .font(.caption)
                        Text("SOS")
                            .font(.caption)
                            .fontWeight(.black)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.red)
                    .clipShape(Capsule())
                    .shadow(color: Color.red.opacity(0.4), radius: 6, x: 0, y: 2)
                }
                .accessibilityIdentifier("sosNowButton")
            }
            .padding(.horizontal, 16)
            
            Divider()
                .background(Color.adaptiveDivider)
                .padding(.horizontal, 16)
            
            // Countdown & Progress Bar
            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(viewModel.displayTimerString)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.primaryText)
                    
                    Text("REMAINING")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.gray)
                    
                    Spacer()
                    
                    // Quick Extension Pills
                    HStack(spacing: 6) {
                        Button("+5m") {
                            withAnimation { viewModel.extendTripManually(minutes: 5) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        
                        Button("+10m") {
                            withAnimation { viewModel.extendTripManually(minutes: 10) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        .accessibilityIdentifier("extendButton")
                        
                        Button("+15m") {
                            withAnimation { viewModel.extendTripManually(minutes: 15) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        
                        Button("...") {
                            viewModel.showTimeExtensionSheet = true
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.gray)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cardBorder)
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 16)
                
                let progressFraction = max(0, min(viewModel.remainingTime / viewModel.totalTripDuration, 1.0))
                ProgressView(value: progressFraction)
                    .tint(.cyan)
                    .padding(.horizontal, 16)
            }
            
            // Undo Toast
            if viewModel.showUndoToast, let lastSeconds = viewModel.lastManualExtensionSeconds {
                HStack(spacing: 8) {
                    let mins = Int(lastSeconds / 60)
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(.cyan)
                    Text("Added +\(mins)m to safety timer")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.primaryText)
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
                .background(Color.elevatedBackground)
                .cornerRadius(10)
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            
            // Arrival Banner
            if viewModel.showArrivalBanner {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You've Arrived!")
                            .font(.subheadline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                        Text("Slide below to confirm you are safe.")
                            .font(.caption)
                            .foregroundStyle(Color.secondaryText)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.18))
                .cornerRadius(12)
                .padding(.horizontal, 16)
            }
            
            // Safe Slider to end trip
            SafeSlider {
                viewModel.endTrip { success in
                    if !success {
                        alertMessage = "Verification failed. Please try again."
                        showAlertError = true
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .padding(.top, 12)
        .background(
            Color.panelBackground
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28
                    )
                    .stroke(Color.cardBorder, lineWidth: 1)
                )
                .shadow(color: Color.panelShadow, radius: 16, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }
    
    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Native Directional Navigation Puck View with Rotating Cone Beam & Arrow

struct NativeNavigationPuckView: View {
    let location: CLLocation?
    let heading: CLHeading?
    let destinationCoordinate: CLLocationCoordinate2D?
    let isActive: Bool
    
    /// Live true bearing in degrees (0...360) where phone/vehicle is oriented
    private var bearing: Double {
        if let h = heading, h.trueHeading >= 0 {
            return h.trueHeading
        } else if let h = heading, h.magneticHeading >= 0 {
            return h.magneticHeading
        } else if let loc = location, loc.course >= 0 {
            return loc.course
        } else if let loc = location, let dest = destinationCoordinate {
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
    

