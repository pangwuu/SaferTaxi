import SwiftUI
import CoreLocation

struct SOSView: View {
    var viewModel: AppViewModel
    
    @State private var isCopied = false
    @State private var showDisarmOptions = false
    @State private var showNoContactsAlert = false
    
    private var locationScriptText: String {
        let dest = viewModel.destinationName.isEmpty ? "my destination" : viewModel.destinationName
        if !viewModel.currentStreetAddress.isEmpty {
            return "I need emergency assistance. I am in a vehicle near \(viewModel.currentStreetAddress), traveling towards \(dest)."
        } else if let coord = viewModel.locationManager.currentLocation?.coordinate {
            let coordString = String(format: "%.4f, %.4f", coord.latitude, coord.longitude)
            return "I need emergency assistance. I am in a vehicle near GPS \(coordString), traveling towards \(dest)."
        } else {
            return "I need emergency assistance. I am riding in a vehicle traveling towards \(dest)."
        }
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Ambient Red Emergency Glow
            RadialGradient(
                colors: [Color.red.opacity(0.35), Color.black],
                center: .top,
                startRadius: 20,
                endRadius: 450
            )
            .ignoresSafeArea()
            
            VStack(spacing: 20) {
                // Apple-Style Emergency Header
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.shield.fill")
                            .font(.title2)
                            .foregroundStyle(.red)
                        Text("Emergency SOS")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    Text("Emergency protocols active. Read script below if calling emergency dispatchers.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .padding(.top, 16)
                
                // 1. Spoken Location Script Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: "text.bubble.fill")
                                .font(.caption)
                                .foregroundStyle(.cyan)
                            Text("SPOKEN DISPATCH SCRIPT")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(.cyan)
                        }
                        
                        Spacer()
                        
                        Button(action: {
                            UIPasteboard.general.string = locationScriptText
                            isCopied = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { isCopied = false }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                                Text(isCopied ? "Copied" : "Copy")
                            }
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.18))
                            .clipShape(Capsule())
                        }
                    }
                    
                    Text(locationScriptText)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                        .lineSpacing(4)
                        .padding(14)
                        .background(Color.black.opacity(0.45))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                }
                .padding(16)
                .appleUltraThinCard(cornerRadius: 20, strokeColor: Color.red.opacity(0.3))
                .padding(.horizontal, 16)
                
                // 2. Direct Emergency Call Button
                Button(action: {
                    viewModel.callEmergencyServices()
                }) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 44, height: 44)
                            Image(systemName: "phone.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Call \(viewModel.localEmergencyNumber) Emergency")
                                .font(.system(.headline, design: .rounded, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Direct deep-link to local \(viewModel.localEmergencyNumber) dispatchers")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    .padding(14)
                    .background(
                        LinearGradient(
                            colors: [Color.red, Color(red: 0.75, green: 0.0, blue: 0.0)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.red.opacity(0.5), radius: 10, x: 0, y: 4)
                }
                .accessibilityIdentifier("call911Button")
                .padding(.horizontal, 16)
                
                // 3. Broadcast SMS Button
                let hasContacts = !viewModel.contactsManager.savedContacts.isEmpty
                Button(action: {
                    if hasContacts {
                        viewModel.sendEmergencySMS()
                    } else {
                        showNoContactsAlert = true
                    }
                }) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(hasContacts ? Color.cyan.opacity(0.2) : Color.orange.opacity(0.2))
                                .frame(width: 38, height: 38)
                            Image(systemName: hasContacts ? "message.fill" : "person.crop.circle.badge.exclamationmark")
                                .font(.subheadline)
                                .foregroundStyle(hasContacts ? .cyan : .orange)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Broadcast SMS to Contacts")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                            Text(hasContacts ? "Send GPS link to emergency contacts" : "No contacts added · Tap to learn more")
                                .font(.caption2)
                                .foregroundStyle(hasContacts ? .white.opacity(0.7) : .orange.opacity(0.9))
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                    .padding(12)
                    .appleUltraThinCard(
                        cornerRadius: 16,
                        strokeColor: hasContacts ? Color.cyan.opacity(0.3) : Color.orange.opacity(0.5)
                    )
                }
                .accessibilityIdentifier("broadcastSMSButton")
                .padding(.horizontal, 16)
                
                // 4. Siren & Strobe Controls
                HStack(spacing: 12) {
                    Button(action: {
                        viewModel.toggleSiren()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: viewModel.isSirenActive ? "speaker.wave.3.fill" : "speaker.slash.fill")
                                .font(.headline)
                                .foregroundStyle(viewModel.isSirenActive ? .orange : .white.opacity(0.7))
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("100dB Siren")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.white)
                                Text(viewModel.isSirenActive ? "Active" : "Off")
                                    .font(.caption2)
                                    .foregroundStyle(viewModel.isSirenActive ? .orange : .white.opacity(0.5))
                            }
                            Spacer()
                        }
                        .padding(12)
                        .appleUltraThinCard(
                            cornerRadius: 16,
                            strokeColor: viewModel.isSirenActive ? Color.orange.opacity(0.6) : Color.white.opacity(0.12)
                        )
                    }
                    .accessibilityIdentifier("sirenToggleButton")
                    
                    Button(action: {
                        viewModel.toggleStrobe()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: viewModel.isStrobeActive ? "bolt.fill" : "bolt.slash.fill")
                                .font(.headline)
                                .foregroundStyle(viewModel.isStrobeActive ? .blue : .white.opacity(0.7))
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("LED Strobe")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.white)
                                Text(viewModel.isStrobeActive ? "Active" : "Off")
                                    .font(.caption2)
                                    .foregroundStyle(viewModel.isStrobeActive ? .blue : .white.opacity(0.5))
                            }
                            Spacer()
                        }
                        .padding(12)
                        .appleUltraThinCard(
                            cornerRadius: 16,
                            strokeColor: viewModel.isStrobeActive ? Color.blue.opacity(0.6) : Color.white.opacity(0.12)
                        )
                    }
                    .accessibilityIdentifier("strobeToggleButton")
                }
                .padding(.horizontal, 16)
                
                Spacer()
                
                // 5. Disarm Emergency Button
                Button(action: {
                    showDisarmOptions = true
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.subheadline)
                            .foregroundStyle(.green)
                        Text("I'm Safe — Disarm Emergency")
                            .font(.subheadline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity)
                    .appleUltraThinCard(cornerRadius: 16, strokeColor: Color.white.opacity(0.2))
                }
                .accessibilityIdentifier("disarmSOSButton")
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
        .confirmationDialog(
            "Emergency Disarmed",
            isPresented: $showDisarmOptions,
            titleVisibility: .visible
        ) {
            Button("Cancel & Return to Trip (Accidental Tap)") {
                withAnimation {
                    viewModel.disarmSOSToPreviousState()
                }
            }
            
            Button("Resume Trip Monitoring (+15 Min)") {
                withAnimation {
                    viewModel.disarmSOSAndResumeTrip(additionalMinutes: 15)
                }
            }
            
            Button("End Trip & Return to Home", role: .destructive) {
                withAnimation {
                    viewModel.disarmSOSAndEndTrip()
                }
            }
            
            Button("Dismiss", role: .cancel) { }
        } message: {
            Text("You are marking yourself safe. Choose whether to resume ride tracking or end your trip.")
        }
        .alert("No Emergency Contacts", isPresented: $showNoContactsAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("You have not configured any emergency contacts. Please use the Call Emergency button to contact emergency dispatchers directly.")
        }
    }
}
