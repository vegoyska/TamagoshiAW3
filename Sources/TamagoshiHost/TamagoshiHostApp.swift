import SwiftUI

@main
struct TamagoshiHostApp: App {
    init() {
        WatchSyncManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            HostContentView()
        }
    }
}
