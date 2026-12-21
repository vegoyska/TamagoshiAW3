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
/// - ZERO text labels on the main screen (only icons, hearts, bubbles, spoon & warm Polish voice!).
/// - Intuitive screen-aligned Digital Crown: roll right -> move right, roll left -> move left (Auto-OK after 1.1s).
/// - Interactive body touch zones: Left Ear, Right Ear, Nose (SNEEZE!), Tummy (giggle!), Long-press = BIG HUG!
/// - Interactive Spoon-Feeding mode with animated spoon & pastel progress bar on every screen tap!
struct WatchMainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var crownValue: Double = 0.0
    @State private var dwellProgress: Double = 0.0
    @State private var lastDwellAction: WatchCarouselAction = .pet
    @State private var poppedHearts: Set<Int> = []
    @State private var burstingHearts: Set<Int> = []

    private let animTimer = Timer.publish(every: 0.65, on: .main, in: .common).autoconnect()
    private let dwellTimer = Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()

    private var actionCount: Int {
        return WatchCarouselAction.allCases.count
    }

    private var crownBounds: (from: Double, through: Double) {
        return WatchCrownMapper.crownRange(
            orientation: viewModel.aiConfig.orientationMode,
            count: actionCount
        )
    }

    private var selectedAction: WatchCarouselAction {
        let idx = WatchCrownMapper.selectedIndex(
            crownValue: crownValue,
            orientation: viewModel.aiConfig.orientationMode,
            count: actionCount
        )
        return WatchCarouselAction(rawValue: idx) ?? .pet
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
                viewModel.handleDoubleTapSleepToggle()
            }
            .onTapGesture(count: 1) {
                if viewModel.isFeedingMode {
                    viewModel.tapSpoonFeed()
                } else if viewModel.petState.isHibernating {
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
            from: crownBounds.from,
            through: crownBounds.through,
            by: 1.0,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            WatchStatusBarHider.hideSystemClock()
            viewModel.ensureStayAwakeSession()
            resetCrownToHome()
        }
        .onChange(of: viewModel.aiConfig.orientationMode) { _ in
            resetCrownToHome()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                WatchStatusBarHider.hideSystemClock()
                viewModel.ensureStayAwakeSession()
            } else {
                viewModel.stopMotionSensors()
            }
            // NEVER auto-sleep the pet on screen dim! Only explicit double-tap or cradle-rock puts the pet to sleep.
        }
        .onChange(of: selectedAction) { newAction in
            lastDwellAction = newAction
            dwellProgress = 0.0
            if viewModel.isFeedingMode && newAction != .pet && newAction != .feed {
                viewModel.cancelSpoonFeeding()
            }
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
                ttsEnabled: viewModel.aiConfig.ttsEnabled,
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

    private func resetCrownToHome() {
        crownValue = WatchCrownMapper.crownValue(
            forIndex: 0,
            orientation: viewModel.aiConfig.orientationMode,
            count: actionCount
        )
        lastDwellAction = .pet
        dwellProgress = 0.0
    }

    private func stepCrownAutoConfirm() {
        guard viewModel.aiConfig.crownAutoConfirm,
              !viewModel.isFeedingMode,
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

        // 7 ticks * 0.15s = 1.05s hold -> crisp Auto-OK with Crown!
        dwellProgress = min(1.0, dwellProgress + 0.145)
        if dwellProgress >= 1.0 {
            resetCrownToHome()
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
        let petSize = min(height * 0.72, 100)

        VStack(spacing: 0) {
            // Top strip: Glowing Spoon-Feeding Progress Bar when feeding, otherwise minimal pastel stat bars!
            if viewModel.isFeedingMode {
                feedingProgressHeader(width: width)
            } else {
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
            }

            // Center Kawaii Pet Stage with Touch Zones, Sneeze/Hearts Particles & Animated Spoon!
            ZStack {
                if viewModel.voicePhase != .idle {
                    voiceListeningHalo
                }

                // Pet + direct body touch zones (Left Ear, Right Ear, Nose -> Sneeze!, Tummy)
                ZStack {
                    KawaiiBunnyView(
                        species: viewModel.aiConfig.petSpecies,
                        stage: viewModel.petState.stage,
                        mood: viewModel.petState.currentMood,
                        animation: viewModel.visualAnimation,
                        frame: viewModel.spriteFrame,
                        size: petSize
                    )
                    .scaleEffect(viewModel.petScale)
                    .offset(x: viewModel.petOffsetX + viewModel.tiltOffsetX, y: viewModel.petBounceY)
                    .animation(.easeInOut(duration: 0.30), value: viewModel.petOffsetX)
                    .animation(.easeOut(duration: 0.16), value: viewModel.tiltOffsetX)
                    .animation(.easeInOut(duration: 0.22), value: viewModel.petBounceY)
                    .animation(.spring(response: 0.32, dampingFraction: 0.6), value: viewModel.petScale)

                    // Pulsing visual sparkle indicator over requested ear/nose/tummy (zero text!)
                    if let zone = viewModel.requestedTouchZone, !viewModel.isFeedingMode {
                        requestedZoneHighlight(zone: zone, petSize: petSize)
                            .offset(x: viewModel.petOffsetX, y: viewModel.petBounceY)
                    }

                    // WatchOS 8 native invisible body hit-zones (left ear, right ear, nose, tummy)
                    if !viewModel.isFeedingMode {
                        petTouchZonesOverlay(petSize: petSize)
                            .offset(x: viewModel.petOffsetX, y: viewModel.petBounceY)
                    }

                    // Animated spoon flying to the pet's mouth on every tap during Feeding Mode!
                    if viewModel.isFeedingMode {
                        animatedSpoonOverlay
                    }

                    floatingParticlesOverlay
                }

                // Interactive poppable balloon hearts floating around the pet (pop like balloons & respawn!)
                ambientHeartsOverlay(width: width)

                // Cute poops in lower-right if dirty
                if viewModel.petState.poopCount > 0 && !viewModel.isFeedingMode {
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

            // Bottom Bar: Feeding tap hint / exit pill during spoon-feeding, or 7-icon Rainbow Bar!
            if viewModel.isFeedingMode {
                feedingBottomStrip
            } else {
                bottomIconBar(width: width)
            }
        }
    }

    @ViewBuilder
    private func feedingProgressHeader(width: CGFloat) -> some View {
        let barW = min(width - 54, 114)
        HStack(spacing: 6) {
            KawaiiIconView(.apple, size: 14)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: barW, height: 9)
                Capsule()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(red: 1.0, green: 0.48, blue: 0.68),
                                Color(red: 1.0, green: 0.78, blue: 0.42),
                                Color(red: 0.56, green: 0.94, blue: 0.76)
                            ]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(8, barW * CGFloat(viewModel.feedingProgress)), height: 9)
                    .animation(.spring(response: 0.30, dampingFraction: 0.72), value: viewModel.feedingProgress)
            }
            KawaiiIconView(.heart, size: 13)
                .opacity(viewModel.feedingProgress >= 0.99 ? 1.0 : 0.45)
        }
        .padding(.horizontal, 10)
        .padding(.top, 5)
    }

    @ViewBuilder
    private var animatedSpoonOverlay: some View {
        let bob: CGFloat = (viewModel.spriteFrame == 0) ? -3.0 : 3.0
        KawaiiIconView(.spoon, size: 36)
            .rotationEffect(.degrees(viewModel.spoonAtMouth ? -24.0 : 12.0))
            .scaleEffect(viewModel.spoonAtMouth ? 1.14 : 1.0)
            .offset(
                x: viewModel.spoonAtMouth ? 12.0 : 48.0,
                y: viewModel.spoonAtMouth ? 6.0 : (12.0 + bob)
            )
            .animation(.spring(response: 0.24, dampingFraction: 0.66), value: viewModel.spoonAtMouth)
            .animation(.easeInOut(duration: 0.55), value: viewModel.spriteFrame)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var feedingBottomStrip: some View {
        HStack(spacing: 10) {
            // 5 spoonful progress dots
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { idx in
                    let filled = viewModel.feedingProgress >= (Double(idx + 1) * 0.20 - 0.01)
                    Circle()
                        .fill(filled ? Color(red: 1.0, green: 0.62, blue: 0.80) : Color.white.opacity(0.22))
                        .frame(width: filled ? 8 : 6, height: filled ? 8 : 6)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: filled)
                }
            }
            // Tiny gentle close dot (icon-only!)
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 14))
                .foregroundColor(Color.white.opacity(0.45))
                .onTapGesture {
                    viewModel.cancelSpoonFeeding()
                }
        }
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func bottomIconBar(width: CGFloat) -> some View {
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
                                .fill(active ? Color(red: 1.0, green: 0.56, blue: 0.76).opacity(0.36) : Color.clear)
                        )
                        .overlay(
                            Circle()
                                .stroke(active ? Color(red: 1.0, green: 0.84, blue: 0.45).opacity(0.85) : Color.clear, lineWidth: 1.2)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            resetCrownToHome()
                            viewModel.triggerCarouselAction(item)
                        }
                        .animation(.easeInOut(duration: 0.14), value: active)
                }
            }
            .padding(.horizontal, 8)
        }
        .padding(.bottom, 8)
    }

    /// WatchOS 8 native touch-zone grid directly over the pet's Left Ear, Right Ear, Nose (SNEEZE!), and Tummy!
    @ViewBuilder
    private func petTouchZonesOverlay(petSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            // Top 42%: Left Ear & Right Ear
            HStack(spacing: 0) {
                zoneHitBox(.leftEar)
                zoneHitBox(.rightEar)
            }
            .frame(height: petSize * 0.42)

            // Middle 28%: Cheeks + Generous Nose target right in the center!
            HStack(spacing: 0) {
                zoneHitBox(.leftEar)
                    .frame(width: petSize * 0.26)
                zoneHitBox(.nose)
                    .frame(width: petSize * 0.48)
                zoneHitBox(.rightEar)
                    .frame(width: petSize * 0.26)
            }
            .frame(height: petSize * 0.28)

            // Bottom 30%: Soft Tummy tickle zone
            zoneHitBox(.tummy)
                .frame(height: petSize * 0.30)
        }
        .frame(width: petSize, height: petSize)
    }

    @ViewBuilder
    private func zoneHitBox(_ zone: PetTouchZone) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                viewModel.handleDoubleTapSleepToggle()
            }
            .onTapGesture(count: 1) {
                viewModel.touchPetZone(zone)
            }
            .onLongPressGesture(minimumDuration: 0.45) {
                viewModel.hugPet()
            }
    }

    /// Pulsing glowing golden-pink sparkle target right on the requested ear/nose/tummy!
    @ViewBuilder
    private func requestedZoneHighlight(zone: PetTouchZone, petSize: CGFloat) -> some View {
        let pulse: CGFloat = (viewModel.spriteFrame == 0) ? 1.14 : 0.90
        let pos = zoneOffset(for: zone, petSize: petSize)
        ZStack {
            Circle()
                .stroke(Color(red: 1.0, green: 0.86, blue: 0.44), lineWidth: 2.2)
                .frame(width: 24, height: 24)
                .scaleEffect(pulse)
            KawaiiIconView(.star, size: 11)
                .offset(x: 11, y: -11)
        }
        .offset(x: pos.x, y: pos.y)
        .animation(.easeInOut(duration: 0.55), value: viewModel.spriteFrame)
        .allowsHitTesting(false)
    }

    private func zoneOffset(for zone: PetTouchZone, petSize: CGFloat) -> CGPoint {
        switch zone {
        case .leftEar:  return CGPoint(x: -petSize * 0.22, y: -petSize * 0.28)
        case .rightEar: return CGPoint(x: petSize * 0.22, y: -petSize * 0.28)
        case .nose:     return CGPoint(x: 0.0, y: petSize * 0.04)
        case .tummy:    return CGPoint(x: 0.0, y: petSize * 0.26)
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
        let bob: CGFloat = viewModel.spriteFrame == 0 ? -2.5 : 2.5
        ZStack {
            poppableBalloonHeart(id: 0, kind: .heart, size: 17, x: -width * 0.35, y: -16 + bob)
            poppableBalloonHeart(id: 1, kind: .heart, size: 13, x: -width * 0.37, y: 14 - bob)
            if !viewModel.isFeedingMode {
                poppableBalloonHeart(id: 2, kind: .heart, size: 18, x: width * 0.35, y: -18 - bob)
                poppableBalloonHeart(id: 3, kind: .heart, size: 13, x: width * 0.37, y: 12 + bob)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: viewModel.spriteFrame)
    }

    @ViewBuilder
    private func poppableBalloonHeart(id: Int, kind: KawaiiIconKind, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        let isPopped = poppedHearts.contains(id)
        let isBursting = burstingHearts.contains(id)
        ZStack {
            if isBursting {
                // Cute sparkling POP burst ring!
                Circle()
                    .stroke(Color(red: 1.0, green: 0.72, blue: 0.88), lineWidth: 2.0)
                    .frame(width: size * 1.65, height: size * 1.65)
                KawaiiIconView(.star, size: 10)
                    .offset(x: -9, y: -8)
                KawaiiIconView(.miniHeart, size: 8)
                    .offset(x: 9, y: -6)
                KawaiiIconView(.star, size: 9)
                    .offset(x: 2, y: 9)
            } else if !isPopped {
                KawaiiIconView(kind, size: size)
                    .opacity(viewModel.isFeedingMode ? 0.35 : 0.94)
                    .transition(.scale)
            }
        }
        .frame(width: 28, height: 28)
        .contentShape(Rectangle())
        .scaleEffect(isPopped && !isBursting ? 0.01 : 1.0)
        .animation(.spring(response: 0.42, dampingFraction: 0.58), value: isPopped)
        .animation(.easeOut(duration: 0.22), value: isBursting)
        .offset(x: x, y: y)
        .allowsHitTesting(!viewModel.isFeedingMode && !isPopped)
        .onTapGesture {
            popBalloonHeart(id)
        }
    }

    private func popBalloonHeart(_ id: Int) {
        guard !poppedHearts.contains(id) else { return }
        poppedHearts.insert(id)
        burstingHearts.insert(id)
        viewModel.playHaptic("click")
        SpeechHelper.shared.playEffect(.balloonPop, enabled: viewModel.aiConfig.ttsEnabled)
        viewModel.rewardHeartPop()

        // Hide sparkle burst ring after 0.30s
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            burstingHearts.remove(id)
        }

        // Magically float & re-inflate back after 6.5 - 8.5 seconds!
        let respawnDelay = Double.random(in: 6.5...8.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + respawnDelay) {
            poppedHearts.remove(id)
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
                KawaiiIconView(.heart, size: 17)
                    .offset(x: -28, y: lift)
                KawaiiIconView(.heart, size: 20)
                    .offset(x: 0, y: lift - 10)
                KawaiiIconView(.heart, size: 15)
                    .offset(x: 28, y: lift + 2)
            }
            .animation(.easeOut(duration: 0.45), value: viewModel.effectPulse)
            .allowsHitTesting(false)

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
            .allowsHitTesting(false)

        case .cupcakes:
            ZStack {
                KawaiiIconView(.heart, size: 14)
                    .offset(x: -24, y: lift + 2)
                KawaiiIconView(.star, size: 15)
                    .offset(x: 22, y: lift - 4)
            }
            .animation(.easeOut(duration: 0.35), value: viewModel.effectPulse)
            .allowsHitTesting(false)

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
            .allowsHitTesting(false)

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
            .allowsHitTesting(false)

        case .sneezePuff:
            // Cute airy sneeze puff bursts flying outward from the nose!
            let spread: CGFloat = viewModel.effectPulse ? 34 : 16
            ZStack {
                KawaiiIconView(.bubble, size: 14)
                    .offset(x: -spread, y: 4)
                KawaiiIconView(.star, size: 15)
                    .offset(x: 0, y: -spread * 0.7)
                KawaiiIconView(.bubble, size: 16)
                    .offset(x: spread, y: 6)
                KawaiiIconView(.miniHeart, size: 11)
                    .offset(x: -spread * 0.6, y: -14)
                KawaiiIconView(.miniHeart, size: 11)
                    .offset(x: spread * 0.6, y: -14)
            }
            .animation(.easeOut(duration: 0.32), value: viewModel.effectPulse)
            .allowsHitTesting(false)

        case .sleepZzz:
            ZStack {
                Text("💤")
                    .font(.system(size: 16))
                    .offset(x: 28, y: viewModel.effectPulse ? -24 : -14)
                Text("✨")
                    .font(.system(size: 12))
                    .offset(x: -26, y: viewModel.effectPulse ? -16 : -24)
            }
            .animation(.easeInOut(duration: 0.7), value: viewModel.effectPulse)
            .allowsHitTesting(false)

        case .stars:
            ZStack {
                KawaiiIconView(.star, size: 17)
                    .offset(x: -28, y: lift)
                KawaiiIconView(.star, size: 19)
                    .offset(x: 26, y: lift - 6)
                KawaiiIconView(.heart, size: 14)
                    .offset(x: 0, y: lift - 14)
            }
            .animation(.easeOut(duration: 0.40), value: viewModel.effectPulse)
            .allowsHitTesting(false)
        }
    }
}

private struct CuteStatBar: View {
    let value: Double
    let tint: Color

    var body: some View {
        let clamped = max(0.0, min(100.0, value)) / 100.0
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.white.opacity(0.14))
                .frame(width: 24, height: 3.5)
            Capsule()
                .fill(tint)
                .frame(width: max(2.5, CGFloat(clamped) * 24.0), height: 3.5)
        }
    }
}
