import SwiftUI

struct TimeExtensionSheet: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    
    @State private var selectedMinutes: Int = 15
    @State private var feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    
    let quickPresets: [(String, String, Int, Color)] = [
        ("Petrol", "fuelpump.fill", 5, Color.orange),
        ("Coffee", "cup.and.saucer.fill", 10, Color.brown),
        ("Traffic Delay", "car.2.fill", 15, Color.cyan),
        ("Highway Detour", "map.fill", 30, Color.indigo)
    ]
    
    var body: some View {
        VStack(spacing: 20) {
            // Header Title (Generous top padding to clear the sheet grabber handle)
            VStack(spacing: 6) {
                Text("Extend Ride Timer")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.primaryText)
                
                Text("Add safety buffer for traffic, rest stops, or detours.")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 24)
            
            // Contextual Reason Preset Grid
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(quickPresets, id: \.2) { preset in
                    let isSelected = selectedMinutes == preset.2
                    Button(action: {
                        selectedMinutes = preset.2
                        feedbackGenerator.impactOccurred()
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: preset.1)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(preset.3)
                                .frame(width: 28, height: 28)
                                .background(preset.3.opacity(0.15))
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.0)
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(Color.primaryText)
                                    .lineLimit(1)
                                
                                Text("+\(preset.2) Minutes")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(preset.3)
                            }
                            Spacer()
                        }
                        .padding(12)
                        .background(isSelected ? preset.3.opacity(0.14) : Color.panelBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? preset.3 : Color.cardBorder, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Custom Minutes Card
            VStack(spacing: 14) {
                HStack {
                    Label("Custom Duration", systemImage: "slider.horizontal.3")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                    
                    Spacer()
                    
                    Text("+\(selectedMinutes) Min")
                        .font(.title3)
                        .fontWeight(.heavy)
                        .foregroundStyle(Color.cyan)
                        .monospacedDigit()
                }
                
                // Tactile Step Slider (Clean single-track without double bar artifacts)
                HStack(spacing: 12) {
                    Button(action: {
                        if selectedMinutes > 5 {
                            selectedMinutes = max(1, selectedMinutes - 5)
                            feedbackGenerator.impactOccurred()
                        }
                    }) {
                        Image(systemName: "minus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.primaryText)
                            .frame(width: 32, height: 32)
                            .background(Color.elevatedBackground)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    
                    Slider(value: Binding(
                        get: { Double(selectedMinutes) },
                        set: { selectedMinutes = Int($0) }
                    ), in: 1...60, step: 1)
                    .tint(.cyan)
                    
                    Button(action: {
                        if selectedMinutes < 60 {
                            selectedMinutes = min(60, selectedMinutes + 5)
                            feedbackGenerator.impactOccurred()
                        }
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.primaryText)
                            .frame(width: 32, height: 32)
                            .background(Color.elevatedBackground)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(Color.panelBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.cardBorder, lineWidth: 1)
            )
            
            Spacer()
            
            // Confirm Extension Button (Sleek Gradient Pill)
            Button(action: {
                withAnimation {
                    if viewModel.currentState == .escalation {
                        viewModel.extendTripFromEscalation(minutes: selectedMinutes)
                    } else {
                        viewModel.extendTripManually(minutes: selectedMinutes)
                    }
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                dismiss()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Text("Add \(selectedMinutes) Minutes to Trip")
                        .font(.headline)
                        .fontWeight(.bold)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.0, green: 0.58, blue: 0.92),
                            Color(red: 0.0, green: 0.76, blue: 0.88)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: Color.cyan.opacity(0.35), radius: 10, x: 0, y: 5)
            }
            .accessibilityIdentifier("confirmCustomTimeButton")
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 20)
        .background(Color.appBackground)
    }
}
