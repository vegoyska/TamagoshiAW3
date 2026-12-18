import SwiftUI

@main
struct TamagoshiWatchApp: App {
    @StateObject private var viewModel = WatchGameViewModel()

    var body: some Scene {
        WindowGroup {
            NavigationView {
                WatchMainView(viewModel: viewModel)
            }
        }
    }
}
