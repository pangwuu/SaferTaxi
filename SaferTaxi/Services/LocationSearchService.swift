import Foundation
import MapKit
import Observation

@MainActor
@Observable
class LocationSearchService: NSObject, MKLocalSearchCompleterDelegate {
    var searchQuery: String = "" {
        didSet {
            handleQueryChange(searchQuery)
        }
    }
    var completions: [MKLocalSearchCompletion] = []
    var isSearching: Bool = false
    
    private let completer: MKLocalSearchCompleter
    private var searchTask: Task<Void, Never>?
    
    override init() {
        self.completer = MKLocalSearchCompleter()
        super.init()
        
        self.completer.delegate = self
        self.completer.resultTypes = [.address, .pointOfInterest]
    }
    
    private func handleQueryChange(_ query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            completer.cancel()
            completer.queryFragment = ""
            completions = []
            isSearching = false
            return
        }
        
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            self.completer.queryFragment = trimmed
        }
    }
    
    func updateRegion(_ region: MKCoordinateRegion) {
        completer.region = region
    }
    
    func cancelSearch() {
        searchTask?.cancel()
        searchQuery = ""
        completions = []
        isSearching = false
        completer.cancel()
        completer.queryFragment = ""
    }
    
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        Task { @MainActor in
            // Guard against stale results arriving after search was cleared/cancelled
            if self.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.completions = []
            } else {
                self.completions = completer.results
            }
            self.isSearching = false
        }
    }
    
    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            if self.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.completions = []
            }
            self.isSearching = false
        }
    }
    
    func resolveCompletion(_ completion: MKLocalSearchCompletion) async -> MKMapItem? {
        let request = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: request)
        do {
            let response = try await search.start()
            return response.mapItems.first
        } catch {
            return nil
        }
    }
    
    func reverseGeocode(coordinate: CLLocationCoordinate2D, completion: @escaping (MKMapItem?) -> Void) {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        
        // Step 1: Check for established places / POIs within ~40m
        let poiRequest = MKLocalPointsOfInterestRequest(center: coordinate, radius: 40)
        let poiSearch = MKLocalSearch(request: poiRequest)
        
        poiSearch.start { response, error in
            if let poiItem = response?.mapItems.first {
                Task { @MainActor in
                    completion(poiItem)
                }
                return
            }
            
            // Step 2: Fall back to standard reverse geocoding
            let geocoder = CLGeocoder()
            geocoder.reverseGeocodeLocation(location) { placemarks, error in
                Task { @MainActor in
                    guard let pm = placemarks?.first else {
                        let fallbackPlacemark = MKPlacemark(coordinate: coordinate)
                        let item = MKMapItem(placemark: fallbackPlacemark)
                        item.name = "Dropped Pin"
                        completion(item)
                        return
                    }
                    let mapItem = MKMapItem(placemark: MKPlacemark(placemark: pm))
                    let street = [pm.subThoroughfare, pm.thoroughfare].compactMap { $0 }.joined(separator: " ")
                    let name = pm.name ?? pm.areasOfInterest?.first ?? (!street.isEmpty ? street : pm.subLocality) ?? "Dropped Pin"
                    mapItem.name = name
                    completion(mapItem)
                }
            }
        }
    }
}
