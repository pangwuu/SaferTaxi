import SwiftUI

@main
struct SaferTaxiApp: App {
    @State private var viewModel = AppViewModel()
    
    var body: some Scene {
        WindowGroup {
            RootView(viewModel: viewModel)
        }
    }
}
