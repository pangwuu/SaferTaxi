import SwiftUI

struct SafeSlider: View {
    var onSwipeSuccess: () -> Void
    
    @State private var dragOffset: CGFloat = 0
    private let trackWidth: CGFloat = 300
    private let handleSize: CGFloat = 56
    private let trackHeight: CGFloat = 64
    private let handlePadding: CGFloat = 4
    
    private var maxDragOffset: CGFloat {
        trackWidth - handleSize - (handlePadding * 2)
    }
    
    private var progress: CGFloat {
        guard maxDragOffset > 0 else { return 0 }
        return dragOffset / maxDragOffset
    }
    
    var body: some View {
        ZStack(alignment: .leading) {
            // Opaque Track background (100% solid, no map bleed)
            Capsule()
                .fill(Color.panelBackground)
                .frame(width: trackWidth, height: trackHeight)
                .overlay(
                    Capsule()
                        .stroke(Color.green, lineWidth: 2)
                )
                .shadow(color: .black.opacity(0.5), radius: 8, x: 0, y: 4)
            
            // Progressive fill that covers text
            Capsule()
                .fill(Color.green.opacity(0.4))
                .frame(width: handleSize + dragOffset + handlePadding, height: trackHeight)
            
            // Label text — high-contrast green, fades as handle covers it
            Text("Slide to Confirm Safe")
                .font(.subheadline)
                .fontWeight(.black)
                .foregroundStyle(Color.green.opacity(max(0, 1.0 - progress * 1.5)))
                .frame(width: trackWidth)
                .multilineTextAlignment(.center)
            
            // Handle
            Circle()
                .fill(Color.green)
                .frame(width: handleSize, height: handleSize)
                .overlay(
                    Image(systemName: progress > 0.85 ? "checkmark" : "chevron.right.2")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                )
                .shadow(color: .green.opacity(0.3), radius: 6, x: 0, y: 2)
                .padding(.leading, handlePadding)
                .offset(x: dragOffset)
                .gesture(
                    DragGesture()
                        .onChanged { gesture in
                            let newX = max(0, min(gesture.translation.width, maxDragOffset))
                            dragOffset = newX
                        }
                        .onEnded { _ in
                            if dragOffset > maxDragOffset * 0.85 {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    dragOffset = maxDragOffset
                                }
                                onSwipeSuccess()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                        dragOffset = 0
                                    }
                                }
                            } else {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
        }
        .frame(width: trackWidth, height: trackHeight)
    }
}

struct ActiveDashboardView: View {
    var viewModel: AppViewModel
    
    @State private var showSettings = false
    @State private var showAlertError = false
    @State private var alertMessage = ""
    
    var body: some View {
        ZStack {
            Color.appBackground
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                HStack(spacing: 12) {
                    Button(action: { showSettings = true }) {
                        Image(systemName: "gearshape.fill")
                            .font(.title2)
                            .foregroundStyle(.gray)
                            .padding(12)
                            .background(Color.cardBorder)
                            .clipShape(Circle())
                    }
                    .accessibilityIdentifier("settingsButton")
                    
                    Button(action: {
                        withAnimation {
                            viewModel.isDashboardMinimized = true
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "map.fill")
                            Text("View Map")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.cyan.opacity(0.15))
                        .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Button(action: { viewModel.manualSOS() }) {
                        Text("SOS Now")
                            .font(.subheadline)
                            .fontWeight(.black)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Color.red)
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                
                if !viewModel.showRouteDeviationAlert && (viewModel.locationManager.currentOffRouteDistance >= 300 || viewModel.locationManager.movingAwayStartTime != nil) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Text(viewModel.locationManager.currentOffRouteDistance >= 300 ? "Off Planned Route (+\(Int(viewModel.locationManager.currentOffRouteDistance))m)" : "Heading Away from Destination")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.orange)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(Capsule())
                }
                
                if viewModel.showRouteDeviationAlert {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .foregroundStyle(.orange)
                                .font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Route Deviation Detected")
                                    .font(.headline)
                                    .fontWeight(.bold)
                                    .foregroundStyle(Color.primaryText)
                                Text("Vehicle has departed expected route. Auto-escalating in \(viewModel.deviationPromptSecondsRemaining)s")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.orange)
                            }
                        }
                        
                        HStack(spacing: 10) {
                            Button(action: {
                                withAnimation {
                                    viewModel.acceptDetour()
                                }
                            }) {
                                Text("I'm Okay (Accept Detour)")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.green)
                                    .clipShape(Capsule())
                            }
                            
                            Spacer()
                            
                            Button(action: {
                                viewModel.manualSOS()
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "sos")
                                    Text("Emergency SOS")
                                }
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.red)
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.18))
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.orange.opacity(0.4), lineWidth: 1.5)
                    )
                    .padding(.horizontal, 20)
                }
                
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
                            Text("It looks like you've reached your destination. Slide below to confirm safe.")
                                .font(.caption)
                                .foregroundStyle(Color.secondaryText)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.green.opacity(0.18))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.green.opacity(0.4), lineWidth: 1)
                    )
                    .padding(.horizontal, 20)
                }
                
                if viewModel.showUnscheduledStopBanner {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "pause.circle.fill")
                            .foregroundStyle(.orange)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Unscheduled Stop Detected")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(Color.primaryText)
                            Text("Vehicle has been stopped for >3 minutes. Tap 'I'm Okay' to dismiss.")
                                .font(.caption)
                                .foregroundStyle(Color.secondaryText)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button(action: {
                            withAnimation {
                                viewModel.showUnscheduledStopBanner = false
                            }
                        }) {
                            Text("I'm Okay")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(.black)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.green)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appleGlassCard(cornerRadius: 16, strokeColor: Color.orange.opacity(0.4))
                    .padding(.horizontal, 20)
                }
                
                if viewModel.showInefficientRideBanner {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Inefficient Route / Fare Scam Alert")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(Color.primaryText)
                            Text(viewModel.inefficientRideDetailsText.isEmpty ? "Driver is taking an excessively long route vs optimal." : viewModel.inefficientRideDetailsText)
                                .font(.caption)
                                .foregroundStyle(Color.secondaryText)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Button(action: {
                            withAnimation {
                                viewModel.showInefficientRideBanner = false
                            }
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .appleGlassCard(cornerRadius: 16, strokeColor: Color.yellow.opacity(0.4))
                    .padding(.horizontal, 20)
                }
                
                if !viewModel.networkMonitor.isConnected {
                    HStack(spacing: 8) {
                        Image(systemName: "wifi.slash")
                            .foregroundStyle(.red)
                        Text("No Internet Connection. Traffic delay monitoring paused.")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.25))
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                }
                
                let status = viewModel.locationManager.authorizationStatus
                if status == .denied || status == .restricted {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Text("Location Access Denied. Emergency background tracking is DISABLED. Enable in iOS Settings.")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.25))
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                } else if status == .authorizedWhenInUse {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.orange)
                        Text("Location set to 'While In Use'. Please don't close the app — check it periodically or set to 'Always' in Settings.")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.25))
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                } else if status == .notDetermined {
                    HStack(spacing: 8) {
                        Image(systemName: "questionmark.circle.fill")
                            .foregroundStyle(.orange)
                        Text("Location set to 'Ask Next Time'. Please don't close the app — check it periodically or set to 'Always' in Settings.")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.25))
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                } else if viewModel.locationManager.currentLocation == nil {
                    HStack(spacing: 8) {
                        Image(systemName: "location.slash")
                            .foregroundStyle(.yellow)
                        Text("Waiting for GPS location fix...")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.yellow.opacity(0.2))
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                }
                
                Spacer()
                
                ZStack {
                    let progressFraction = max(0, min(viewModel.remainingTime / viewModel.totalTripDuration, 1.0))
                    
                    Circle()
                        .stroke(Color.white.opacity(0.03), lineWidth: 16)
                        .frame(width: 240, height: 240)
                    
                    Circle()
                        .trim(from: 0.0, to: progressFraction)
                        .stroke(
                            Color.cyan,
                            style: StrokeStyle(lineWidth: 16, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 240, height: 240)
                        .animation(.linear(duration: 1.0), value: viewModel.remainingTime)
                    
                    VStack(spacing: 8) {
                        Text(viewModel.displayTimerString)
                            .font(.system(size: 42, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.primaryText)
                        
                        Text("Remaining")
                            .font(.caption)
                            .foregroundStyle(.gray)
                            .textCase(.uppercase)
                    }
                }
                
                // Quick +X Minutes Manual Extension Bar
                VStack(spacing: 6) {
                    Text("ADD TIME")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.gray)
                    
                    HStack(spacing: 8) {
                        Button("+ 5 min") {
                            withAnimation { viewModel.extendTripManually(minutes: 5) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .buttonStyle(.borderedProminent)
                        .tint(Color.blue.opacity(0.4))
                        
                        Button("+ 10 min") {
                            withAnimation { viewModel.extendTripManually(minutes: 10) }
                        }
                        .accessibilityIdentifier("extendButton")
                        .font(.caption)
                        .fontWeight(.bold)
                        .buttonStyle(.borderedProminent)
                        .tint(Color.blue.opacity(0.4))
                        
                        Button("+ 15 min") {
                            withAnimation { viewModel.extendTripManually(minutes: 15) }
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .buttonStyle(.borderedProminent)
                        .tint(Color.blue.opacity(0.4))
                        
                        Button("+ Custom...") {
                            viewModel.showTimeExtensionSheet = true
                        }
                        .font(.caption)
                        .fontWeight(.bold)
                        .buttonStyle(.borderedProminent)
                        .tint(Color.cyan.opacity(0.6))
                    }
                }
                .padding(.top, 4)
                
                // Undo Toast Banner
                if viewModel.showUndoToast, let lastSeconds = viewModel.lastManualExtensionSeconds {
                    HStack(spacing: 10) {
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
                    .padding(.vertical, 8)
                    .background(Color.elevatedBackground)
                    .cornerRadius(10)
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                
                Spacer()
                
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "car.fill")
                            .foregroundStyle(.cyan)
                        Text(viewModel.destinationName)
                            .font(.headline)
                            .foregroundStyle(Color.primaryText)
                            .lineLimit(1)
                    }
                    
                    if let currentETA = viewModel.locationManager.currentETA {
                        let isDelayed = viewModel.locationManager.initialETA != nil && currentETA > viewModel.locationManager.initialETA!
                        
                        HStack {
                            Text("Estimated Arrival:")
                                .font(.subheadline)
                                .foregroundStyle(.gray)
                            Text(formattedTime(currentETA))
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(isDelayed ? .orange : .green)
                        }
                        
                        if isDelayed {
                            HStack(spacing: 4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                                Text("ETA delayed by traffic. Timer extended.")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.orange)
                            }
                            .padding(.top, 2)
                        }
                    }
                }
                .padding(20)
                .background(Color.panelBackground)
                .cornerRadius(20)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.cardBorder, lineWidth: 1)
                )
                .padding(.horizontal, 24)
                
                Spacer()
                
                SafeSlider {
                    viewModel.endTrip { success in
                        if !success {
                            alertMessage = "Verification failed. Please try again."
                            showAlertError = true
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(viewModel: viewModel)
        }
        .sheet(isPresented: Bindable(viewModel).showTimeExtensionSheet) {
            TimeExtensionSheet(viewModel: viewModel)
                .presentationDetents([.medium, .large])
        }
        .alert("Authentication Error", isPresented: $showAlertError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
    }
    
    private func formattedTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
