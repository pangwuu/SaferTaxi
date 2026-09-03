import SwiftUI
import MapKit

// MARK: - Isolated Active Trip Bottom Drawer View

struct ActiveTripBottomDrawerView: View {
    var viewModel: AppViewModel
    @Binding var alertMessage: String
    @Binding var showAlertError: Bool
    
    var body: some View {
        VStack(spacing: 12) {
            // Header Row: Destination + ETA + Red SOS
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: "car.fill")
                            .foregroundStyle(.cyan)
                            .font(.subheadline)
                        Text(viewModel.destinationName.isEmpty ? "Destination" : viewModel.destinationName)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                            .lineLimit(1)
                    }
                    
                    if let currentETA = viewModel.locationManager.currentETA {
                        Text("ETA \(formattedTime(currentETA))")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.secondaryText)
                    }
                }
                
                Spacer()
                
                // Share Live ETA Button
                Button(action: { viewModel.shareLiveETAWithContacts() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.caption)
                        Text("Share")
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.cyan.opacity(0.15))
                    .clipShape(Capsule())
                }
                .accessibilityIdentifier("shareLiveETAButton")
                
                // Red SOS Button
                Button(action: { viewModel.manualSOS() }) {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.shield.fill")
                            .font(.caption)
                        Text("SOS")
                            .font(.caption)
                            .fontWeight(.black)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.red)
                    .clipShape(Capsule())
                    .shadow(color: Color.red.opacity(0.4), radius: 6, x: 0, y: 2)
                }
                .accessibilityIdentifier("sosNowButton")
            }
            .padding(.horizontal, 16)
            
            Divider()
                .background(Color.adaptiveDivider)
                .padding(.horizontal, 16)
            
            // Countdown & Progress Bar
            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(viewModel.displayTimerString)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.primaryText)
                    
                    Text("REMAINING")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.gray)
                    
                    Spacer()
                    
                    // Quick Extension Pills
                    HStack(spacing: 6) {
                        Button("+5m") {
                            withAnimation { viewModel.extendTripManually(minutes: 5) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        
                        Button("+10m") {
                            withAnimation { viewModel.extendTripManually(minutes: 10) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        .accessibilityIdentifier("extendButton")
                        
                        Button("+15m") {
                            withAnimation { viewModel.extendTripManually(minutes: 15) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                        
                        Button("...") {
                            viewModel.showTimeExtensionSheet = true
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.gray)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.cardBorder)
                        .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 16)
                
                let progressFraction = max(0, min(viewModel.remainingTime / viewModel.totalTripDuration, 1.0))
                ProgressView(value: progressFraction)
                    .tint(.cyan)
                    .padding(.horizontal, 16)
            }
            
            // Undo Toast
            if viewModel.showUndoToast, let lastSeconds = viewModel.lastManualExtensionSeconds {
                HStack(spacing: 8) {
                    let mins = Int(lastSeconds / 60)
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundStyle(.cyan)
                    Text("Added +\(mins)m to safety timer")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.primaryText)
                    Spacer()
                    Button("Undo") {
                        withAnimation { viewModel.undoLastTripExtension() }
                    }
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.cyan.opacity(0.2))
                    .clipShape(Capsule())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.elevatedBackground)
                .cornerRadius(10)
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            
            // Arrival Banner
            if viewModel.showArrivalBanner {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.title3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You've Arrived!")
                            .font(.subheadline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                        Text("Slide below to confirm you are safe.")
                            .font(.caption)
                            .foregroundStyle(Color.secondaryText)
                    }
                    Spacer()
                    
                    Button(action: {
                        viewModel.shareSafeArrivalWithContacts()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.message.fill")
                                .font(.caption)
                            Text("Notify Safe")
                                .font(.caption2)
                                .fontWeight(.bold)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.green)
                        .clipShape(Capsule())
                    }
                    .accessibilityIdentifier("notifyArrivalSafeButton")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.18))
                .cornerRadius(12)
                .padding(.horizontal, 16)
            }
            
            // Safe Slider to end trip
            SafeSlider {
                viewModel.endTrip { success in
                    if !success {
                        alertMessage = "Verification failed. Please try again."
                        showAlertError = true
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .padding(.top, 12)
        .background(
            Color.panelBackground
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28
                    )
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 28,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 28
                    )
                    .stroke(Color.cardBorder, lineWidth: 1)
                )
                .shadow(color: Color.panelShadow, radius: 16, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        )
    }
    
    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
