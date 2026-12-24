import SwiftUI

@main
struct TamagoshiWatchApp: App {
    @StateObject private var viewModel = WatchGameViewModel()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            TestCanvas { WatchMainView(viewModel: viewModel) }
            #else
            WatchMainView(viewModel: viewModel)
            #endif
        }
    }
}

#if DEBUG
/// UI tests set TAMA_CANVAS=136x170 to lay the app out on the 38 mm Series 3 screen,
/// because Apple's current simulators no longer include that watch.
private struct TestCanvas<Content: View>: View {
    @ViewBuilder let content: () -> Content

    private var size: CGSize? {
        let parts = (ProcessInfo.processInfo.environment["TAMA_CANVAS"] ?? "").split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }

    var body: some View {
        if let size = size {
            ZStack {
                Color.gray
                content()
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }
            .edgesIgnoringSafeArea(.all)
            .navigationBarHidden(true)
        } else {
            content()
        }
    }
}
#endif
