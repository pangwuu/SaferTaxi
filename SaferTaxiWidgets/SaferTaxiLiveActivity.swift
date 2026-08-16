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
                // Expanded Leading
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        Image(systemName: statusIconName(context.state.status))
                            .foregroundStyle(statusColor(context.state.status))
                            .font(.title3)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.attributes.destinationName)
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            
                            statusDescription(context.state)
                        }
                    }
                    .padding(.leading, 6)
                }
                
                // Expanded Trailing
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.state.tripEndDate, style: .timer)
                            .monospacedDigit()
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(statusColor(context.state.status))
                        
                        Text("REMAINING")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.trailing, 6)
                }
                
                // Expanded Bottom
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        // Progress Bar (auto-animating based on trip dates)
                        let startDate = context.attributes.tripStartDate
                        let endDate = max(startDate.addingTimeInterval(60), context.state.tripEndDate)
                        ProgressView(timerInterval: startDate...endDate, countsDown: false)
                            .tint(statusColor(context.state.status))
                        
                        // Action Buttons: Option B (Deep links for +5m and SOS)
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
                    .padding(.top, 4)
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
            HStack(alignment: .center) {
                HStack(spacing: 10) {
                    Image(systemName: statusIconName(context.state.status))
                        .foregroundStyle(statusColor(context.state.status))
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        Text(context.attributes.destinationName)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        
                        statusDescription(context.state)
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text(context.state.tripEndDate, style: .timer)
                        .monospacedDigit()
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(statusColor(context.state.status))
                    
                    Text("REMAINING")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            
            // Progress Bar (auto-animating)
            let startDate = context.attributes.tripStartDate
            let endDate = max(startDate.addingTimeInterval(60), context.state.tripEndDate)
            ProgressView(timerInterval: startDate...endDate, countsDown: false)
                .tint(statusColor(context.state.status))
            
            // Deep Link Action Row (Option B)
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
            Image(systemName: "circle.fill")
                .font(.system(size: 6))
                .foregroundStyle(.green)
            Text("On Route")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.green)
            if let eta = state.etaDate {
                Text("· ETA \(formattedTime(eta))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    case .deviation:
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.red)
            Text("Off Route (+\(Int(state.offRouteMeters))m) · SOS in \(state.deviationRemainingSeconds)s")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundStyle(.red)
        }
    case .unscheduledStop:
        HStack(spacing: 4) {
            Image(systemName: "pause.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.orange)
            Text("Unscheduled Stop Detected")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundStyle(.orange)
        }
    case .inefficientRoute:
        HStack(spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.yellow)
            Text("Detour Route Flagged")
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
                .fontWeight(.black)
                .foregroundStyle(.red)
        }
    }
}

private func formattedTime(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.timeStyle = .short
    return formatter.string(from: date)
}
