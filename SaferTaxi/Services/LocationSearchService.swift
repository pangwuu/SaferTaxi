import Foundation
import MapKit
import Combine

@MainActor
class LocationSearchService: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var searchQuery: String = ""
    @Published var completions: [MKLocalSearchCompletion] = []
    @Published var isSearching: Bool = false
    
    private let completer: MKLocalSearchCompleter
    private var cancellables = Set<AnyCancellable>()
    
    override init() {
        self.completer = MKLocalSearchCompleter()
        super.init()
        
        self.completer.delegate = self
        self.completer.resultTypes = [.address, .pointOfInterest]
        
        $searchQuery
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .removeDuplicates()
            .sink { [weak self] query in
                guard let self = self else { return }
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    self.completer.cancel()
                    self.completer.queryFragment = ""
                    self.completions = []
                    self.isSearching = false
                } else {
                    self.isSearching = true
                    self.completer.queryFragment = trimmed
                }
            }
            .store(in: &cancellables)
    }
    
    func updateRegion(_ region: MKCoordinateRegion) {
        completer.region = region
    }
    
    func cancelSearch() {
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
}
