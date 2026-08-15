import SwiftUI

enum OnboardingStep {
    case splash
    case permissions
    case contacts
}

struct RootView: View {
    @Bindable var viewModel: AppViewModel
    @State private var onboardingStep: OnboardingStep = .splash
    
    var body: some View {
        ZStack {
            switch viewModel.currentState {
            case .onboarding:
                switch onboardingStep {
                case .splash:
                    SplashView {
                        withAnimation {
                            onboardingStep = .permissions
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
                    
                case .permissions:
                    PermissionsView(
                        locationManager: viewModel.locationManager,
                        notificationManager: viewModel.notificationManager
                    ) {
                        withAnimation {
                            onboardingStep = .contacts
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
                    
                case .contacts:
                    ContactsSetupView(contactsManager: viewModel.contactsManager) {
                        withAnimation {
                            viewModel.completeOnboarding()
                        }
                    }
                    .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)))
                }
                
            case .idle:
                HomeMapView(viewModel: viewModel)
                    .transition(.opacity)
                
            case .active:
                if viewModel.isDashboardMinimized {
                    HomeMapView(viewModel: viewModel)
                        .transition(.opacity)
                } else {
                    ActiveDashboardView(viewModel: viewModel)
                        .transition(.opacity)
                }
                
            case .escalation:
                EscalationView(viewModel: viewModel)
                    .transition(.opacity)
                
            case .sos:
                SOSView(viewModel: viewModel)
                    .transition(.opacity)
            }
        }
        .sheet(isPresented: $viewModel.showSMSComposer, onDismiss: {
            viewModel.performTripCleanup()
        }) {
            if SMSComposerView.canSendText {
                SMSComposerView(
                    recipients: viewModel.smsRecipients,
                    body: viewModel.smsBody
                ) { _ in
                    viewModel.performTripCleanup()
                }
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "message.badge.filled.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(.green)
                    
                    Text("SMS Composer Simulated")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(Color.primaryText)
                    
                    Text("This device cannot send SMS (e.g., iOS Simulator). Here is the payload drafted for your emergency:")
                        .font(.subheadline)
                        .foregroundStyle(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        Text("RECIPIENTS:")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.cyan)
                        Text(viewModel.smsRecipients.joined(separator: ", "))
                            .font(.subheadline)
                            .foregroundStyle(Color.primaryText)
                        
                        Divider()
                            .background(Color.adaptiveDivider)
                        
                        Text("MESSAGE:")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(.cyan)
                        Text(viewModel.smsBody)
                            .font(.subheadline)
                            .foregroundStyle(Color.primaryText)
                            .padding(.vertical, 4)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.panelBackground)
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.cardBorder, lineWidth: 1)
                    )
                    .padding(.horizontal, 24)
                    
                    Button("Dismiss & Reset") {
                        viewModel.showSMSComposer = false
                        viewModel.performTripCleanup()
                    }
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Color.green)
                    .clipShape(Capsule())
                    .padding(.horizontal, 24)
                    .padding(.top, 10)
                }
                .padding(.vertical, 30)
                .presentationDetents([.medium])
            }
        }
    }
}
