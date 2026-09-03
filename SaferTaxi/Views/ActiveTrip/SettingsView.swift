import SwiftUI
import CoreLocation
import AudioToolbox

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    
    @State private var showContactPicker = false
    @State private var isTestingAlarm = false
    @State private var testAlarmTimer: Timer?
    @State private var testMessage = ""
    @State private var showTestAlert = false
    @State private var showDocumentPicker = false
    
    // Auth state for toggle protection
    @State private var requireBiometrics: Bool = false
    @State private var isAuthenticatingToggle = false
    
    private var isLocationAuthorized: Bool {
        viewModel.locationManager.isLocationAuthorized
    }
    
    private var isDenied: Bool {
        viewModel.locationManager.authorizationStatus == .denied ||
        viewModel.locationManager.authorizationStatus == .restricted
    }
    
    private var locationStatusText: String {
        switch viewModel.locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return "Enabled"
        case .denied, .restricted:
            return "Denied - Please enable in iOS Settings"
        case .notDetermined:
            return "Not Determined"
        @unknown default:
            return "Unknown"
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                // Section 1: System Permissions & Testing
                Section(header: Text("App Permissions & Alert Testing")) {
                    // Location Permission Row
                    HStack {
                        Image(systemName: "location.fill")
                            .foregroundStyle(.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Location Permission")
                                .font(.body)
                            Text(locationStatusText)
                                .font(.caption)
                                .foregroundStyle(isLocationAuthorized ? .green : (isDenied ? .red : .orange))
                        }
                        Spacer()
                        if !isLocationAuthorized {
                            Button(isDenied ? "Open Settings" : "Grant Access") {
                                viewModel.locationManager.requestPermissions()
                            }
                            .font(.caption)
                            .fontWeight(.semibold)
                            .buttonStyle(.bordered)
                            .tint(.blue)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.body)
                                .foregroundStyle(.green)
                        }
                    }
                    
                    // Notification Permission Row
                    HStack {
                        Image(systemName: "bell.badge.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Notifications")
                                .font(.body)
                            Text(viewModel.notificationManager.isNotificationAuthorized ? "Authorized" : "Not Authorized")
                                .font(.caption)
                                .foregroundStyle(viewModel.notificationManager.isNotificationAuthorized ? .green : .red)
                        }
                        Spacer()
                        if !viewModel.notificationManager.isNotificationAuthorized {
                            Button("Enable") {
                                viewModel.notificationManager.requestPermissions { _ in }
                            }
                            .font(.caption)
                            .fontWeight(.semibold)
                            .buttonStyle(.bordered)
                            .tint(.orange)
                        }
                    }
                    
                    // Test Alarm & Notification Button
                    Button(action: runTestNotificationAndAlarm) {
                        HStack {
                            Image(systemName: isTestingAlarm ? "speaker.wave.3.fill" : "play.circle.fill")
                                .font(.title3)
                                .foregroundStyle(isTestingAlarm ? .orange : .blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isTestingAlarm ? "Testing Alarm Sound..." : "Test Alarm Sound & Notification")
                                    .fontWeight(.semibold)
                                Text("Sends a test notification and plays selected sound")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                }
                
                // Section 2: Security & Safety Buffer Options
                Section(header: Text("Security & Safety Options")) {
                    Toggle(isOn: Binding(
                        get: { requireBiometrics },
                        set: { newValue in
                            handleBiometricsToggle(newValue)
                        }
                    )) {
                        HStack {
                            Image(systemName: "faceid")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Require Passcode/FaceID to End")
                                    .font(.body)
                                Text("Prevents unauthorized cancellation")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    
                    Stepper(value: Bindable(viewModel).settings.safetyBufferMinutes, in: 1...60) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "timer")
                                    .foregroundStyle(.blue)
                                Text("Safety Buffer")
                                    .font(.body)
                                Text("\(viewModel.settings.safetyBufferMinutes) min")
                                    .font(.body)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.cyan)
                            }
                            Text("Minimum extra time added after estimated arrival (auto-scales with trip length)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.safetyBufferMinutes) { _, _ in
                        viewModel.saveSettings()
                    }
                    
                    Stepper(value: Bindable(viewModel).settings.etaDelayThresholdSeconds, in: 15...600, step: 15) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "bell.badge")
                                    .foregroundStyle(.blue)
                                Text("Delay Alert Threshold")
                                    .font(.body)
                            }
                            let totalSecs = viewModel.settings.etaDelayThresholdSeconds
                            let mins = totalSecs / 60
                            let secs = totalSecs % 60
                            let delayLabel: String = {
                                if mins == 0 {
                                    return "\(secs) sec"
                                } else if secs == 0 {
                                    return "\(mins) min"
                                } else {
                                    return "\(mins) min \(secs) sec"
                                }
                            }()
                            Text(delayLabel)
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(.cyan)
                            Text("Notify if traffic delay exceeds this duration")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.etaDelayThresholdSeconds) { _, _ in
                        viewModel.saveSettings()
                    }
                    
                    Stepper(value: Bindable(viewModel).settings.escalationGraceDurationSeconds, in: 15...60, step: 15) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "exclamationmark.shield")
                                    .foregroundStyle(.blue)
                                Text("Grace Period")
                                    .font(.body)
                                Text("\(viewModel.settings.escalationGraceDurationSeconds) sec")
                                    .font(.body)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.cyan)
                            }
                            Text("Countdown duration before emergency protocols engage after expiration")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.escalationGraceDurationSeconds) { _, _ in
                        viewModel.saveSettings()
                    }
                    
                    Toggle(isOn: Bindable(viewModel).settings.showRouteCorridorAndHistory) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "map")
                                    .foregroundStyle(.blue)
                                Text("Show Route Corridor & History")
                                    .font(.body)
                            }
                            Text("Draw dynamic 1000m deviation corridor and previous route lines on map")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.showRouteCorridorAndHistory) { _, _ in
                        viewModel.saveSettings()
                    }
                    
                    Toggle(isOn: Bindable(viewModel).settings.showFavoritesOnMap) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "mappin.and.ellipse")
                                    .foregroundStyle(.yellow)
                                Text("Show Saved Locations on Map")
                                    .font(.body)
                            }
                            Text("Display your chosen favorite pins on the map when idle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.showFavoritesOnMap) { _, _ in
                        viewModel.saveSettings()
                    }
                }
                
                // Section 3: Trip Sharing & Safety Messages
                Section(header: Text("Trip Sharing & Safety Messages"), footer: Text("When starting a trip or sharing your live ETA, SaferTaxi compiles Apple & Google Maps route links for your contacts.")) {
                    Toggle(isOn: Bindable(viewModel).settings.autoPromptShareOnTripStart) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "paperplane.fill")
                                    .foregroundStyle(.blue)
                                Text("Auto-Prompt Share on Trip Start")
                                    .font(.body)
                            }
                            Text("Automatically open the message composer when you begin monitoring")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.autoPromptShareOnTripStart) { _, _ in
                        viewModel.saveSettings()
                    }
                    
                    Toggle(isOn: Bindable(viewModel).settings.includeGoogleMapsFallbackLink) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Image(systemName: "map.fill")
                                    .foregroundStyle(.green)
                                Text("Include Google Maps Web Link")
                                    .font(.body)
                            }
                            Text("Includes a universal Google Maps URL for contacts on Android or web")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.settings.includeGoogleMapsFallbackLink) { _, _ in
                        viewModel.saveSettings()
                    }
                }
                
                // Section 4: Alarm Sound Selection
                Section(header: Text("Emergency Alarm Sound")) {
                    ForEach(AlarmSound.allCases, id: \.self) { sound in
                        Button(action: {
                            viewModel.settings.selectedSound = sound
                            viewModel.saveSettings()
                        }) {
                            HStack {
                                Text(sound.rawValue)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if viewModel.settings.selectedSound == sound {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                        .fontWeight(.bold)
                                }
                            }
                        }
                    }
                }
                
                // Section 4: Emergency Contacts Management
                Section(header: Text("Emergency Contacts"), footer: Text("Up to 3 contacts will be alerted in an emergency.")) {
                    ForEach(viewModel.contactsManager.savedContacts) { contact in
                        HStack(spacing: 12) {
                            Image(systemName: "person.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(contact.name)
                                    .font(.body)
                                Text(contact.phoneNumber)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) {
                                if let index = viewModel.contactsManager.savedContacts.firstIndex(where: { $0.id == contact.id }) {
                                    viewModel.contactsManager.savedContacts.remove(at: index)
                                    viewModel.contactsManager.saveContactsToStorage()
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.subheadline)
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.borderless)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                if let index = viewModel.contactsManager.savedContacts.firstIndex(where: { $0.id == contact.id }) {
                                    viewModel.contactsManager.savedContacts.remove(at: index)
                                    viewModel.contactsManager.saveContactsToStorage()
                                }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .onDelete { offsets in
                        viewModel.contactsManager.removeContact(at: offsets)
                    }
                    
                    if viewModel.contactsManager.savedContacts.count < 3 {
                        Button(action: { showContactPicker = true }) {
                            Label("Add Emergency Contact", systemImage: "plus.circle.fill")
                                .fontWeight(.semibold)
                        }
                    }
                }
                
                // Section 5: Developer & Testing Suite
                Section(header: Text("Developer & Testing Suite")) {
                    HStack {
                        Label("Sim Speed", systemImage: "gauge.with.needle.fill")
                            .foregroundStyle(.cyan)
                        Spacer()
                        Picker("Speed Multiplier", selection: Binding(
                            get: { viewModel.simulationSpeedMultiplier },
                            set: { viewModel.simulationSpeedMultiplier = $0 }
                        )) {
                            Text("1x").tag(1.0)
                            Text("2x").tag(2.0)
                            Text("5x").tag(5.0)
                            Text("10x").tag(10.0)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 180)
                    }
                    .accessibilityIdentifier("simulationSpeedPicker")
                    
                    Button(action: {
                        viewModel.startMockTrip()
                        dismiss()
                    }) {
                        Label("Start 1-Min Mock Trip", systemImage: "play.fill")
                            .foregroundStyle(.green)
                    }
                    .accessibilityIdentifier("startMockTripButton")
                    
                    Button(action: {
                        viewModel.fastForwardTimer(to: 10)
                        dismiss()
                    }) {
                        Label("Fast-Forward Timer to 10s", systemImage: "forward.fill")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityIdentifier("fastForwardButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugTriggerRouteDeviation()
                        dismiss()
                    }) {
                        Label("Trigger Route Deviation Alert", systemImage: "exclamationmark.shield.fill")
                            .foregroundStyle(.yellow)
                    }
                    .accessibilityIdentifier("triggerDeviationButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugSimulateNewRoute()
                        dismiss()
                    }) {
                        Label("Simulate New Route (Detour)", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .foregroundStyle(.cyan)
                    }
                    .accessibilityIdentifier("simulateNewRouteButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugTriggerUnscheduledStop()
                        dismiss()
                    }) {
                        Label("Simulate Unscheduled Stop (3 min stopped)", systemImage: "pause.circle.fill")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityIdentifier("triggerUnscheduledStopButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugTriggerInefficientRide()
                        dismiss()
                    }) {
                        Label("Simulate Inefficient Ride (Scam Alert)", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                    }
                    .accessibilityIdentifier("triggerInefficientRideButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.simulateNormalGPXRide()
                        dismiss()
                    }) {
                        Label("Simulate GPX: Normal Ride", systemImage: "play.circle.fill")
                            .foregroundStyle(.green)
                    }
                    .accessibilityIdentifier("simulateNormalGPXButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.simulateMaliciousGPXDetour()
                        dismiss()
                    }) {
                        Label("Simulate GPX: Malicious Detour", systemImage: "arrow.triangle.turn.up.right.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .accessibilityIdentifier("simulateDetourGPXButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        showDocumentPicker = true
                    }) {
                        Label("Import & Replay Custom GPX File", systemImage: "doc.badge.plus")
                            .foregroundStyle(.cyan)
                    }
                    .accessibilityIdentifier("importCustomGPXButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugTriggerArrival()
                        dismiss()
                    }) {
                        Label("Trigger Arrival Banner", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                    .accessibilityIdentifier("triggerArrivalButton")
                    .disabled(viewModel.currentState != .active)
                    
                    Button(action: {
                        viewModel.debugJumpToEscalation()
                        dismiss()
                    }) {
                        Label("Jump to Escalation State", systemImage: "speaker.wave.3.fill")
                            .foregroundStyle(.red)
                    }
                    .accessibilityIdentifier("jumpEscalationButton")
                    
                    Button(action: {
                        viewModel.debugJumpToSOS()
                        dismiss()
                    }) {
                        Label("Jump to Emergency SOS State", systemImage: "sos")
                            .foregroundStyle(.red)
                    }
                    .accessibilityIdentifier("jumpSOSButton")
                    
                    Button(action: {
                        viewModel.networkMonitor.isConnected.toggle()
                    }) {
                        Label(
                            viewModel.networkMonitor.isConnected ? "Simulate Disconnecting Internet" : "Simulate Reconnecting Internet",
                            systemImage: viewModel.networkMonitor.isConnected ? "wifi.slash" : "wifi"
                        )
                        .foregroundStyle(viewModel.networkMonitor.isConnected ? .red : .green)
                    }
                }
            }
            .navigationTitle("Safety Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        stopTestAlarm()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                requireBiometrics = viewModel.settings.requireBiometricsToEnd
            }
            .sheet(isPresented: $showContactPicker) {
                ContactPickerView { contact in
                    viewModel.contactsManager.addContact(contact)
                }
            }
            .alert("Alert Test", isPresented: $showTestAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(testMessage)
            }
            .sheet(isPresented: $showDocumentPicker) {
                DocumentPickerView { url in
                    viewModel.replayCustomGPX(fileURL: url)
                    dismiss()
                }
            }
        }
    }
    
    private func handleBiometricsToggle(_ newValue: Bool) {
        if !newValue {
            // Turning OFF requireBiometricsToEnd: must authenticate first
            SecurityManager.shared.authenticateUser(reason: "Authenticate to disable Passcode/FaceID security") { success, error in
                if success {
                    requireBiometrics = false
                    viewModel.settings.requireBiometricsToEnd = false
                    viewModel.saveSettings()
                } else {
                    // Keep ON if auth fails or is cancelled
                    requireBiometrics = true
                }
            }
        } else {
            // Turning ON: allow directly
            requireBiometrics = true
            viewModel.settings.requireBiometricsToEnd = true
            viewModel.saveSettings()
        }
    }
    
    private func runTestNotificationAndAlarm() {
        guard !isTestingAlarm else { return }
        isTestingAlarm = true
        
        let soundID = viewModel.settings.selectedSound.systemSoundID
        AudioServicesPlayAlertSound(soundID)
        
        testAlarmTimer?.invalidate()
        testAlarmTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { timer in
            AudioServicesPlayAlertSound(soundID)
        }
        
        viewModel.notificationManager.scheduleTestPushNotification()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            stopTestAlarm()
            testMessage = "Test notification sent! Alarm sound sample completed."
            showTestAlert = true
        }
    }
    
    private func stopTestAlarm() {
        isTestingAlarm = false
        testAlarmTimer?.invalidate()
        testAlarmTimer = nil
    }
}
