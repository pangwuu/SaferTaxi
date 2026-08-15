import SwiftUI
import CoreLocation

struct PermissionsView: View {
    var locationManager: LocationManager
    var notificationManager: NotificationManager
    var onNext: () -> Void
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text("Grant Permissions")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.primaryLabel)
                    
                    Text("SaferTaxi requires location and notification permissions to keep you safe in the background.")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryLabel)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .padding(.top, 36)
                
                Spacer()
                
                // Permission Card 1: Always Location
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.15))
                                .frame(width: 40, height: 40)
                            Image(systemName: "location.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.blue)
                        }
                        
                        Text("Always Location Access")
                            .font(.headline)
                            .foregroundStyle(Color.primaryLabel)
                        Spacer()
                        
                        if isAlwaysLocationGranted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.green)
                        } else {
                            Button(action: {
                                locationManager.requestPermissions()
                            }) {
                                Text(isWhenInUseOnly || isDenied ? "Open Settings" : "Grant Always")
                                    .font(.subheadline)
                                    .fontWeight(.bold)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)
                        }
                    }
                    
                    Text("Select 'Always Allow' location access. SaferTaxi monitors route progress and updates your safety timer in the background even when your screen is locked.")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryLabel)
                    
                    if isWhenInUseOnly || isDenied {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(isDenied ? "Location permission is denied. Tap 'Open Settings' to enable location." : "Set to 'While In Use'. Tap 'Open Settings' and select 'Always' so monitoring continues when app is locked.")
                                .font(.caption)
                                .foregroundStyle(Color.primaryLabel)
                        }
                        .padding(12)
                        .background(Color.orange.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
                .padding(18)
                .appleGlassCard(cornerRadius: 20)
                .padding(.horizontal, 16)
                
                // Permission Card 2: Notifications
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        ZStack {
                            Circle()
                                .fill(Color.orange.opacity(0.15))
                                .frame(width: 40, height: 40)
                            Image(systemName: "bell.badge.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.orange)
                        }
                        
                        Text("Notifications")
                            .font(.headline)
                            .foregroundStyle(Color.primaryLabel)
                        Spacer()
                        
                        if notificationManager.isNotificationAuthorized {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.green)
                        } else {
                            Button("Grant") {
                                notificationManager.requestPermissions { _ in }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .font(.subheadline)
                            .fontWeight(.bold)
                        }
                    }
                    
                    Text("Notifications alert you before your safety timer expires, giving you time to mark yourself safe or extend your ride.")
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryLabel)
                }
                .padding(18)
                .appleGlassCard(cornerRadius: 20)
                .padding(.horizontal, 16)
                
                Spacer()
                
                // Continue Button
                Button(action: onNext) {
                    HStack(spacing: 8) {
                        Text(bothGranted ? "Continue" : "Skip & Continue")
                            .font(.headline)
                            .fontWeight(.bold)
                        Image(systemName: "arrow.right")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(bothGranted ? Color.blue : Color.gray)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .accessibilityIdentifier("permissionsContinueButton")
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }
    
    private var isAlwaysLocationGranted: Bool {
        locationManager.authorizationStatus == .authorizedAlways
    }
    
    private var isWhenInUseOnly: Bool {
        locationManager.authorizationStatus == .authorizedWhenInUse
    }
    
    private var isDenied: Bool {
        locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted
    }
    
    private var bothGranted: Bool {
        isAlwaysLocationGranted && notificationManager.isNotificationAuthorized
    }
}
