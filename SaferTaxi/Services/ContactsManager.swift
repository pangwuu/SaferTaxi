import Foundation
import Observation

@Observable
class ContactsManager {
    var savedContacts: [EmergencyContact] = []
    
    init() {
        loadContactsFromStorage()
    }
    
    private let storageKey = AppConstants.StorageKeys.savedContacts
    
    func saveContactsToStorage() {
        if let encoded = try? JSONEncoder().encode(savedContacts) {
            UserDefaults.standard.set(encoded, forKey: storageKey)
        }
    }
    
    func loadContactsFromStorage() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([EmergencyContact].self, from: data) {
            self.savedContacts = decoded
        }
    }
    
    static func sanitizePhoneNumber(_ phone: String) -> String {
        let trimmed = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("+") {
            let digits = trimmed.dropFirst().components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
            return digits.isEmpty ? "" : "+" + digits
        } else {
            return trimmed.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        }
    }
    
    func addContact(_ contact: EmergencyContact) {
        // Enforce 1-3 contacts limit
        guard savedContacts.count < 3 else { return }
        // Clean phone number formatting (preserve leading '+', keep digits)
        let cleanedPhone = ContactsManager.sanitizePhoneNumber(contact.phoneNumber)
        guard !cleanedPhone.isEmpty else { return }
        
        if !savedContacts.contains(where: {
            let existingClean = ContactsManager.sanitizePhoneNumber($0.phoneNumber)
            return existingClean == cleanedPhone
        }) {
            var sanitizedContact = contact
            sanitizedContact.phoneNumber = cleanedPhone
            savedContacts.append(sanitizedContact)
            saveContactsToStorage()
        }
    }
    
    func removeContact(at offsets: IndexSet) {
        savedContacts.remove(atOffsets: offsets)
        saveContactsToStorage()
    }
}
