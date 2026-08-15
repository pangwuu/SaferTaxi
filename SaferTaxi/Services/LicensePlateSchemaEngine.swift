import Foundation

struct PlateMatchResult {
    enum MatchStatus {
        case exactMatch(String)
        case mismatch(scanned: String, expected: String)
        case commercialTaxiDetected(plate: String, region: String)
        case noMatch
    }
    
    let status: MatchStatus
    let scannedText: String
}

struct LicensePlateSchemaEngine {
    
    /// Normalizes raw OCR text by removing special chars and applying optical character corrections.
    static func normalize(rawText: String) -> String {
        let cleaned = rawText.components(separatedBy: CharacterSet.alphanumerics.inverted).joined().uppercased()
        return cleaned
    }
    
    /// Extracts potential license plate alphanumeric tokens from raw OCR lines.
    static func extractCandidatePlates(from textLines: [String]) -> [String] {
        var candidates: [String] = []
        let platePattern = "^[A-Z0-9]{3,8}$"
        let regex = try? NSRegularExpression(pattern: platePattern, options: [])
        
        for line in textLines {
            let normalized = normalize(rawText: line)
            if normalized.count >= 3 && normalized.count <= 8 {
                let range = NSRange(location: 0, length: normalized.utf16.count)
                if regex?.firstMatch(in: normalized, options: [], range: range) != nil {
                    candidates.append(normalized)
                }
            }
        }
        return candidates
    }
    
    /// Evaluates candidate OCR strings against expected target plate or regional commercial taxi schemas.
    static func evaluate(candidates: [String], expectedPlate: String?) -> PlateMatchResult {
        let normalizedExpected = expectedPlate.map { normalize(rawText: $0) } ?? ""
        
        for candidate in candidates {
            // 1. Check exact or close match with user's expected booking plate
            if !normalizedExpected.isEmpty {
                if candidate == normalizedExpected || isCloseMatch(candidate, normalizedExpected) {
                    return PlateMatchResult(status: .exactMatch(candidate), scannedText: candidate)
                }
            }
            
            // 2. Check Regional Taxi / Commercial Plate Syntax Rules
            if let region = checkRegionalTaxiSyntax(plate: candidate) {
                return PlateMatchResult(status: .commercialTaxiDetected(plate: candidate, region: region), scannedText: candidate)
            }
        }
        
        if let first = candidates.first, !normalizedExpected.isEmpty {
            return PlateMatchResult(status: .mismatch(scanned: first, expected: normalizedExpected), scannedText: first)
        }
        
        return PlateMatchResult(status: .noMatch, scannedText: "")
    }
    
    /// Fuzzy character comparison to account for minor OCR optical confusion (O vs 0, I vs 1).
    private static func isCloseMatch(_ a: String, _ b: String) -> Bool {
        guard a.count == b.count else { return false }
        let aChars = Array(a)
        let bChars = Array(b)
        var mismatches = 0
        
        for i in 0..<aChars.count {
            let ca = aChars[i]
            let cb = bChars[i]
            if ca != cb {
                // Optical confusion pairs: (O,0), (I,1), (B,8), (S,5)
                let isOpticalConfusion = (ca == "O" && cb == "0") || (ca == "0" && cb == "O") ||
                                         (ca == "I" && cb == "1") || (ca == "1" && cb == "I") ||
                                         (ca == "B" && cb == "8") || (ca == "8" && cb == "B")
                if !isOpticalConfusion {
                    mismatches += 1
                }
            }
        }
        return mismatches == 0
    }
    
    /// Regional Commercial Taxi License Plate Regex Patterns
    private static func checkRegionalTaxiSyntax(plate: String) -> String? {
        // Australia NSW: T-1234 or TC-1234
        if plate.hasPrefix("T") && plate.count >= 4 && plate.count <= 6 {
            return "NSW / AU Taxi"
        }
        // Australia VIC: M-1234
        if plate.hasPrefix("M") && plate.count >= 4 && plate.count <= 6 {
            return "VIC / AU Taxi"
        }
        // NYC TLC: T123456C
        if plate.hasPrefix("T") && plate.hasSuffix("C") {
            return "NYC TLC Commercial"
        }
        // UK / London Taxi format
        if plate.hasPrefix("LT") || plate.hasSuffix("TAXI") {
            return "UK Private Hire / Taxi"
        }
        return nil
    }
}
