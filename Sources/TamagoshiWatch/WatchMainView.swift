import SwiftUI
import ObjectiveC.runtime

/// Safely hides the system digital clock in the top-right corner on watchOS 8
/// for private sideloaded builds using runtime selector checks (no-op if unavailable).
private enum WatchStatusBarHider {
    static func hideSystemClock() {
        guard let appClass = NSClassFromString("PUICApplication") as? NSObject.Type else {
            return
        }
        let sharedSel = NSSelectorFromString("sharedPUICApplication")
        guard appClass.responds(to: sharedSel),
              let app = appClass.perform(sharedSel)?.takeUnretainedValue() as? NSObject else {
            return
        }

        let hideTimeSel = NSSelectorFromString("_setStatusBarTimeHidden:animated:completion:")
        if app.responds(to: hideTimeSel),
           let imp = class_getMethodImplementation(type(of: app), hideTimeSel) {
            typealias HideTimeFn = @convention(c) (AnyObject, Selector, ObjCBool, ObjCBool, AnyObject?) -> Void
            let fn = unsafeBitCast(imp, to: HideTimeFn.self)
            fn(app, hideTimeSel, ObjCBool(true), ObjCBool(false), nil)
        }
    }
}

/// Full-screen landscape Tamagotchi console for Apple Watch Series 3.
/// - Navigation & action confirmation: rotate Digital Crown to an icon and hold 1.2s for Auto-OK (zero touch needed!).
/// - Touch screen: reserved strictly for petting / interacting with the creature itself (and long-press for instant Voice AI).
/// - System clock hidden via WatchStatusBarHider on watchOS 8.
struct WatchMainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var crownValue: Double = 0.0
    @State private var dwellProgress: Double = 0.0 // 0.0 ... 1.0
    @State private var lastDwellAction: WatchCarouselAction = .pet

    private let animTimer = Timer.publish(every: 0.65, on: .main, in: .common).autoconnect()
    private let dwellTimer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()

    private var selectedAction: WatchCarouselAction {
        let count = WatchCarouselAction.allCases.count
        let idx = Int(crownValue.rounded()) % count
        let normalized = idx < 0 ? (idx + count) : idx
        return WatchCarouselAction(rawValue: normalized) ?? .pet
    }

    private var anySheetPresented: Bool {
        return viewModel.showChatSheet || viewModel.showMiniGameSheet || viewModel.showSettingsSheet
    }

    var body: some View {
        GeometryReader { geo in
            let orient = viewModel.aiConfig.orientationMode
            let contentW = orient.isLandscape ? geo.size.height : geo.size.width
            let contentH = orient.isLandscape ? geo.size.width : geo.size.height

            ZStack {
                Color(red: 0.03, green: 0.08, blue: 0.06)
                    .edgesIgnoringSafeArea(.all)

                consoleBody(width: contentW, height: contentH)
                    .frame(width: contentW, height: contentH)
                    .rotationEffect(.degrees(orient.degrees))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture {
                if viewModel.petState.isHibernating {
                    viewModel.applyPetAction(.revive)
                } else if viewModel.aiConfig.crownAutoConfirm {
                    // Touch screen is strictly for interacting/petting the creature!
                    viewModel.tapPet()
                } else {
                    viewModel.triggerCarouselAction(selectedAction)
                }
            }
            .onLongPressGesture(minimumDuration: 0.55) {
                viewModel.playHaptic("directionUp")
                viewModel.showChatSheet = true
            }
        }
        .edgesIgnoringSafeArea(.all)
        .navigationBarHidden(true)
        .focusable(true)
        .digitalCrownRotation(
            $crownValue,
            from: 0.0,
            through: Double(WatchCarouselAction.allCases.count - 1),
            by: 1.0,
            sensitivity: .low,
            isContinuous: true,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            WatchStatusBarHider.hideSystemClock()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                WatchStatusBarHider.hideSystemClock()
            }
        }
        .onChange(of: selectedAction) { newAction in
            lastDwellAction = newAction
            dwellProgress = 0.0
        }
        .onReceive(animTimer) { _ in
            viewModel.tickAnimationAndTime()
            WatchStatusBarHider.hideSystemClock()
        }
        .onReceive(dwellTimer) { _ in
            stepCrownAutoConfirm()
        }
        .sheet(isPresented: $viewModel.showChatSheet, onDismiss: {
            WatchStatusBarHider.hideSystemClock()
        }) {
            WatchChatView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showMiniGameSheet, onDismiss: {
            WatchStatusBarHider.hideSystemClock()
        }) {
            WatchMiniGameView(onFinish: { score in
                viewModel.finishMiniGame(score: score)
            })
        }
        .sheet(isPresented: $viewModel.showSettingsSheet, onDismiss: {
            WatchStatusBarHider.hideSystemClock()
        }) {
            WatchSettingsView(viewModel: viewModel)
        }
    }

    private func stepCrownAutoConfirm() {
        guard viewModel.aiConfig.crownAutoConfirm,
              !anySheetPresented,
              !viewModel.petState.isHibernating else {
            dwellProgress = 0.0
            return
        }

        let current = selectedAction
        // Resting position (.pet) never auto-fires — touch screen to pet the creature!
        if current == .pet {
            dwellProgress = 0.0
            return
        }

        if current != lastDwellAction {
            lastDwellAction = current
            dwellProgress = 0.0
            return
        }

        // 8 ticks * 0.15s = 1.20 seconds hold on selected Crown action -> auto-confirm!
        dwellProgress = min(1.0, dwellProgress + 0.125)
        if dwellProgress >= 1.0 {
            dwellProgress = 0.0
            crownValue = 0.0 // Return safely to resting .pet position after triggering
            lastDwellAction = .pet
            viewModel.triggerCarouselAction(current)
        }
    }

    @ViewBuilder
    private func consoleBody(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 3) {
            // Top compact HUD strip (stage + AI badge + 4 mini bars)
            HStack(spacing: 4) {
                Text(viewModel.petState.stage.shortBadge)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(red: 0.24, green: 0.93, blue: 0.60))

                Text(viewModel.aiConfig.isConfiguredForOnline ? viewModel.aiConfig.activeProviderShortLabel.uppercased() : "OFF")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 3)
                    .padding(.vertical, 1)
                    .background(viewModel.aiConfig.isConfiguredForOnline ? Color.green.opacity(0.25) : Color.orange.opacity(0.25))
                    .foregroundColor(viewModel.aiConfig.isConfiguredForOnline ? .green : .orange)
                    .cornerRadius(3)

                Spacer()
                MiniStatDot(icon: "🍖", value: viewModel.petState.hunger)
                MiniStatDot(icon: "😊", value: viewModel.petState.happiness)
                MiniStatDot(icon: "⚡", value: viewModel.petState.energy)
                MiniStatDot(icon: "🧼", value: viewModel.petState.hygiene)
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)

            // Main Retro LCD Fullscreen Viewport
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(red: 0.06, green: 0.14, blue: 0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color(red: 0.24, green: 0.93, blue: 0.60).opacity(0.5), lineWidth: 1)
                    )

                HStack(spacing: 6) {
                    ZStack(alignment: .bottomTrailing) {
                        PixelSpriteView(
                            grid: PixelSprites.spriteGrid(
                                for: viewModel.petState.stage,
                                mood: viewModel.petState.currentMood,
                                frame: viewModel.spriteFrame
                            ),
                            size: min(height * 0.48, 66)
                        )

                        if viewModel.petState.poopCount > 0 {
                            HStack(spacing: 1) {
                                ForEach(0..<min(viewModel.petState.poopCount, 3), id: \.self) { _ in
                                    PixelSpriteView(grid: PixelSprites.poopSprite8x8, size: 13)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        if viewModel.petState.isSleeping {
                            Text("Zzz... śpi")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(.cyan)
                        }
                        Text(viewModel.speechBubble)
                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                            .foregroundColor(Color(red: 0.78, green: 0.99, blue: 0.87))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 5)

            // Bottom Crown-Only Action Bar + Auto-OK Progress Bar
            if viewModel.petState.isHibernating {
                Text("⚡ DOTKNIJ ABY REANIMOWAĆ")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.purple)
                    .padding(.bottom, 4)
            } else {
                VStack(spacing: 2) {
                    HStack(spacing: 4) {
                        ForEach(WatchCarouselAction.allCases) { item in
                            let active = (item == selectedAction)
                            Text(item.icon)
                                .font(.system(size: active ? 13 : 10))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(active ? Color(red: 0.24, green: 0.93, blue: 0.60).opacity(0.35) : Color.clear)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5)
                                        .stroke(active ? Color(red: 0.24, green: 0.93, blue: 0.60) : Color.clear, lineWidth: 1)
                                )
                                .cornerRadius(5)
                        }
                    }

                    if viewModel.aiConfig.crownAutoConfirm && selectedAction != .pet {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: min(width - 28, 120), height: 4)
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color(red: 0.24, green: 0.93, blue: 0.60))
                                .frame(width: max(2, CGFloat(dwellProgress) * min(width - 28, 120)), height: 4)
                        }
                        Text("👑 \(selectedAction.titlePL.uppercased()) (AUTO-OK)")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(red: 0.24, green: 0.93, blue: 0.60))
                    } else {
                        Text(selectedAction == .pet ? "🐾 DOTKNIJ STWORKA • 👑 MENU" : "👑 \(selectedAction.titlePL.uppercased()) • TAP")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(Color(red: 0.24, green: 0.93, blue: 0.60))
                    }
                }
                .padding(.bottom, 4)
            }
        }
    }
}

private struct MiniStatDot: View {
    let icon: String
    let value: Double

    private var barColor: Color {
        if value < 25.0 { return .red }
        if value < 55.0 { return .yellow }
        return .green
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(icon)
                .font(.system(size: 8))
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.gray.opacity(0.35))
                    .frame(width: 14, height: 3)
                Rectangle()
                    .fill(barColor)
                    .frame(width: max(1, CGFloat(value / 100.0) * 14.0), height: 3)
            }
        }
    }
}
