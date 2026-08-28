import SwiftUI
import MapKit

struct FavoritesView: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    var onSelect: (FavoriteDestination) -> Void
    
    @State private var showAddSheet = false
    @State private var favoriteToEdit: FavoriteDestination? = nil
    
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
                    Section {
                        ForEach(viewModel.favoriteDestinations) { fav in
                            Button(action: {
                                onSelect(fav)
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
                                        
                                        if let addr = fav.address, !addr.isEmpty {
                                            Text(addr)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        } else {
                                            Text(String(format: "%.4f, %.4f", fav.latitude, fav.longitude))
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Button {
                                        viewModel.toggleFavoriteMapVisibility(id: fav.id)
                                    } label: {
                                        Image(systemName: fav.isVisibleOnMap ? "eye.fill" : "eye.slash")
                                            .font(.subheadline)
                                            .foregroundStyle(fav.isVisibleOnMap ? .cyan : .gray.opacity(0.6))
                                            .padding(6)
                                    }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel(fav.isVisibleOnMap ? "Hide pin on map" : "Show pin on map")
                                    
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
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    favoriteToEdit = fav
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(.blue)
                            }
                            .contextMenu {
                                Button {
                                    viewModel.toggleFavoriteMapVisibility(id: fav.id)
                                } label: {
                                    Label(fav.isVisibleOnMap ? "Hide from Map" : "Show on Map", systemImage: fav.isVisibleOnMap ? "eye.slash" : "eye")
                                }
                                
                                Button {
                                    favoriteToEdit = fav
                                } label: {
                                    Label("Edit Details", systemImage: "pencil")
                                }
                                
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
                    } header: {
                        HStack {
                            Text("SAVED FAVORITES (\(viewModel.favoriteDestinations.count))")
                            Spacer()
                            Menu {
                                Button {
                                    viewModel.setAllFavoritesMapVisibility(true)
                                } label: {
                                    Label("Show All on Map", systemImage: "eye")
                                }
                                Button {
                                    viewModel.setAllFavoritesMapVisibility(false)
                                } label: {
                                    Label("Hide All on Map", systemImage: "eye.slash")
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "map")
                                    Text("\(viewModel.visibleFavoriteDestinations.count)/\(viewModel.favoriteDestinations.count) on map")
                                    Image(systemName: "chevron.down")
                                        .font(.caption2)
                                }
                                .font(.caption)
                                .foregroundStyle(.cyan)
                                .textCase(.none)
                            }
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
                FavoriteEditorSheet(mode: .add, viewModel: viewModel)
            }
            .sheet(item: $favoriteToEdit) { fav in
                FavoriteEditorSheet(mode: .edit(fav), viewModel: viewModel)
            }
        }
    }
}

// MARK: - Reusable Favorite Editor Sheet (Add & Edit)

struct FavoriteEditorSheet: View {
    enum Mode {
        case add
        case edit(FavoriteDestination)
        
        var title: String {
            switch self {
            case .add: return "Add Favorite"
            case .edit: return "Edit Favorite"
            }
        }
    }
    
    let mode: Mode
    var viewModel: AppViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var name: String = ""
    @State private var selectedIcon: String = "star.fill"
    @State private var isVisibleOnMap: Bool = true
    @State private var searchService = LocationSearchService()
    @State private var selectedMapItem: MKMapItem?
    @State private var selectedCompletion: MKLocalSearchCompletion?
    @State private var existingAddress: String?
    @State private var existingCoordinate: CLLocationCoordinate2D?
    
    let iconOptions = [
        ("Home", "house.fill"),
        ("Work", "briefcase.fill"),
        ("Gym", "dumbbell.fill"),
        ("Partner", "heart.fill"),
        ("Favorite", "star.fill"),
        ("Coffee", "cup.and.saucer.fill"),
        ("Shopping", "cart.fill"),
        ("Medical", "cross.case.fill"),
        ("School", "graduationcap.fill"),
        ("Airport", "airplane"),
        ("Hotel", "bed.double.fill"),
        ("Nightlife", "wineglass.fill")
    ]
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Favorite Details")) {
                    TextField("Name (e.g. Home, Work, Gym)", text: $name)
                    
                    Picker("Icon", selection: $selectedIcon) {
                        ForEach(iconOptions, id: \.1) { label, icon in
                            Label(label, systemImage: icon).tag(icon)
                        }
                    }
                    
                    Toggle("Show Pin on Map", isOn: $isVisibleOnMap)
                }
                
                Section(header: Text(isEditingExistingLocation ? "Current & New Location" : "Search Location")) {
                    // Show current location in edit mode
                    if let coord = existingCoordinate, selectedMapItem == nil {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(existingAddress ?? "Saved Location")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.primary)
                                Text(String(format: "%.4f, %.4f", coord.latitude, coord.longitude))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                    
                    TextField(isEditingExistingLocation ? "Search to change location..." : "Search address or place...", text: $searchService.searchQuery)
                    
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
                                        if name.isEmpty {
                                            name = completion.title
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
                            VStack(alignment: .leading, spacing: 3) {
                                Text(selectedMapItem.name ?? "Selected Location")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.primary)
                                if let subtitle = selectedMapItem.placemark.title {
                                    Text(subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                }
            }
            .onAppear {
                setupInitialState()
            }
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveFavorite()
                    }
                    .disabled(!canSave)
                    .fontWeight(.bold)
                }
            }
        }
    }
    
    private var isEditingExistingLocation: Bool {
        if case .edit = mode { return true }
        return false
    }
    
    private var canSave: Bool {
        let hasValidName = !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        switch mode {
        case .add:
            return hasValidName && selectedMapItem != nil
        case .edit:
            return hasValidName && (selectedMapItem != nil || existingCoordinate != nil)
        }
    }
    
    private func setupInitialState() {
        let center = viewModel.locationManager.currentLocation?.coordinate ?? CLLocationCoordinate2D(latitude: -33.8688, longitude: 151.2093)
        searchService.updateRegion(MKCoordinateRegion(center: center, latitudinalMeters: 50000, longitudinalMeters: 50000))
        
        switch mode {
        case .add:
            name = ""
            selectedIcon = "star.fill"
            isVisibleOnMap = true
            existingCoordinate = nil
            existingAddress = nil
        case .edit(let fav):
            name = fav.name
            selectedIcon = fav.iconName
            isVisibleOnMap = fav.isVisibleOnMap
            existingCoordinate = fav.coordinate
            existingAddress = fav.address
        }
    }
    
    private func saveFavorite() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        
        switch mode {
        case .add:
            guard let item = selectedMapItem else { return }
            let addressString = item.placemark.title ?? item.name
            let fav = FavoriteDestination(
                name: trimmedName.isEmpty ? (item.name ?? "Favorite") : trimmedName,
                latitude: item.placemark.coordinate.latitude,
                longitude: item.placemark.coordinate.longitude,
                iconName: selectedIcon,
                address: addressString,
                isVisibleOnMap: isVisibleOnMap
            )
            viewModel.addFavoriteDestination(fav)
            dismiss()
            
        case .edit(let existingFav):
            let lat: Double
            let lon: Double
            let addressString: String?
            
            if let newItem = selectedMapItem {
                lat = newItem.placemark.coordinate.latitude
                lon = newItem.placemark.coordinate.longitude
                addressString = newItem.placemark.title ?? newItem.name
            } else if let existingCoord = existingCoordinate {
                lat = existingCoord.latitude
                lon = existingCoord.longitude
                addressString = existingAddress
            } else {
                return
            }
            
            let updated = FavoriteDestination(
                id: existingFav.id,
                name: trimmedName.isEmpty ? existingFav.name : trimmedName,
                latitude: lat,
                longitude: lon,
                iconName: selectedIcon,
                address: addressString,
                isVisibleOnMap: isVisibleOnMap
            )
            viewModel.updateFavoriteDestination(updated)
            dismiss()
        }
    }
}

