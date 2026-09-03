import SwiftUI

struct EscalationView: View {
    var viewModel: AppViewModel
    
    @State private var isFlashState = false
    @State private var flashTimer: Timer?
    @State private var showCustomExtensionSheet = false
    
    var body: some View {
        ZStack {
            (isFlashState ? Color.red.opacity(0.3) : Color(red: 0.1, green: 0.02, blue: 0.02))
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.4), value: isFlashState)
            
            VStack(spacing: 32) {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.red)
                        .shadow(color: .red.opacity(0.6), radius: 12, x: 0, y: 4)
                    
                    Text("Trip Timer Expired")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    
                    Text("Verify your safety status immediately.")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                .padding(.top, 40)
                
                Spacer()
                
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.15), lineWidth: 8)
                        .frame(width: 150, height: 150)
                    
                    Circle()
                        .trim(from: 0, to: CGFloat(viewModel.escalationGraceRemaining) / CGFloat(max(1, viewModel.settings.escalationGraceDurationSeconds)))
                        .stroke(Color.red, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .frame(width: 150, height: 150)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1.0), value: viewModel.escalationGraceRemaining)
                    
                    VStack(spacing: 2) {
                        Text("\(viewModel.escalationGraceRemaining)")
                            .font(.system(size: 52, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text("SECONDS")
                            .font(.caption2)
                            .fontWeight(.black)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                
                Spacer()
                
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Button(action: {
                            viewModel.extendTripFromEscalation(minutes: 5)
                        }) {
                            Text("+5 Min")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        
                        Button(action: {
                            viewModel.extendTripFromEscalation(minutes: 15)
                        }) {
                            Text("+15 Min")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .accessibilityIdentifier("imSafeButton")
                        
                        Button(action: {
                            showCustomExtensionSheet = true
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.caption)
                                Text("Custom")
                                    .font(.subheadline)
                            }
                            .fontWeight(.bold)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .accessibilityIdentifier("customExtensionButton")
                    }
                    
                    Button(action: {
                        viewModel.manualSOS()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "phone.bubble.left.fill")
                                .font(.headline)
                            Text("Escalate to Emergency SOS")
                                .font(.subheadline)
                                .fontWeight(.black)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .appleUltraThinCard(cornerRadius: 14, strokeColor: Color.red.opacity(0.5))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        }
        .sheet(isPresented: $showCustomExtensionSheet) {
            TimeExtensionSheet(viewModel: viewModel)
                .presentationDetents([.fraction(0.62), .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color.appBackground)
        }
        .onAppear {
            startFlashing()
        }
        .onDisappear {
            stopFlashing()
        }
    }
    
    private func startFlashing() {
        flashTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            isFlashState.toggle()
        }
    }
    
    private func stopFlashing() {
        flashTimer?.invalidate()
        flashTimer = nil
    }
}
