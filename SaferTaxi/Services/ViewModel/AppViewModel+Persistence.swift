import Foundation
import CoreLocation

// MARK: - AppViewModel Settings, Recents & Favorites Persistence Operations

extension AppViewModel {
    
    // MARK: - Settings Persistence
    
    func saveSettings() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: settingsKey)
        }
        // Update locationManager threshold when settings change
        locationManager.etaDelayThreshold = TimeInterval(settings.etaDelayThresholdSeconds)
    }
    
    func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
            locationManager.etaDelayThreshold = TimeInterval(decoded.etaDelayThresholdSeconds)
        }
    }
    
    // MARK: - Recent Destinations Persistence
    
    func saveRecentDestinations() {
        if let encoded = try? JSONEncoder().encode(recentDestinations) {
            UserDefaults.standard.set(encoded, forKey: recentDestinationsKey)
        }
    }
    
    func loadRecentDestinations() {
        if let data = UserDefaults.standard.data(forKey: recentDestinationsKey),
           let decoded = try? JSONDecoder().decode([RecentDestination].self, from: data) {
            self.recentDestinations = decoded
        }
    }
    
    func addRecentDestination(name: String, coordinate: CLLocationCoordinate2D) {
        let newDest = RecentDestination(name: name, latitude: coordinate.latitude, longitude: coordinate.longitude, date: Date())
        
        // Remove existing if same name (case-insensitive match)
        recentDestinations.removeAll(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
        
        recentDestinations.insert(newDest, at: 0)
        
        // Keep top 10
        if recentDestinations.count > 10 {
            recentDestinations = Array(recentDestinations.prefix(10))
        }
        
        saveRecentDestinations()
    }
    
    func removeRecentDestination(id: UUID) {
        recentDestinations.removeAll(where: { $0.id == id })
        saveRecentDestinations()
    }
    
    func clearAllRecentDestinations() {
        recentDestinations.removeAll()
        saveRecentDestinations()
    }
    
    // MARK: - Favorites Management & Map Pin Visibility
    
    func saveFavoritesToStorage() {
        if let encoded = try? JSONEncoder().encode(favoriteDestinations) {
            UserDefaults.standard.set(encoded, forKey: favoritesKey)
        }
    }
    
    func loadFavoritesFromStorage() {
        if let data = UserDefaults.standard.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([FavoriteDestination].self, from: data) {
            self.favoriteDestinations = decoded
        }
    }
    
    func addFavoriteDestination(_ favorite: FavoriteDestination) {
        favoriteDestinations.removeAll(where: { $0.id == favorite.id || $0.name.caseInsensitiveCompare(favorite.name) == .orderedSame })
        favoriteDestinations.append(favorite)
        saveFavoritesToStorage()
    }
    
    func updateFavoriteDestination(_ updated: FavoriteDestination) {
        if let index = favoriteDestinations.firstIndex(where: { $0.id == updated.id }) {
            favoriteDestinations[index] = updated
            saveFavoritesToStorage()
        } else {
            addFavoriteDestination(updated)
        }
    }
    
    func removeFavoriteDestination(id: UUID) {
        favoriteDestinations.removeAll(where: { $0.id == id })
        saveFavoritesToStorage()
    }
    
    func removeFavoriteDestination(at offsets: IndexSet) {
        favoriteDestinations.remove(atOffsets: offsets)
        saveFavoritesToStorage()
    }
    
    func toggleFavoriteMapVisibility(id: UUID) {
        if let index = favoriteDestinations.firstIndex(where: { $0.id == id }) {
            favoriteDestinations[index].isVisibleOnMap.toggle()
            saveFavoritesToStorage()
        }
    }
    
    func setAllFavoritesMapVisibility(_ isVisible: Bool) {
        for i in 0..<favoriteDestinations.count {
            favoriteDestinations[i].isVisibleOnMap = isVisible
        }
        saveFavoritesToStorage()
    }
    
    var visibleFavoriteDestinations: [FavoriteDestination] {
        favoriteDestinations.filter { $0.isVisibleOnMap }
    }
}
