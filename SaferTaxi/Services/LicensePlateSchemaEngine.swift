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
    
    /// Fuzzy character comparison to account for minor OCR optical confusion (O vs 0, I vs 1, S vs 5, B vs 8, Z vs 2, G vs 6).
    static func isCloseMatch(_ a: String, _ b: String) -> Bool {
        guard a.count == b.count else { return false }
        let aChars = Array(a)
        let bChars = Array(b)
        var mismatches = 0
        
        for i in 0..<aChars.count {
            let ca = aChars[i]
            let cb = bChars[i]
            if ca != cb {
                // Optical confusion pairs: (O,0), (I,1), (B,8), (S,5), (Z,2), (G,6)
                let isOpticalConfusion = (ca == "O" && cb == "0") || (ca == "0" && cb == "O") ||
                                         (ca == "I" && cb == "1") || (ca == "1" && cb == "I") ||
                                         (ca == "B" && cb == "8") || (ca == "8" && cb == "B") ||
                                         (ca == "S" && cb == "5") || (ca == "5" && cb == "S") ||
                                         (ca == "Z" && cb == "2") || (ca == "2" && cb == "Z") ||
                                         (ca == "G" && cb == "6") || (ca == "6" && cb == "G")
                if !isOpticalConfusion {
                    mismatches += 1
                }
            }
        }
        return mismatches == 0
    }
    
    /// Regional Commercial Taxi License Plate Regex Patterns
    static func checkRegionalTaxiSyntax(plate: String) -> String? {
        // Australia NSW: T followed by 4-5 digits (e.g., T1234, T12345) or TC followed by 4 digits (TC1234)
        if (plate.range(of: "^T[0-9]{4,5}$", options: .regularExpression) != nil) ||
           (plate.range(of: "^TC[0-9]{4}$", options: .regularExpression) != nil) {
            return "NSW / AU Taxi"
        }
        // Australia VIC: M followed by 4 digits (e.g., M1234)
        if plate.range(of: "^M[0-9]{4}$", options: .regularExpression) != nil {
            return "VIC / AU Taxi"
        }
        // NYC TLC: T followed by 6 digits and C (e.g., T123456C)
        if plate.range(of: "^T[0-9]{6}C$", options: .regularExpression) != nil {
            return "NYC TLC Commercial"
        }
        // UK / London Taxi format
        if (plate.range(of: "^LT[0-9]{2}[A-Z]{3}$", options: .regularExpression) != nil) || plate.hasSuffix("TAXI") {
            return "UK Private Hire / Taxi"
        }
        return nil
    }
}
