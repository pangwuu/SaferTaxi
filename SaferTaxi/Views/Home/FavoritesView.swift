import SwiftUI
import MapKit

struct FavoritesView: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    var onSelect: (FavoriteDestination) -> Void
    
    @State private var showAddSheet = false
    @State private var newName = ""
    @State private var selectedIcon = "star.fill"
    @StateObject private var searchService = LocationSearchService()
    @State private var selectedMapItem: MKMapItem?
    @State private var selectedCompletion: MKLocalSearchCompletion?
    
    let iconOptions = [
        ("Home", "house.fill"),
        ("Work", "briefcase.fill"),
        ("Gym", "dumbbell.fill"),
        ("Partner", "heart.fill"),
        ("Favorite", "star.fill")
    ]
    
    var body: some View {
        NavigationStack {
            List {
                if viewModel.favoriteDestinations.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "star.slash")
                            .font(.system(size: 44))
                            .foregroundStyle(.gray)
                        Text("No Favorite Locations")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("Add your frequently visited places for 1-tap navigation.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 24)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .listRowBackground(Color.clear)
                } else {
                    Section(header: Text("SAVED FAVORITES (\(viewModel.favoriteDestinations.count))")) {
                        ForEach(viewModel.favoriteDestinations) { fav in
                            Button(action: {
                                onSelect(fav)
                                dismiss()
                            }) {
                                HStack(spacing: 14) {
                                    Image(systemName: fav.iconName)
                                        .font(.title3)
                                        .foregroundStyle(.yellow)
                                        .frame(width: 32, height: 32)
                                        .background(Color.yellow.opacity(0.15))
                                        .clipShape(Circle())
                                    
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(fav.name)
                                            .font(.body)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.primary)
                                        Text(String(format: "%.4f, %.4f", fav.latitude, fav.longitude))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    viewModel.removeFavoriteDestination(id: fav.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                        .onDelete { offsets in
                            viewModel.removeFavoriteDestination(at: offsets)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Favorites")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
                
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showAddSheet = true }) {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                addFavoriteSheet
            }
        }
    }
    
    // MARK: - Add Favorite Sub-Sheet
    
    private var addFavoriteSheet: some View {
        NavigationStack {
            Form {
                Section(header: Text("Favorite Details")) {
                    TextField("Name (e.g. Home, Work)", text: $newName)
                    
                    Picker("Icon", selection: $selectedIcon) {
                        ForEach(iconOptions, id: \.1) { label, icon in
                            Label(label, systemImage: icon).tag(icon)
                        }
                    }
                }
                
                Section(header: Text("Search Location")) {
                    TextField("Search address or place...", text: $searchService.searchQuery)
                    
                    if searchService.isSearching {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                    }
                    
                    if !searchService.completions.isEmpty {
                        ForEach(searchService.completions, id: \.self) { completion in
                            Button(action: {
                                selectedCompletion = completion
                                Task {
                                    if let item = await searchService.resolveCompletion(completion) {
                                        selectedMapItem = item
                                        if newName.isEmpty {
                                            newName = completion.title
                                        }
                                        searchService.completions = []
                                    }
                                }
                            }) {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(completion.title)
                                            .foregroundStyle(.primary)
                                            .fontWeight(.semibold)
                                        Text(completion.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if selectedCompletion == completion {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.blue)
                                    }
                                }
                            }
                        }
                    } else if let selectedMapItem {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(selectedMapItem.name ?? "Selected Location")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.primary)
                                Text(selectedMapItem.placemark.title ?? "")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "checkmark")
                                .foregroundStyle(.blue)
                        }
                    }
                }
            }
            .onAppear {
                let center = viewModel.locationManager.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
                searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
            }
            .navigationTitle("Add Favorite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showAddSheet = false
                        selectedCompletion = nil
                        selectedMapItem = nil
                        searchService.cancelSearch()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if let item = selectedMapItem {
                            let fav = FavoriteDestination(
                                name: newName.isEmpty ? (item.name ?? "Favorite") : newName,
                                latitude: item.placemark.coordinate.latitude,
                                longitude: item.placemark.coordinate.longitude,
                                iconName: selectedIcon
                            )
                            viewModel.addFavoriteDestination(fav)
                            showAddSheet = false
                            newName = ""
                            selectedCompletion = nil
                            selectedMapItem = nil
                            searchService.cancelSearch()
                        }
                    }
                    .disabled(selectedMapItem == nil)
                    .fontWeight(.bold)
                }
            }
        }
    }
}
