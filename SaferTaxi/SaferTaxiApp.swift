import SwiftUI

@main
struct SaferTaxiApp: App {
    @State private var viewModel = AppViewModel()
    
    init() {
        LiveActivityManager.shared.cleanupStaleActivities()
    }
    
    var body: some Scene {
        WindowGroup {
            RootView(viewModel: viewModel)
                .onOpenURL { url in
                    handleDeepLink(url)
                }
        }
    }
    
    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "safertaxi" else { return }
        
        switch url.host {
        case "extend":
            // e.g. safertaxi://extend?minutes=5
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let minutesStr = components?.queryItems?.first(where: { $0.name == "minutes" })?.value ?? "5"
            let minutes = Int(minutesStr) ?? 5
            viewModel.extendTripManually(minutes: minutes)
        case "acceptDetour":
            // e.g. safertaxi://acceptDetour
            viewModel.acceptDetour()
        case "sos":
            // e.g. safertaxi://sos
            viewModel.manualSOS()
        default:
            break
        }
    }
}
