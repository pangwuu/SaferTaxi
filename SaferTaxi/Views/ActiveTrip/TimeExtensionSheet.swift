import SwiftUI

struct TimeExtensionSheet: View {
    @Environment(\.dismiss) var dismiss
    var viewModel: AppViewModel
    
    @State private var selectedMinutes: Int = 15
    @State private var feedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
    
    let quickPresets = [
        ("Gas / Pit Stop", "fuelpump.fill", 5, Color.orange),
        ("Coffee / Drive-Thru", "cup.and.saucer.fill", 10, Color.brown),
        ("Traffic Congestion", "car.2.fill", 15, Color.blue),
        ("Highway Detour", "map.fill", 30, Color.indigo)
    ]
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                // Header Title
                VStack(spacing: 4) {
                    Text("Extend Ride Timer")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(.primary)
                    Text("Select a quick preset or custom duration to add safety buffer.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 8)
                
                // Contextual Preset Grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(quickPresets, id: \.2) { preset in
                        Button(action: {
                            selectedMinutes = preset.2
                            feedbackGenerator.impactOccurred()
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: preset.1)
                                    .font(.title3)
                                    .foregroundStyle(preset.3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.0)
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundStyle(.primary)
                                    Text("+\(preset.2) Minutes")
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundStyle(preset.3)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(selectedMinutes == preset.2 ? preset.3.opacity(0.18) : Color(uiColor: .secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selectedMinutes == preset.2 ? preset.3 : Color(uiColor: .separator).opacity(0.3), lineWidth: selectedMinutes == preset.2 ? 2 : 1)
                            )
                        }
                    }
                }
                .padding(.horizontal, 4)
                
                Divider()
                    .padding(.vertical, 4)
                
                // Custom Stepper / Wheel Picker
                VStack(spacing: 10) {
                    HStack {
                        Text("Custom Minutes:")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("+\(selectedMinutes) Min")
                            .font(.title3)
                            .fontWeight(.black)
                            .foregroundStyle(.cyan)
                    }
                    
                    Stepper(value: $selectedMinutes, in: 1...180, step: 1) {
                        EmptyView()
                    }
                    .labelsHidden()
                    .scaleEffect(1.1)
                    
                    Slider(value: Binding(
                        get: { Double(selectedMinutes) },
                        set: { selectedMinutes = Int($0) }
                    ), in: 1...120, step: 1) {
                        Text("Minutes")
                    }
                    .tint(.cyan)
                }
                .padding(14)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                
                Spacer()
                
                // Confirm Extension Button
                Button(action: {
                    withAnimation {
                        viewModel.extendTripManually(minutes: selectedMinutes)
                    }
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    dismiss()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.headline)
                        Text("Add \(selectedMinutes) Minutes to Trip")
                            .font(.headline)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Color.cyan)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: Color.cyan.opacity(0.4), radius: 8, x: 0, y: 4)
                }
                .accessibilityIdentifier("confirmCustomTimeButton")
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 20)
            .background(Color(uiColor: .systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}
