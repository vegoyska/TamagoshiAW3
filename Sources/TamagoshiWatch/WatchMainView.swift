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

        let hideBarSel = NSSelectorFromString("setStatusBarHidden:")
        if app.responds(to: hideBarSel),
           let imp = class_getMethodImplementation(type(of: app), hideBarSel) {
            typealias HideBarFn = @convention(c) (AnyObject, Selector, ObjCBool) -> Void
            let fn = unsafeBitCast(imp, to: HideBarFn.self)
            fn(app, hideBarSel, ObjCBool(true))
        }
    }
}

/// Zero-text, kawaii full-screen landscape Tamagotchi designed for a 6-year-old!
/// - ZERO text labels on the main screen (only icons, hearts, bubbles, cupcakes & voice!).
/// - Rotate Digital Crown to pick an icon -> Auto-OK confirms after 1.2s with no touching needed.
/// - Tap the creature to pet it (hearts + giggles); hold finger on the creature for a BIG HUG!
struct WatchMainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var crownValue: Double = 0.0
    @State private var dwellProgress: Double = 0.0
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
                // Soft pastel night-plum OLED room background
                Color(red: 0.09, green: 0.05, blue: 0.14)
                    .edgesIgnoringSafeArea(.all)

                kawaiiRoomBody(width: contentW, height: contentH)
                    .frame(width: contentW, height: contentH)
                    .rotationEffect(.degrees(orient.degrees))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                // Double-tap sleeps / wakes the pet!
                viewModel.handleDoubleTapSleepToggle()
            }
            .onTapGesture(count: 1) {
                if viewModel.petState.isHibernating {
                    viewModel.applyPetAction(.revive)
                } else if viewModel.aiConfig.crownAutoConfirm {
                    viewModel.tapPet()
                } else {
                    viewModel.triggerCarouselAction(selectedAction)
                }
            }
            .onLongPressGesture(minimumDuration: 0.45) {
                viewModel.hugPet()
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
            } else {
                // Screen dimmed / went inactive -> pet gently falls asleep until woken by double-tap!
                if !anySheetPresented {
                    viewModel.enterSleepOnScreenDim()
                }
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
              !viewModel.petState.isHibernating,
              !viewModel.petState.isSleeping else {
            dwellProgress = 0.0
            return
        }

        let current = selectedAction
        if current == .pet {
            dwellProgress = 0.0
            return
        }

        if current != lastDwellAction {
            lastDwellAction = current
            dwellProgress = 0.0
            return
        }

        // 8 ticks * 0.15s = 1.20s hold -> Auto-OK with Crown!
        dwellProgress = min(1.0, dwellProgress + 0.125)
        if dwellProgress >= 1.0 {
            dwellProgress = 0.0
            crownValue = 0.0
            lastDwellAction = .pet
            viewModel.triggerCarouselAction(current)
        }
    }

    @ViewBuilder
    private func kawaiiRoomBody(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 4) {
            // Top Icon-Only Stat Strip (ZERO text!)
            HStack(spacing: 8) {
                Circle()
                    .fill(viewModel.aiConfig.isConfiguredForOnline ? Color.green : Color.pink.opacity(0.6))
                    .frame(width: 6, height: 6)
                Spacer()
                CuteStatBar(icon: "🍓", value: viewModel.petState.hunger)
                CuteStatBar(icon: "💖", value: viewModel.petState.happiness)
                CuteStatBar(icon: "⭐", value: viewModel.petState.energy)
                CuteStatBar(icon: "🫧", value: viewModel.petState.hygiene)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.top, 5)

            // Main Pastel Kawaii Playground (100% visual, ZERO text!)
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.16, green: 0.09, blue: 0.24))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color(red: 1.0, green: 0.65, blue: 0.85).opacity(0.55), lineWidth: 1.5)
                    )

                // Twinkling background sparkles
                twinklingStarsOverlay(width: width)

                // Animated Cute Creature (walks, blinks, bounces, hugs, knocks on glass!)
                ZStack {
                    PixelSpriteView(
                        grid: PixelSprites.spriteGrid(
                            for: viewModel.petState.stage,
                            mood: viewModel.petState.currentMood,
                            animation: viewModel.visualAnimation,
                            frame: viewModel.spriteFrame
                        ),
                        size: min(height * 0.56, 78)
                    )
                    .scaleEffect(viewModel.petScale)
                    .offset(x: viewModel.petOffsetX, y: viewModel.petBounceY)
                    .animation(.easeInOut(duration: 0.32), value: viewModel.petOffsetX)
                    .animation(.easeInOut(duration: 0.22), value: viewModel.petBounceY)
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: viewModel.petScale)

                    // Floating reaction particles (hearts, hug burst, cupcakes, bubbles, knock paws!)
                    floatingParticlesOverlay
                }

                // Cute poops in bottom-right corner if dirty
                if viewModel.petState.poopCount > 0 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 2) {
                                ForEach(0..<min(viewModel.petState.poopCount, 3), id: \.self) { _ in
                                    PixelSpriteView(grid: PixelSprites.poopSprite8x8, size: 14)
                                }
                            }
                            .padding(6)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 6)

            // Bottom Crown-Only Icon Bar (ZERO text! Smooth pastel Auto-OK bar)
            VStack(spacing: 3) {
                if viewModel.aiConfig.crownAutoConfirm && selectedAction != .pet && !viewModel.petState.isHibernating {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.white.opacity(0.18))
                            .frame(width: min(width - 36, 118), height: 4)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(red: 1.0, green: 0.52, blue: 0.78))
                            .frame(width: max(3, CGFloat(dwellProgress) * min(width - 36, 118)), height: 4)
                    }
                }

                HStack(spacing: 4) {
                    ForEach(WatchCarouselAction.allCases) { item in
                        let active = (item == selectedAction)
                        Text(item.icon)
                            .font(.system(size: active ? 15 : 11))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(active ? Color(red: 1.0, green: 0.55, blue: 0.80).opacity(0.38) : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: 7)
                                    .stroke(active ? Color(red: 1.0, green: 0.72, blue: 0.88) : Color.clear, lineWidth: 1.2)
                            )
                            .cornerRadius(7)
                    }
                }
            }
            .padding(.bottom, 5)
        }
    }

    @ViewBuilder
    private func twinklingStarsOverlay(width: CGFloat) -> some View {
        ZStack {
            PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: viewModel.spriteFrame == 0 ? 10 : 7)
                .opacity(viewModel.spriteFrame == 0 ? 0.85 : 0.35)
                .offset(x: -width * 0.34, y: -24)

            PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: viewModel.spriteFrame == 1 ? 10 : 7)
                .opacity(viewModel.spriteFrame == 1 ? 0.85 : 0.35)
                .offset(x: width * 0.34, y: -22)

            if viewModel.petState.currentMood == .ecstatic || viewModel.petState.currentMood == .happy {
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 9)
                    .opacity(viewModel.spriteFrame == 0 ? 0.65 : 0.25)
                    .offset(x: width * 0.30, y: 18)
            }
        }
    }

    @ViewBuilder
    private var floatingParticlesOverlay: some View {
        let lift: CGFloat = viewModel.effectPulse ? -26 : -14
        switch viewModel.floatingEffect {
        case .none:
            EmptyView()

        case .hearts:
            ZStack {
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 16)
                    .offset(x: -28, y: lift)
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 18)
                    .offset(x: 0, y: lift - 10)
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 14)
                    .offset(x: 28, y: lift + 2)
            }
            .animation(.easeOut(duration: 0.45), value: viewModel.effectPulse)

        case .bigHugHearts:
            ZStack {
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 22)
                    .offset(x: -36, y: lift - 4)
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 24)
                    .offset(x: 0, y: lift - 14)
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 22)
                    .offset(x: 36, y: lift - 4)
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 16)
                    .offset(x: -22, y: 14)
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 16)
                    .offset(x: 22, y: 14)
            }
            .animation(.easeOut(duration: 0.40), value: viewModel.effectPulse)

        case .cupcakes:
            ZStack {
                PixelSpriteView(grid: PixelSprites.cupcakeSprite8x8, size: 18)
                    .offset(x: -26, y: lift + 4)
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 14)
                    .offset(x: 26, y: lift)
            }
            .animation(.easeOut(duration: 0.40), value: viewModel.effectPulse)

        case .bubbles:
            ZStack {
                PixelSpriteView(grid: PixelSprites.bubbleSprite8x8, size: 16)
                    .offset(x: -32, y: lift)
                PixelSpriteView(grid: PixelSprites.bubbleSprite8x8, size: 20)
                    .offset(x: 26, y: lift - 8)
                PixelSpriteView(grid: PixelSprites.bubbleSprite8x8, size: 14)
                    .offset(x: 6, y: lift + 6)
            }
            .animation(.easeOut(duration: 0.45), value: viewModel.effectPulse)

        case .knock:
            ZStack {
                Text("🐾")
                    .font(.system(size: viewModel.effectPulse ? 20 : 14))
                    .offset(x: -34, y: -6)
                Text("🐾")
                    .font(.system(size: viewModel.effectPulse ? 14 : 20))
                    .offset(x: 34, y: -6)
                PixelSpriteView(grid: PixelSprites.heartSprite8x8, size: 16)
                    .offset(x: 0, y: lift - 12)
            }
            .animation(.easeInOut(duration: 0.25), value: viewModel.effectPulse)

        case .sleepZzz:
            ZStack {
                Text("💤")
                    .font(.system(size: 16))
                    .offset(x: 28, y: viewModel.effectPulse ? -24 : -16)
                Text("🌙")
                    .font(.system(size: 14))
                    .offset(x: -30, y: -20)
            }
            .animation(.easeInOut(duration: 0.6), value: viewModel.effectPulse)

        case .stars:
            ZStack {
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 18)
                    .offset(x: -30, y: lift)
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 20)
                    .offset(x: 0, y: lift - 10)
                PixelSpriteView(grid: PixelSprites.sparkleSprite8x8, size: 18)
                    .offset(x: 30, y: lift)
            }
            .animation(.easeOut(duration: 0.4), value: viewModel.effectPulse)
        }
    }
}

private struct CuteStatBar: View {
    let icon: String
    let value: Double

    private var barColor: Color {
        if value < 25.0 { return Color(red: 1.0, green: 0.40, blue: 0.55) }
        if value < 55.0 { return Color(red: 1.0, green: 0.82, blue: 0.42) }
        return Color(red: 0.55, green: 0.96, blue: 0.80)
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(icon)
                .font(.system(size: 9))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 18, height: 3.5)
                RoundedRectangle(cornerRadius: 2)
                    .fill(barColor)
                    .frame(width: max(2, CGFloat(value / 100.0) * 18.0), height: 3.5)
            }
        }
    }
}
