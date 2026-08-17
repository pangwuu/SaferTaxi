import ActivityKit
import WidgetKit
import SwiftUI

struct SaferTaxiLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SaferTaxiActivityAttributes.self) { context in
            // MARK: - Lock Screen / Banner Live Activity Presentation
            LockScreenLiveActivityView(context: context)
        } dynamicIsland: { context in
            // MARK: - Dynamic Island Presentation
            DynamicIsland {
                // Expanded Leading: Icon + Destination + Status Subtitle
                DynamicIslandExpandedRegion(.leading) {
                    HStack(alignment: .center, spacing: 8) {
                        Image(systemName: statusIconName(context.state.status))
                            .foregroundStyle(statusColor(context.state.status))
                            .font(.system(size: 18, weight: .bold))
                            .frame(width: 22, height: 22)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.attributes.destinationName)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            
                            statusDescription(context.state)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                    .padding(.leading, 4)
                }
                
                // Expanded Trailing: Countdown Timer directly above REMAINING label
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(context.state.tripEndDate, style: .timer)
                            .monospacedDigit()
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundStyle(statusColor(context.state.status))
                            .frame(width: 70, alignment: .trailing)
                        
                        Text("REMAINING")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .frame(width: 70)
                    .padding(.trailing, 4)
                }
                
                // Expanded Bottom: Progress Bar + Action Buttons
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        // Clean Progress Bar (no timestamp sub-labels)
                        ProgressView(value: min(1.0, max(0.0, context.state.progressFraction)))
                            .progressViewStyle(LinearProgressViewStyle(tint: statusColor(context.state.status)))
                            .frame(height: 4)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Capsule())
                        
                        // Action Buttons (Deep links for +5m and SOS)
                        HStack(spacing: 12) {
                            Link(destination: URL(string: "safertaxi://extend?minutes=5")!) {
                                HStack(spacing: 4) {
                                    Image(systemName: "plus.circle.fill")
                                    Text("+5 min")
                                }
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(.cyan)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color.cyan.opacity(0.18))
                                .clipShape(Capsule())
                            }
                            
                            if context.state.status == .deviation {
                                Link(destination: URL(string: "safertaxi://acceptDetour")!) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark.shield.fill")
                                        Text("I'm Okay")
                                    }
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                                    .background(Color.green)
                                    .clipShape(Capsule())
                                }
                            }
                            
                            Link(destination: URL(string: "safertaxi://sos")!) {
                                HStack(spacing: 4) {
                                    Image(systemName: "exclamationmark.shield.fill")
                                    Text("SOS")
                                }
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(Color.red)
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.top, 2)
                }
            } compactLeading: {
                // MARK: - Compact Leading
                Image(systemName: statusIconName(context.state.status))
                    .foregroundStyle(statusColor(context.state.status))
                    .font(.caption)
            } compactTrailing: {
                // MARK: - Compact Trailing (Native OS countdown)
                Text(context.state.tripEndDate, style: .timer)
                    .monospacedDigit()
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(statusColor(context.state.status))
                    .frame(width: 48)
            } minimal: {
                // MARK: - Minimal Presentation
                Image(systemName: statusIconName(context.state.status))
                    .foregroundStyle(statusColor(context.state.status))
                    .font(.caption2)
            }
        }
    }
}

// MARK: - Lock Screen View

struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<SaferTaxiActivityAttributes>
    
    var body: some View {
        VStack(spacing: 12) {
            // Header: Destination (Leading) & Countdown (Trailing)
            HStack(alignment: .center, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: statusIconName(context.state.status))
                        .foregroundStyle(statusColor(context.state.status))
                        .font(.system(size: 22, weight: .bold))
                        .frame(width: 26, height: 26)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.destinationName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        
                        statusDescription(context.state)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                
                Spacer(minLength: 8)
                
                VStack(alignment: .trailing, spacing: 1) {
                    Text(context.state.tripEndDate, style: .timer)
                        .monospacedDigit()
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(statusColor(context.state.status))
                        .frame(width: 76, alignment: .trailing)
                    
                    Text("REMAINING")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 76, alignment: .trailing)
                }
                .frame(width: 76)
            }
            
            // Clean Progress Bar (no timestamp sub-labels)
            ProgressView(value: min(1.0, max(0.0, context.state.progressFraction)))
                .progressViewStyle(LinearProgressViewStyle(tint: statusColor(context.state.status)))
                .frame(height: 4)
                .background(Color.white.opacity(0.12))
                .clipShape(Capsule())
            
            // Deep Link Action Row
            HStack(spacing: 12) {
                Link(destination: URL(string: "safertaxi://extend?minutes=5")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("+5 min")
                    }
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.cyan)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.cyan.opacity(0.18))
                    .clipShape(Capsule())
                }
                
                if context.state.status == .deviation {
                    Link(destination: URL(string: "safertaxi://acceptDetour")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.shield.fill")
                            Text("I'm Okay")
                        }
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .clipShape(Capsule())
                    }
                }
                
                Link(destination: URL(string: "safertaxi://sos")!) {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.shield.fill")
                        Text("SOS")
                    }
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.red)
                    .clipShape(Capsule())
                }
            }
        }
        .padding(16)
        .background(Color(red: 0.08, green: 0.09, blue: 0.15))
    }
}

// MARK: - Helpers

private func statusIconName(_ status: SaferTaxiActivityAttributes.ContentState.TripStatus) -> String {
    switch status {
    case .onRoute:
        return "car.fill"
    case .deviation, .escalation, .sos:
        return "exclamationmark.shield.fill"
    case .unscheduledStop:
        return "pause.circle.fill"
    case .inefficientRoute:
        return "exclamationmark.triangle.fill"
    case .arrived:
        return "checkmark.circle.fill"
    }
}

private func statusColor(_ status: SaferTaxiActivityAttributes.ContentState.TripStatus) -> Color {
    switch status {
    case .onRoute:
        return .green
    case .deviation, .escalation, .sos:
        return .red
    case .unscheduledStop:
        return .orange
    case .inefficientRoute:
        return .yellow
    case .arrived:
        return .green
    }
}

@ViewBuilder
private func statusDescription(_ state: SaferTaxiActivityAttributes.ContentState) -> some View {
    switch state.status {
    case .onRoute:
        HStack(spacing: 4) {
            Circle()
                .fill(Color.green)
                .frame(width: 6, height: 6)
            if let eta = state.etaDate {
                Text("On Route · ETA \(formattedTime(eta))")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.green)
            } else {
                Text("On Route")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.green)
            }
        }
    case .deviation:
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.red)
            Text("Off Route · SOS in \(state.deviationRemainingSeconds)s")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(.red)
        }
    case .unscheduledStop:
        HStack(spacing: 4) {
            Image(systemName: "pause.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.orange)
            Text("Stopped >3m · Check In")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.orange)
        }
    case .inefficientRoute:
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.yellow)
            Text("Detour Flagged · +30% Time")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.yellow)
        }
    case .arrived:
        HStack(spacing: 4) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.green)
            Text("Arrived at Destination")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(.green)
        }
    case .escalation, .sos:
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 8))
                .foregroundStyle(.red)
            Text("EMERGENCY SOS ACTIVE")
                .font(.caption2)
                .fontWeight(.heavy)
                .foregroundStyle(.red)
        }
    }
}

private func formattedTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeStyle = .short
    return formatter.string(from: date)
}
