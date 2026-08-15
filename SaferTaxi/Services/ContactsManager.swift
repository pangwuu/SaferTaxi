import Foundation
import Observation

@Observable
class ContactsManager {
    var savedContacts: [EmergencyContact] = []
    
    init() {
        loadContactsFromStorage()
    }
    
    private let storageKey = "SaferTaxiSavedContacts"
    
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
    
    func addContact(_ contact: EmergencyContact) {
        // Enforce 1-3 contacts limit
        guard savedContacts.count < 3 else { return }
        // Clean phone number formatting (keep digits only)
        let cleanedPhone = contact.phoneNumber.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
        guard !cleanedPhone.isEmpty else { return }
        
        if !savedContacts.contains(where: {
            let existingClean = $0.phoneNumber.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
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
