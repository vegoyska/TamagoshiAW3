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

/// Zero-text, 3D spatial landscape Tamagotchi designed for a 6-year-old!
/// - 3D volumetric character standing on a glowing 3D perspective floor stage with CoreMotion parallax!
/// - Silky-smooth 60-FPS spring scratching, tickling, finger-rubbing, and nose-sneezing!
/// - Intuitive raised 3D carousel dock: medium Crown sensitivity, circular Auto-OK ring (no cursor yanking!), or 1-tap direct touch!
struct WatchMainView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var crownValue: Double = 0.0
    @State private var poppedHearts: Set<Int> = []
    @State private var burstingHearts: Set<Int> = []
    @State private var pendingTapCount: Int = 0
    @State private var pendingTapZone: PetTouchZone? = nil
    @State private var pendingTapWork: DispatchWorkItem? = nil
    @State private var dockAwakeTicks: Int = 4

    // Battery-optimized 1.0s cadence (smooth 60-FPS scratching/rubbing uses GPU springs, ZERO background 10Hz dwell timer!)
    private let animTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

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

                // Time-of-Day Dynamic 3D Atmospheric Aura (Morning Peach / Day Berry / Night Indigo, always melting to #000000 OLED black!)
                RadialGradient(
                    gradient: Gradient(stops: ambientRoomStops),
                    center: UnitPoint(x: 0.5, y: 0.44),
                    startRadius: 6,
                    endRadius: max(geo.size.width, geo.size.height) * 0.56
                )
                .edgesIgnoringSafeArea(.all)

                oledEdgeFeatherOverlay

                kawaiiRoomBody(width: contentW, height: contentH)
                    .frame(width: contentW, height: contentH)
                    .rotationEffect(.degrees(orient.degrees))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture {
                registerTap(zone: nil)
            }
            .onLongPressGesture(minimumDuration: 0.48) {
                cancelPendingTaps()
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
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            WatchStatusBarHider.hideSystemClock()
            viewModel.ensureStayAwakeSession()
            viewModel.refreshWiFiConnectivity()
            selectDockAction(.pet)
        }
        .onChange(of: viewModel.aiConfig.orientationMode) { _ in
            selectDockAction(.pet)
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                WatchStatusBarHider.hideSystemClock()
                viewModel.ensureStayAwakeSession()
                viewModel.refreshWiFiConnectivity()
            } else {
                viewModel.stopMotionSensors()
            }
        }
        .onChange(of: selectedAction) { newAction in
            dockAwakeTicks = 5
            // Living gaze: pet glances left/right toward the menu icon you scrolled to!
            if newAction.rawValue <= 1 {
                viewModel.gazeDirection = -1
            } else if newAction.rawValue >= 5 {
                viewModel.gazeDirection = 1
            } else {
                viewModel.gazeDirection = 0
            }
            if viewModel.isFeedingMode && newAction != .pet && newAction != .feed {
                viewModel.cancelSpoonFeeding()
            }
        }
        .onReceive(animTimer) { _ in
            viewModel.tickAnimationAndTime()
            if dockAwakeTicks > 0 && selectedAction == .pet {
                dockAwakeTicks -= 1
            }
            WatchStatusBarHider.hideSystemClock()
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

    private var ambientRoomStops: [Gradient.Stop] {
        let hour = Calendar.current.component(.hour, from: Date())
        if viewModel.petState.isSleeping || hour >= 20 || hour < 6 {
            // Cozy starry midnight indigo-violet
            return [
                .init(color: Color(red: 0.18, green: 0.13, blue: 0.36), location: 0.0),
                .init(color: Color(red: 0.10, green: 0.07, blue: 0.22), location: 0.46),
                .init(color: Color(red: 0.04, green: 0.02, blue: 0.09), location: 0.76),
                .init(color: Color.black, location: 0.96)
            ]
        } else if hour < 12 {
            // Warm sunrise peach-rose studio light
            return [
                .init(color: Color(red: 0.40, green: 0.18, blue: 0.26), location: 0.0),
                .init(color: Color(red: 0.25, green: 0.10, blue: 0.17), location: 0.46),
                .init(color: Color(red: 0.09, green: 0.03, blue: 0.07), location: 0.76),
                .init(color: Color.black, location: 0.96)
            ]
        } else {
            // Vibrant berry-magenta 3D plush room
            return [
                .init(color: Color(red: 0.36, green: 0.15, blue: 0.30), location: 0.0),
                .init(color: Color(red: 0.22, green: 0.09, blue: 0.19), location: 0.46),
                .init(color: Color(red: 0.08, green: 0.03, blue: 0.08), location: 0.76),
                .init(color: Color.black, location: 0.96)
            ]
        }
    }

    private func selectDockAction(_ action: WatchCarouselAction) {
        crownValue = WatchCrownMapper.crownValue(
            forIndex: action.rawValue,
            orientation: viewModel.aiConfig.orientationMode,
            count: actionCount
        )
    }

    private func cancelPendingTaps() {
        pendingTapWork?.cancel()
        pendingTapWork = nil
        pendingTapCount = 0
        pendingTapZone = nil
    }

    /// Collects consecutive taps within a crisp 0.30s window:
    /// - 1-2 taps: confirms highlighted menu option (or feeds spoon / touches pet zone!)
    /// - 3 taps:   puts pet to sleep / wakes pet up!
    /// - 4+ taps:  launches Hands-Free AI Voice Question mode!
    private func registerTap(zone: PetTouchZone?) {
        pendingTapWork?.cancel()
        pendingTapCount += 1
        if let z = zone {
            pendingTapZone = z
        }

        // Instant tactile & visual squish feedback on every tap so 0ms lag is felt!
        if pendingTapCount == 1 && viewModel.isFeedingMode {
            // In spoon-feeding mode, feed immediately on tap 1 while still counting toward 3x/4x!
            viewModel.tapSpoonFeed()
        } else {
            viewModel.playHaptic("click")
        }

        // If user already reached 4 taps, fire AI Voice Agent immediately without waiting!
        if pendingTapCount >= 4 {
            let z = pendingTapZone
            let count = pendingTapCount
            cancelPendingTaps()
            viewModel.handleResolvedTapBurst(
                tapCount: count,
                zone: z,
                selectedMenuAction: selectedAction,
                onResetMenuToPet: { selectDockAction(.pet) }
            )
            return
        }

        let capturedFirstFeedAlreadyRan = viewModel.isFeedingMode
        let work = DispatchWorkItem {
            let finalCount = pendingTapCount
            let finalZone = pendingTapZone
            pendingTapCount = 0
            pendingTapZone = nil
            pendingTapWork = nil

            // If 1 tap already fed a spoonful above, don't double-feed
            if capturedFirstFeedAlreadyRan && finalCount < 3 {
                if finalCount == 2 {
                    viewModel.tapSpoonFeed()
                }
                return
            }

            viewModel.handleResolvedTapBurst(
                tapCount: finalCount,
                zone: finalZone,
                selectedMenuAction: selectedAction,
                onResetMenuToPet: { selectDockAction(.pet) }
            )
        }
        pendingTapWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: work)
    }

    @ViewBuilder
    private var oledEdgeFeatherOverlay: some View {
        ZStack {
            VStack {
                LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .top, endPoint: .bottom)
                    .frame(height: 15)
                Spacer()
                LinearGradient(gradient: Gradient(colors: [.clear, .black]), startPoint: .top, endPoint: .bottom)
                    .frame(height: 15)
            }
            HStack {
                LinearGradient(gradient: Gradient(colors: [.black, .clear]), startPoint: .leading, endPoint: .trailing)
                    .frame(width: 15)
                Spacer()
                LinearGradient(gradient: Gradient(colors: [.clear, .black]), startPoint: .leading, endPoint: .trailing)
                    .frame(width: 15)
            }
        }
        .edgesIgnoringSafeArea(.all)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func kawaiiRoomBody(width: CGFloat, height: CGFloat) -> some View {
        let petSize = min(height * 0.70, 96)

        VStack(spacing: 0) {
            if viewModel.isFeedingMode {
                feedingProgressHeader(width: width)
            } else {
                HStack(spacing: 8) {
                    // Live Wi-Fi + AI status dot: bright mint-green = Wi-Fi & AI online, cyan = Wi-Fi online, soft pink = offline
                    Circle()
                        .fill(
                            (viewModel.wifiReachable == true && viewModel.aiConfig.isConfiguredForOnline)
                                ? Color(red: 0.45, green: 0.98, blue: 0.74)
                                : (viewModel.wifiReachable == true
                                    ? Color(red: 0.48, green: 0.86, blue: 1.0)
                                    : Color(red: 1.0, green: 0.58, blue: 0.76).opacity(0.45))
                        )
                        .frame(width: 5.5, height: 5.5)
                    Spacer()
                    CuteStatBar(value: viewModel.petState.hunger, tint: Color(red: 1.0, green: 0.58, blue: 0.76))
                    CuteStatBar(value: viewModel.petState.happiness, tint: Color(red: 1.0, green: 0.48, blue: 0.70))
                    CuteStatBar(value: viewModel.petState.energy, tint: Color(red: 1.0, green: 0.86, blue: 0.52))
                    CuteStatBar(value: viewModel.petState.hygiene, tint: Color(red: 0.64, green: 0.90, blue: 1.0))
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.top, 4)
            }

            // 3D Spatial Diorama Stage with Depth Parallax Layers!
            ZStack {
                // Depth Layer 1 (Far Background Bokeh Stars — inverse parallax)
                spatialBackgroundBokeh(width: width)

                // Depth Layer 2 (3D Perspective Glowing Floor Platform & Dynamic Contact Shadow)
                spatialFloorPedestal(petSize: petSize)

                // Fluid Iridescent "Muse" AI / Speaking Aurora Halo
                if viewModel.voicePhase != .idle || viewModel.isSpeakingActive {
                    voiceListeningHalo
                }

                // Depth Layer 3 (3D Volumetric Character with smooth 60-FPS spring transforms, live gaze & lip-sync!)
                ZStack {
                    KawaiiBunnyView(
                        species: viewModel.aiConfig.petSpecies,
                        stage: viewModel.petState.stage,
                        mood: viewModel.petState.currentMood,
                        animation: viewModel.visualAnimation,
                        frame: viewModel.spriteFrame,
                        gazeDir: viewModel.gazeDirection,
                        isTalkingOpen: viewModel.isTalkingMouthOpen,
                        size: petSize
                    )
                    .scaleEffect(
                        x: viewModel.petScale * viewModel.petSquashX,
                        y: viewModel.petScale * viewModel.petSquashY
                    )
                    .rotationEffect(.degrees(viewModel.petTiltAngle))
                    .rotation3DEffect(
                        .degrees(Double(viewModel.tiltOffsetX) * 1.15 + viewModel.petTiltAngle * 0.40),
                        axis: (x: 0.0, y: 1.0, z: 0.0)
                    )
                    .offset(x: viewModel.petOffsetX + viewModel.tiltOffsetX, y: viewModel.petBounceY - 2.0)
                    .animation(.interpolatingSpring(stiffness: 230, damping: 16), value: viewModel.petTiltAngle)
                    .animation(.interpolatingSpring(stiffness: 240, damping: 17), value: viewModel.petSquashX)
                    .animation(.interpolatingSpring(stiffness: 240, damping: 17), value: viewModel.petSquashY)
                    .animation(.interpolatingSpring(stiffness: 210, damping: 16), value: viewModel.petBounceY)
                    .animation(.easeOut(duration: 0.16), value: viewModel.tiltOffsetX)
                    .animation(.easeInOut(duration: 0.34), value: viewModel.petOffsetX)
                    .animation(.spring(response: 0.30, dampingFraction: 0.62), value: viewModel.petScale)

                    if let zone = viewModel.requestedTouchZone, !viewModel.isFeedingMode {
                        requestedZoneHighlight(zone: zone, petSize: petSize)
                            .offset(x: viewModel.petOffsetX + viewModel.tiltOffsetX, y: viewModel.petBounceY - 2.0)
                    }

                    if !viewModel.isFeedingMode {
                        petTouchZonesOverlay(petSize: petSize)
                            .offset(x: viewModel.petOffsetX + viewModel.tiltOffsetX, y: viewModel.petBounceY - 2.0)
                    }

                    if viewModel.isFeedingMode {
                        animatedSpoonOverlay
                    }

                    // Live glowing sparkle & heart trail right under the child's moving fingertip!
                    if let trail = viewModel.fingerTrailOffset {
                        ZStack {
                            Circle()
                                .fill(Color(red: 1.0, green: 0.76, blue: 0.92).opacity(0.42))
                                .frame(width: 18, height: 18)
                            KawaiiIconView(.miniHeart, size: 11)
                            KawaiiIconView(.star, size: 9)
                                .offset(x: 8, y: -7)
                        }
                        .offset(x: trail.x, y: trail.y)
                        .allowsHitTesting(false)
                    }

                    // Empathetic 3D Thought Bubble shortcut (🍎 hungry / 🫧 dirty / 🎈 play — zero text, 1-tap launch!)
                    if !viewModel.isFeedingMode && !viewModel.petState.isSleeping && viewModel.voicePhase == .idle,
                       let thought = activeThoughtBubbleAction {
                        empatheticThoughtBubble(action: thought, petSize: petSize)
                    }

                    floatingParticlesOverlay
                }

                // Depth Layer 4 (Foreground Poppable Balloon Hearts — enhanced parallax)
                ambientHeartsOverlay(width: width)

                // Cute tappable post-meal poops on the 3D floor (tap poop OR tap Bubbles icon to wash clean!)
                if viewModel.petState.poopCount > 0 && !viewModel.isFeedingMode {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            HStack(spacing: 2) {
                                ForEach(0..<min(viewModel.petState.poopCount, 3), id: \.self) { _ in
                                    KawaiiIconView(.poop, size: 18)
                                }
                            }
                            .padding(5)
                            .background(
                                Capsule()
                                    .fill(Color(red: 0.42, green: 0.90, blue: 1.0).opacity(viewModel.breathPhase ? 0.28 : 0.12))
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                viewModel.cleanPoopAndBubbleWash()
                            }
                            .padding(.trailing, 6)
                            .padding(.bottom, 1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if viewModel.isFeedingMode {
                feedingBottomStrip
            } else {
                bottomIconBar(width: width)
            }
        }
    }

    /// Far background dreamy pastel stars & soft depth bokeh (shifts opposite to tilt for 3D depth!)
    @ViewBuilder
    private func spatialBackgroundBokeh(width: CGFloat) -> some View {
        let px = -viewModel.tiltOffsetX * 0.55
        ZStack {
            Circle()
                .fill(Color(red: 0.85, green: 0.52, blue: 1.0).opacity(0.14))
                .frame(width: 26, height: 26)
                .offset(x: -width * 0.26 + px, y: -24)
            Circle()
                .fill(Color(red: 1.0, green: 0.62, blue: 0.82).opacity(0.13))
                .frame(width: 22, height: 22)
                .offset(x: width * 0.25 + px, y: -20)
            Circle()
                .fill(Color(red: 1.0, green: 0.92, blue: 0.66).opacity(viewModel.breathPhase ? 0.55 : 0.25))
                .frame(width: 3.5, height: 3.5)
                .offset(x: -width * 0.20 + px, y: -30)
            Circle()
                .fill(Color(red: 0.68, green: 0.92, blue: 1.0).opacity(viewModel.breathPhase ? 0.30 : 0.60))
                .frame(width: 3.5, height: 3.5)
                .offset(x: width * 0.21 + px, y: -28)
        }
        .animation(.easeInOut(duration: 0.65), value: viewModel.breathPhase)
        .allowsHitTesting(false)
    }

    /// 3D perspective glowing floor platform + dynamic reactive contact shadow beneath the pet!
    @ViewBuilder
    private func spatialFloorPedestal(petSize: CGFloat) -> some View {
        let floorShift = (viewModel.petOffsetX + viewModel.tiltOffsetX) * 0.45
        let shadowScale: CGFloat = max(0.72, min(1.06, 1.0 + viewModel.petBounceY * 0.025))
        ZStack {
            // Glowing 3D pastel stage rug / platform in perspective
            Ellipse()
                .fill(
                    RadialGradient(
                        gradient: Gradient(colors: [
                            Color(red: 0.78, green: 0.42, blue: 0.70).opacity(0.42),
                            Color(red: 0.44, green: 0.20, blue: 0.44).opacity(0.24),
                            Color.clear
                        ]),
                        center: .center,
                        startRadius: 4,
                        endRadius: 56
                    )
                )
                .frame(width: 112, height: 26)
                .overlay(
                    Ellipse()
                        .stroke(Color(red: 1.0, green: 0.74, blue: 0.92).opacity(0.26), lineWidth: 1.0)
                        .frame(width: 94, height: 20)
                )
                .offset(x: floorShift * 0.6, y: petSize * 0.38)

            // Dynamic 3D ground contact shadow directly under the pet's feet
            Ellipse()
                .fill(Color.black.opacity(0.48))
                .frame(width: petSize * 0.54 * shadowScale, height: 11 * shadowScale)
                .offset(x: viewModel.petOffsetX + viewModel.tiltOffsetX, y: petSize * 0.37)
                .animation(.interpolatingSpring(stiffness: 210, damping: 16), value: shadowScale)
        }
        .allowsHitTesting(false)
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
        let bob: CGFloat = viewModel.breathPhase ? -3.0 : 3.0
        KawaiiIconView(.spoon, size: 36)
            .rotationEffect(.degrees(viewModel.spoonAtMouth ? -24.0 : 12.0))
            .scaleEffect(viewModel.spoonAtMouth ? 1.14 : 1.0)
            .offset(
                x: viewModel.spoonAtMouth ? 12.0 : 48.0,
                y: viewModel.spoonAtMouth ? 6.0 : (12.0 + bob)
            )
            .animation(.spring(response: 0.24, dampingFraction: 0.66), value: viewModel.spoonAtMouth)
            .animation(.easeInOut(duration: 0.65), value: viewModel.breathPhase)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var feedingBottomStrip: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { idx in
                    let filled = viewModel.feedingProgress >= (Double(idx + 1) * 0.20 - 0.01)
                    Circle()
                        .fill(filled ? Color(red: 1.0, green: 0.62, blue: 0.80) : Color.white.opacity(0.22))
                        .frame(width: filled ? 8 : 6, height: filled ? 8 : 6)
                        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: filled)
                }
            }
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 15))
                .foregroundColor(Color.white.opacity(0.55))
                .onTapGesture {
                    viewModel.cancelSpoonFeeding()
                }
        }
        .padding(.bottom, 7)
    }

    /// Upgraded Cover-Flow 3D Carousel Dock:
    /// - Active icon pops up LARGE (21 pt inside a 27 pt glowing glass orb + circular Auto-OK countdown ring!)
    /// - 1-tap on ANY icon selects & triggers it immediately!
    /// - Swiping left/right across the dock ALSO steps options smoothly!
    @ViewBuilder
    private func bottomIconBar(width: CGFloat) -> some View {
        HStack(spacing: 3) {
            ForEach(WatchCarouselAction.allCases) { item in
                let active = (item == selectedAction)
                let needsCleanGlow = (item == .clean && viewModel.petState.poopCount > 0)
                ZStack {
                    if active {
                        Circle()
                            .fill(Color(red: 1.0, green: 0.54, blue: 0.78).opacity(0.36))
                            .frame(width: 26, height: 26)
                        Circle()
                            .stroke(
                                item != .pet ? Color(red: 1.0, green: 0.88, blue: 0.42) : Color.white.opacity(0.35),
                                lineWidth: item != .pet ? 2.0 : 1.2
                            )
                            .frame(width: 26, height: 26)
                    } else if needsCleanGlow {
                        Circle()
                            .fill(Color(red: 0.42, green: 0.90, blue: 1.0).opacity(viewModel.breathPhase ? 0.42 : 0.16))
                            .frame(width: 21, height: 21)
                    }

                    KawaiiIconView(kawaiiIconKind(for: item), size: active ? 19 : 14)
                        .opacity(active || needsCleanGlow ? 1.0 : 0.78)
                }
                .frame(width: active ? 27 : 18, height: 27)
                .offset(y: active ? -3.0 : 0.0)
                .contentShape(Rectangle())
                .onTapGesture {
                    cancelPendingTaps()
                    selectDockAction(.pet)
                    viewModel.triggerCarouselAction(item)
                }
                .animation(.spring(response: 0.24, dampingFraction: 0.68), value: active)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            Capsule()
                .fill(Color.white.opacity(isDockExpanded ? 0.11 : 0.05))
        )
        .scaleEffect(isDockExpanded ? 1.0 : 0.93)
        .opacity(isDockExpanded ? 1.0 : 0.56)
        .animation(.spring(response: 0.34, dampingFraction: 0.72), value: isDockExpanded)
        .gesture(
            DragGesture(minimumDistance: 12)
                .onEnded { val in
                    dockAwakeTicks = 5
                    let step = val.translation.width > 0 ? 1 : -1
                    let nextIdx = max(0, min(actionCount - 1, selectedAction.rawValue + step))
                    if let nextAction = WatchCarouselAction(rawValue: nextIdx) {
                        viewModel.playHaptic("click")
                        selectDockAction(nextAction)
                    }
                }
        )
        .padding(.bottom, 5)
    }

    private var isDockExpanded: Bool {
        return dockAwakeTicks > 0 || selectedAction != .pet
    }

    private var activeThoughtBubbleAction: WatchCarouselAction? {
        if viewModel.petState.poopCount > 0 || viewModel.petState.hygiene < 38.0 {
            return .clean
        }
        if viewModel.petState.hunger < 42.0 {
            return .feed
        }
        if viewModel.petState.happiness < 45.0 {
            return .miniGame
        }
        return nil
    }

    @ViewBuilder
    private func empatheticThoughtBubble(action: WatchCarouselAction, petSize: CGFloat) -> some View {
        let bob: CGFloat = viewModel.breathPhase ? -2.5 : 2.0
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: 5, height: 5)
                .offset(x: -11, y: 12)
            Circle()
                .fill(Color.white.opacity(0.26))
                .frame(width: 24, height: 22)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.45), lineWidth: 1.0)
                )
            KawaiiIconView(kawaiiIconKind(for: action), size: 13)
        }
        .offset(x: petSize * 0.42, y: -petSize * 0.34 + bob)
        .animation(.easeInOut(duration: 0.65), value: viewModel.breathPhase)
        .contentShape(Rectangle())
        .onTapGesture {
            cancelPendingTaps()
            viewModel.triggerCarouselAction(action)
        }
    }

    /// WatchOS 8 native touch-zone grid + continuous 60-FPS finger rubbing gesture!
    @ViewBuilder
    private func petTouchZonesOverlay(petSize: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                zoneHitBox(.leftEar)
                zoneHitBox(.rightEar)
            }
            .frame(height: petSize * 0.42)

            HStack(spacing: 0) {
                zoneHitBox(.leftEar)
                    .frame(width: petSize * 0.26)
                zoneHitBox(.nose)
                    .frame(width: petSize * 0.48)
                zoneHitBox(.rightEar)
                    .frame(width: petSize * 0.26)
            }
            .frame(height: petSize * 0.28)

            zoneHitBox(.tummy)
                .frame(height: petSize * 0.30)
        }
        .frame(width: petSize, height: petSize)
        .simultaneousGesture(
            DragGesture(minimumDistance: 7)
                .onChanged { val in
                    cancelPendingTaps()
                    viewModel.rubPet(
                        locationX: val.location.x,
                        locationY: val.location.y,
                        translationX: val.translation.width,
                        translationY: val.translation.height,
                        startY: val.startLocation.y,
                        petSize: petSize
                    )
                }
                .onEnded { _ in
                    viewModel.endRubPet()
                }
        )
    }

    @ViewBuilder
    private func zoneHitBox(_ zone: PetTouchZone) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
                registerTap(zone: zone)
            }
            .onLongPressGesture(minimumDuration: 0.48) {
                cancelPendingTaps()
                viewModel.hugPet()
            }
    }

    @ViewBuilder
    private func requestedZoneHighlight(zone: PetTouchZone, petSize: CGFloat) -> some View {
        let pulse: CGFloat = viewModel.breathPhase ? 1.15 : 0.88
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
        .animation(.easeInOut(duration: 0.60), value: viewModel.breathPhase)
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
        case .miniGame: return .balloonPink
        case .story: return .book
        case .chat: return .mic
        case .clean: return .bubble
        case .settings: return .gear
        }
    }

    @ViewBuilder
    private var voiceListeningHalo: some View {
        let pulseScale: CGFloat = viewModel.voicePhase == .listening
            ? (1.02 + viewModel.micLevel * 0.36)
            : (viewModel.isTalkingMouthOpen ? 1.10 : (viewModel.breathPhase ? 1.05 : 0.95))
        let auroraGradient = AngularGradient(
            gradient: Gradient(colors: [
                Color(red: 0.44, green: 0.88, blue: 1.0),
                Color(red: 0.74, green: 0.46, blue: 1.0),
                Color(red: 1.0, green: 0.48, blue: 0.78),
                Color(red: 1.0, green: 0.82, blue: 0.44),
                Color(red: 0.44, green: 0.88, blue: 1.0)
            ]),
            center: .center
        )
        ZStack {
            Circle()
                .stroke(auroraGradient, lineWidth: viewModel.voicePhase == .listening ? 3.5 : 2.2)
                .opacity(viewModel.voicePhase != .idle ? 0.65 : 0.36)
                .frame(width: 96, height: 96)
                .scaleEffect(pulseScale)
                .rotationEffect(.degrees(viewModel.breathPhase ? 35.0 : -35.0))
            Circle()
                .stroke(auroraGradient, lineWidth: 1.6)
                .opacity(viewModel.voicePhase != .idle ? 0.35 : 0.18)
                .frame(width: 112, height: 112)
                .scaleEffect(pulseScale * 1.06)
                .rotationEffect(.degrees(viewModel.breathPhase ? -45.0 : 45.0))
            if viewModel.voicePhase == .listening {
                KawaiiIconView(.mic, size: 18)
                    .offset(x: 44, y: -32)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: pulseScale)
        .animation(.easeInOut(duration: 1.0), value: viewModel.breathPhase)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func ambientHeartsOverlay(width: CGFloat) -> some View {
        let bob: CGFloat = viewModel.breathPhase ? -2.5 : 2.5
        let fgParallax = viewModel.tiltOffsetX * 0.35
        ZStack {
            poppableBalloonHeart(id: 0, kind: .heart, size: 17, x: -width * 0.36 + fgParallax, y: -16 + bob)
            poppableBalloonHeart(id: 1, kind: .heart, size: 13, x: -width * 0.38 + fgParallax, y: 14 - bob)
            if !viewModel.isFeedingMode {
                poppableBalloonHeart(id: 2, kind: .heart, size: 18, x: width * 0.36 + fgParallax, y: -18 - bob)
                poppableBalloonHeart(id: 3, kind: .heart, size: 13, x: width * 0.38 + fgParallax, y: 12 + bob)
            }
        }
        .animation(.easeInOut(duration: 0.65), value: viewModel.breathPhase)
    }

    @ViewBuilder
    private func poppableBalloonHeart(id: Int, kind: KawaiiIconKind, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        let isPopped = poppedHearts.contains(id)
        let isBursting = burstingHearts.contains(id)
        ZStack {
            if isBursting {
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

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
            burstingHearts.remove(id)
        }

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
                KawaiiIconView(.bubble, size: 19)
                    .offset(x: -32, y: lift)
                KawaiiIconView(.bubble, size: 23)
                    .offset(x: 26, y: lift - 8)
                KawaiiIconView(.bubble, size: 16)
                    .offset(x: 4, y: lift + 8)
                KawaiiIconView(.bubble, size: 14)
                    .offset(x: -14, y: 12)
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
