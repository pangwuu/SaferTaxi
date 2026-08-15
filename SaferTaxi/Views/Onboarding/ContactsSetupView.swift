import SwiftUI

struct ContactsSetupView: View {
    var contactsManager: ContactsManager
    var onComplete: () -> Void
    
    @State private var showPicker = false
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                VStack(spacing: 8) {
                    Text("Emergency Contacts")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    
                    Text("Select 1 to 3 trusted contacts who will receive location alerts in an emergency.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .padding(.top, 40)
                .padding(.bottom, 20)
                
                List {
                    Section(header: Text("Emergency Contacts (\(contactsManager.savedContacts.count)/3)")) {
                        ForEach(contactsManager.savedContacts) { contact in
                            HStack(spacing: 12) {
                                Image(systemName: "person.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(contact.name)
                                        .font(.body)
                                        .fontWeight(.semibold)
                                    Text(contact.phoneNumber)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    if let index = contactsManager.savedContacts.firstIndex(where: { $0.id == contact.id }) {
                                        contactsManager.savedContacts.remove(at: index)
                                        contactsManager.saveContactsToStorage()
                                    }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.subheadline)
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.borderless)
                            }
                            .padding(.vertical, 4)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    if let index = contactsManager.savedContacts.firstIndex(where: { $0.id == contact.id }) {
                                        contactsManager.savedContacts.remove(at: index)
                                        contactsManager.saveContactsToStorage()
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                        .onDelete { offsets in
                            contactsManager.removeContact(at: offsets)
                        }
                        
                        if contactsManager.savedContacts.count < 3 {
                            Button(action: { showPicker = true }) {
                                Label("Add Emergency Contact", systemImage: "plus.circle.fill")
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                
                VStack(spacing: 12) {
                    Button(action: onComplete) {
                        Text(canComplete ? "Complete Onboarding" : "Skip for now")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                    }
                    .accessibilityIdentifier("contactsCompleteButton")
                    .buttonStyle(.borderedProminent)
                    .tint(canComplete ? .blue : .gray)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
                .background(Color(uiColor: .systemGroupedBackground))
            }
        }
        .sheet(isPresented: $showPicker) {
            ContactPickerView { contact in
                contactsManager.addContact(contact)
            }
        }
    }
    
    private var canComplete: Bool {
        !contactsManager.savedContacts.isEmpty
    }
}
