import SwiftUI

struct SplashView: View {
    var onNext: () -> Void
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 28) {
                Spacer()
                
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.12))
                        .frame(width: 130, height: 130)
                    
                    Circle()
                        .stroke(Color.blue.opacity(0.3), lineWidth: 2)
                        .frame(width: 110, height: 110)
                    
                    Image(systemName: "shield.righthalf.filled")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 48, height: 48)
                        .foregroundStyle(.blue)
                }
                
                VStack(spacing: 10) {
                    Text("SaferTaxi")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.primaryLabel)
                    
                    Text("Your Silent Safety Guardian on Every Ride")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.secondaryLabel)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                
                Spacer()
                
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top, spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.12))
                                .frame(width: 38, height: 38)
                            Image(systemName: "lock.shield.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("100% On-Device Privacy")
                                .font(.headline)
                                .foregroundStyle(Color.primaryLabel)
                            Text("Your trip routes, live locations, and emergency contacts are processed entirely on your iPhone and never uploaded to remote servers.")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondaryLabel)
                                .lineSpacing(3)
                        }
                    }
                    
                    HStack(alignment: .top, spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.orange.opacity(0.12))
                                .frame(width: 38, height: 38)
                            Image(systemName: "bell.badge.fill")
                                .font(.title3)
                                .foregroundStyle(.orange)
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Automatic Traffic & Emergency Alerts")
                                .font(.headline)
                                .foregroundStyle(Color.primaryLabel)
                            Text("Calculates arrival ETAs in real-time, extends timers automatically for traffic delays, and alerts emergency contacts with live location links if you don't check in.")
                                .font(.subheadline)
                                .foregroundStyle(Color.secondaryLabel)
                                .lineSpacing(3)
                        }
                    }
                }
                .padding(20)
                .appleGlassCard(cornerRadius: 24)
                .padding(.horizontal, 16)
                
                Spacer()
                
                Button(action: onNext) {
                    HStack(spacing: 8) {
                        Text("Begin Setup")
                            .font(.headline)
                            .fontWeight(.bold)
                        Image(systemName: "arrow.right")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .accessibilityIdentifier("beginSetupButton")
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }
}
