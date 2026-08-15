import Foundation
import CoreLocation

class GPXParserService: NSObject, XMLParserDelegate {
    private var coordinates: [CLLocationCoordinate2D] = []
    
    /// Parses a GPX XML file from a given URL or data object into array of CLLocationCoordinate2D
    static func parse(url: URL) -> [CLLocationCoordinate2D] {
        guard let parser = XMLParser(contentsOf: url) else { return [] }
        let delegate = GPXParserService()
        parser.delegate = delegate
        parser.parse()
        return delegate.coordinates
    }
    
    static func parse(data: Data) -> [CLLocationCoordinate2D] {
        let parser = XMLParser(data: data)
        let delegate = GPXParserService()
        parser.delegate = delegate
        parser.parse()
        return delegate.coordinates
    }
    
    // MARK: - XMLParserDelegate
    
    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String : String] = [:]
    ) {
        if elementName.lowercased() == "trkpt" || elementName.lowercased() == "wpt" {
            if let latStr = attributeDict["lat"], let lat = Double(latStr),
               let lonStr = attributeDict["lon"], let lon = Double(lonStr) {
                let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                coordinates.append(coord)
            }
        }
    }
}
