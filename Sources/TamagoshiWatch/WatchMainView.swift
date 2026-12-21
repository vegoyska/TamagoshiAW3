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
                // Pure OLED black base so screen edges vanish seamlessly into the watch glass bezel!
                Color.black
                    .edgesIgnoringSafeArea(.all)

                // Soft glowing warm-plum radial aura behind the pet, melting cleanly to #000000 black
                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(red: 0.31, green: 0.13, blue: 0.25), location: 0.0),
                        .init(color: Color(red: 0.21, green: 0.09, blue: 0.17), location: 0.42),
                        .init(color: Color(red: 0.08, green: 0.03, blue: 0.07), location: 0.72),
                        .init(color: Color.black, location: 0.96)
                    ]),
                    center: UnitPoint(x: 0.5, y: 0.47),
                    startRadius: 8,
                    endRadius: max(geo.size.width, geo.size.height) * 0.54
                )
                .edgesIgnoringSafeArea(.all)

                // 4-edge OLED black feather vignette guarantees zero visible rectangular border
                oledEdgeFeatherOverlay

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
            viewModel.ensureStayAwakeSession()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                WatchStatusBarHider.hideSystemClock()
                viewModel.ensureStayAwakeSession()
            }
            // NEVER auto-sleep the pet on screen dim! Only explicit double-tap puts the pet to sleep.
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
            WatchMiniGameView(
                species: viewModel.aiConfig.petSpecies,
                orientationMode: viewModel.aiConfig.orientationMode,
                onFinish: { score in
                    viewModel.finishMiniGame(score: score)
                }
            )
        }
        .sheet(isPresented: $viewModel.showSettingsSheet, onDismiss: {
            WatchStatusBarHider.hideSystemClock()
        }) {
            WatchSettingsView(viewModel: viewModel)
        }
    }

    private func stepCrownAutoConfirm() {
        guard viewModel.aiConfig.crownAutoConfirm,
              viewModel.voicePhase == .idle,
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
    private var oledEdgeFeatherOverlay: some View {
        ZStack {
            VStack {
                LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .top, endPoint: .bottom)
                    .frame(height: 16)
                Spacer()
                LinearGradient(gradient: Gradient(colors: [.clear, .black]), startPoint: .top, endPoint: .bottom)
                    .frame(height: 16)
            }
            HStack {
                LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .leading, endPoint: .trailing)
                    .frame(width: 16)
                Spacer()
                LinearGradient(gradient: Gradient(colors: [.clear, .black]), startPoint: .leading, endPoint: .trailing)
                    .frame(width: 16)
            }
        }
        .edgesIgnoringSafeArea(.all)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func kawaiiRoomBody(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 0) {
            // Subtle minimal top pastel stat strip (tiny clean bars, zero clutter!)
            HStack(spacing: 8) {
                Circle()
                    .fill(viewModel.aiConfig.isConfiguredForOnline ? Color(red: 0.58, green: 0.96, blue: 0.78) : Color(red: 1.0, green: 0.58, blue: 0.76).opacity(0.45))
                    .frame(width: 5, height: 5)
                Spacer()
                CuteStatBar(value: viewModel.petState.hunger, tint: Color(red: 1.0, green: 0.58, blue: 0.76))
                CuteStatBar(value: viewModel.petState.happiness, tint: Color(red: 1.0, green: 0.48, blue: 0.70))
                CuteStatBar(value: viewModel.petState.energy, tint: Color(red: 1.0, green: 0.86, blue: 0.52))
                CuteStatBar(value: viewModel.petState.hygiene, tint: Color(red: 0.64, green: 0.90, blue: 1.0))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 5)

            // Clean borderless edge-to-edge Kawaii Bunny stage (exact visualization look!)
            ZStack {
                // Gentle floating pink pixel hearts on left & right of bunny
                ambientHeartsOverlay(width: width)

                // Pulsing glowing violet sound-wave rings when listening in-place to the child!
                if viewModel.voicePhase != .idle {
                    voiceListeningHalo
                }

                // Large crisp 48x48 delicate pixel-art Bunny, Turtle, or Kitty
                ZStack {
                    KawaiiBunnyView(
                        species: viewModel.aiConfig.petSpecies,
                        stage: viewModel.petState.stage,
                        mood: viewModel.petState.currentMood,
                        animation: viewModel.visualAnimation,
                        frame: viewModel.spriteFrame,
                        size: min(height * 0.72, 102)
                    )
                    .scaleEffect(viewModel.petScale)
                    .offset(x: viewModel.petOffsetX, y: viewModel.petBounceY)
                    .animation(.easeInOut(duration: 0.32), value: viewModel.petOffsetX)
                    .animation(.easeInOut(duration: 0.22), value: viewModel.petBounceY)
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: viewModel.petScale)

                    // Active reaction particles (hearts, hug burst, apples, bubbles, knock paws!)
                    floatingParticlesOverlay
                }

                // Cute poops in lower-right if dirty
                if viewModel.petState.poopCount > 0 {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 2) {
                                ForEach(0..<min(viewModel.petState.poopCount, 3), id: \.self) { _ in
                                    KawaiiIconView(.poop, size: 15)
                                }
                            }
                            .padding(.trailing, 8)
                            .padding(.bottom, 2)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Clean Bottom Colorful Pastel Icon Bar — exact fit inside 38mm (144 pt / 170 pt, zero edge clipping!)
            VStack(spacing: 3) {
                if viewModel.aiConfig.crownAutoConfirm && selectedAction != .pet && !viewModel.petState.isHibernating {
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.white.opacity(0.16))
                            .frame(width: min(width - 48, 108), height: 3)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(red: 1.0, green: 0.56, blue: 0.76))
                            .frame(width: max(3, CGFloat(dwellProgress) * min(width - 48, 108)), height: 3)
                    }
                }

                HStack(spacing: 3) {
                    ForEach(WatchCarouselAction.allCases) { item in
                        let active = (item == selectedAction)
                        KawaiiIconView(kawaiiIconKind(for: item), size: active ? 17 : 13)
                            .opacity(active ? 1.0 : 0.80)
                            .padding(2)
                            .background(
                                Circle()
                                    .fill(active ? Color(red: 1.0, green: 0.56, blue: 0.76).opacity(0.32) : Color.clear)
                            )
                            .animation(.easeInOut(duration: 0.15), value: active)
                    }
                }
                .padding(.horizontal, 8)
            }
            .padding(.bottom, 8)
        }
    }

    private func kawaiiIconKind(for action: WatchCarouselAction) -> KawaiiIconKind {
        switch action {
        case .pet: return .heart
        case .feed: return .apple
        case .miniGame: return .star
        case .story: return .book
        case .chat: return .mic
        case .clean: return .bubble
        case .settings: return .gear
        }
    }

    @ViewBuilder
    private var voiceListeningHalo: some View {
        let pulseScale: CGFloat = viewModel.voicePhase == .listening
            ? (1.0 + viewModel.micLevel * 0.35)
            : (viewModel.spriteFrame == 0 ? 1.08 : 0.94)
        let ringColor: Color = viewModel.voicePhase == .listening
            ? Color(red: 0.72, green: 0.50, blue: 1.0)
            : Color(red: 1.0, green: 0.78, blue: 0.38)
        ZStack {
            Circle()
                .stroke(ringColor.opacity(0.45), lineWidth: 3)
                .frame(width: 96, height: 96)
                .scaleEffect(pulseScale)
            Circle()
                .stroke(ringColor.opacity(0.25), lineWidth: 2)
                .frame(width: 112, height: 112)
                .scaleEffect(pulseScale * 1.06)
            if viewModel.voicePhase == .listening {
                KawaiiIconView(.mic, size: 18)
                    .offset(x: 44, y: -32)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: pulseScale)
    }

    @ViewBuilder
    private func ambientHeartsOverlay(width: CGFloat) -> some View {
        let bob: CGFloat = viewModel.spriteFrame == 0 ? -2.0 : 2.0
        ZStack {
            // Left floating glossy pastel hearts
            KawaiiIconView(.heart, size: 15)
                .opacity(0.92)
                .offset(x: -width * 0.31, y: -12 + bob)

            KawaiiIconView(.miniHeart, size: 9)
                .opacity(0.80)
                .offset(x: -width * 0.35, y: 12 - bob)

            // Right floating glossy pastel hearts
            KawaiiIconView(.heart, size: 16)
                .opacity(0.92)
                .offset(x: width * 0.31, y: -14 - bob)

            KawaiiIconView(.miniHeart, size: 9)
                .opacity(0.80)
                .offset(x: width * 0.36, y: 10 + bob)
        }
        .animation(.easeInOut(duration: 0.6), value: viewModel.spriteFrame)
    }

    @ViewBuilder
    private var floatingParticlesOverlay: some View {
        let lift: CGFloat = viewModel.effectPulse ? -26 : -14
        switch viewModel.floatingEffect {
        case .none:
            EmptyView()

        case .hearts:
            ZStack {
                KawaiiIconView(.heart, size: 17)
                    .offset(x: -28, y: lift)
                KawaiiIconView(.heart, size: 20)
                    .offset(x: 0, y: lift - 10)
                KawaiiIconView(.heart, size: 15)
                    .offset(x: 28, y: lift + 2)
            }
            .animation(.easeOut(duration: 0.45), value: viewModel.effectPulse)

        case .bigHugHearts:
            ZStack {
                KawaiiIconView(.heart, size: 22)
                    .offset(x: -36, y: lift - 4)
                KawaiiIconView(.heart, size: 24)
                    .offset(x: 0, y: lift - 14)
                KawaiiIconView(.heart, size: 22)
                    .offset(x: 36, y: lift - 4)
                KawaiiIconView(.star, size: 15)
                    .offset(x: -22, y: 14)
                KawaiiIconView(.star, size: 15)
                    .offset(x: 22, y: 14)
            }
            .animation(.easeOut(duration: 0.40), value: viewModel.effectPulse)

        case .cupcakes:
            ZStack {
                KawaiiIconView(.apple, size: 19)
                    .offset(x: -26, y: lift + 4)
                KawaiiIconView(.star, size: 15)
                    .offset(x: 26, y: lift)
            }
            .animation(.easeOut(duration: 0.40), value: viewModel.effectPulse)

        case .bubbles:
            ZStack {
                KawaiiIconView(.bubble, size: 17)
                    .offset(x: -32, y: lift)
                KawaiiIconView(.bubble, size: 21)
                    .offset(x: 26, y: lift - 8)
                KawaiiIconView(.bubble, size: 14)
                    .offset(x: 6, y: lift + 6)
            }
            .animation(.easeOut(duration: 0.45), value: viewModel.effectPulse)

        case .knock:
            ZStack {
                KawaiiIconView(.heart, size: 17)
                    .offset(x: -30, y: lift - 4)
                KawaiiIconView(.heart, size: 17)
                    .offset(x: 30, y: lift - 4)
                KawaiiIconView(.star, size: 16)
                    .offset(x: 0, y: lift - 14)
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
                KawaiiIconView(.star, size: 18)
                    .offset(x: -30, y: lift)
                KawaiiIconView(.star, size: 20)
                    .offset(x: 0, y: lift - 10)
                KawaiiIconView(.star, size: 18)
                    .offset(x: 30, y: lift)
            }
            .animation(.easeOut(duration: 0.4), value: viewModel.effectPulse)
        }
    }
}

private struct CuteStatBar: View {
    let value: Double
    let tint: Color

    private var barColor: Color {
        if value < 25.0 { return Color(red: 1.0, green: 0.36, blue: 0.48) }
        return tint
    }

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.white.opacity(0.14))
                .frame(width: 22, height: 3.5)
            RoundedRectangle(cornerRadius: 2)
                .fill(barColor)
                .frame(width: max(2, CGFloat(value / 100.0) * 22.0), height: 3.5)
        }
    }
}
