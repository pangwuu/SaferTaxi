import SwiftUI
import CoreLocation

// MARK: - Isolated Active Trip Top Capsule View

struct ActiveTripTopCapsuleView: View {
    var viewModel: AppViewModel
    var onOpenSettings: () -> Void
    
    var body: some View {
        if let toastMsg = viewModel.routeAdjustedToastMessage {
            // Priority 0: Auto-Reroute Non-Intrusive Pill
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(.cyan)
                    .font(.caption)
                Text(toastMsg)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.primaryText)
                Spacer()
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.cyan.opacity(0.4))
            .transition(.move(edge: .top).combined(with: .opacity))
            
        } else if viewModel.showRouteDeviationAlert {
            // Priority 1: Deviation Alert
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .foregroundStyle(.red)
                        .font(.title2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Route Deviation Detected")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.primaryText)
                        Text("Vehicle off planned route. SOS in \(viewModel.deviationPromptSecondsRemaining)s")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                }
                
                HStack(spacing: 10) {
                    Button(action: {
                        withAnimation {
                            viewModel.acceptDetour()
                        }
                    }) {
                        Text("I'm Okay")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.green)
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        viewModel.manualSOS()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.shield.fill")
                            Text("SOS")
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .clipShape(Capsule())
                    }
                }
            }
            .padding(14)
            .appleGlassCard(cornerRadius: 18, strokeColor: Color.red.opacity(0.5))
            .shadow(color: Color.red.opacity(0.3), radius: 10, x: 0, y: 4)
            
        } else if viewModel.showUnscheduledStopBanner {
            // Priority 2: Unscheduled Stop
            HStack(spacing: 10) {
                Image(systemName: "pause.circle.fill")
                    .foregroundStyle(.orange)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unscheduled Stop Detected")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                    Text("Vehicle stopped for >3 mins")
                        .font(.caption2)
                        .foregroundStyle(Color.secondaryText)
                }
                Spacer()
                Button(action: {
                    withAnimation { viewModel.acknowledgeUnscheduledStop() }
                }) {
                    Text("I'm Okay")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .appleGlassCard(cornerRadius: 16, strokeColor: Color.orange.opacity(0.4))
            
        } else if viewModel.showInefficientRideBanner {
            // Priority 3: Inefficient Route / Long Detour
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Long Detour Detected")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                    Text(viewModel.inefficientRideDetailsText.isEmpty ? "Ride is significantly longer than original route." : viewModel.inefficientRideDetailsText)
                        .font(.caption2)
                        .foregroundStyle(Color.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Button(action: {
                    withAnimation { viewModel.dismissInefficientRideBanner() }
                }) {
                    Text("Dismiss")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.primaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.cardBorder)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .appleGlassCard(cornerRadius: 16, strokeColor: Color.yellow.opacity(0.4))
            
        } else if viewModel.locationManager.currentOffRouteDistance >= viewModel.locationManager.dynamicOffRouteThreshold * 0.6 || viewModel.locationManager.movingAwayStartTime != nil {
            // Priority 4: Off-Route Notice (threshold scales with speed)
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text(viewModel.locationManager.currentOffRouteDistance >= viewModel.locationManager.dynamicOffRouteThreshold * 0.6 ? "Off Planned Route (+\(Int(viewModel.locationManager.currentOffRouteDistance))m) · Monitoring" : "Heading Away from Destination · Monitoring")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.orange)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.orange.opacity(0.3))
            
        } else {
            // Priority 5: Normal Secure Corridor Monitoring
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("ON ROUTE")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.green)
                }
                
                Spacer()
                
                if let destCoord = viewModel.destinationCoordinate,
                   let curLoc = viewModel.locationManager.currentLocation {
                    let distKm = curLoc.distance(from: CLLocation(latitude: destCoord.latitude, longitude: destCoord.longitude)) / 1000.0
                    Text(String(format: "%.1f km left", distKm))
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                }
                
                if let spd = viewModel.locationManager.currentLocation?.speed, spd > 0 {
                    Text(String(format: "· %.0f km/h", spd * 3.6))
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.secondaryText)
                }
                
                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape.fill")
                        .font(.caption)
                        .foregroundStyle(.gray)
                }
                .accessibilityIdentifier("settingsButton")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .appleGlassCard(cornerRadius: 14, strokeColor: Color.green.opacity(0.3))
        }
    }
}
