import Foundation
import SwiftUI
import WatchKit
import AVFoundation
import CoreMotion

public enum WatchCarouselAction: Int, CaseIterable, Identifiable {
    case pet = 0
    case feed = 1
    case miniGame = 2
    case story = 3
    case chat = 4
    case clean = 5
    case settings = 6

    public var id: Int { return rawValue }

    public var icon: String {
        switch self {
        case .pet: return "💖"
        case .feed: return "🍎"
        case .miniGame: return "⭐"
        case .story: return "📖"
        case .chat: return "🎙️"
        case .clean: return "🫧"
        case .settings: return "⚙️"
        }
    }

    public var titlePL: String {
        switch self {
        case .pet: return "Głaszcz"
        case .feed: return "Karm"
        case .miniGame: return "Gra"
        case .story: return "Bajka"
        case .chat: return "Zapytaj"
        case .clean: return "Kąpiel"
        case .settings: return "AI/Wi-Fi"
        }
    }
}

public enum VoiceInteractionPhase: Equatable {
    case idle
    case prompting
    case listening
    case thinking
}

public enum FloatingEffectKind: Equatable {
    case none
    case hearts
    case bigHugHearts
    case cupcakes
    case bubbles
    case knock
    case sleepZzz
    case stars
    case sneezePuff
}

/// Keeps Tamagoshi active in the foreground on Apple Watch Series 3 (watchOS 8)
/// so the watch stays on the pet instead of dropping back to the clock face.
private final class WatchKeepAwakeManager: NSObject, WKExtendedRuntimeSessionDelegate {
    static let shared = WatchKeepAwakeManager()
    private var session: WKExtendedRuntimeSession?

    func ensureActive() {
        if let existing = session, existing.state == .running || existing.state == .scheduled {
            return
        }
        let newSession = WKExtendedRuntimeSession()
        newSession.delegate = self
        newSession.start()
        session = newSession
    }

    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        // Active foreground keep-awake session running
    }

    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        // Renew cleanly on next interaction
    }

    func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: Error?
    ) {
        if session === extendedRuntimeSession {
            session = nil
        }
    }
}

/// Native watchOS 8 in-place microphone recorder (no system dictation modal!)
/// Records 16 kHz mono AAC (.m4a) with automatic post-speech silence detection and hard 5.5s cap.
private final class WatchVoiceRecorder: NSObject {
    private var recorder: AVAudioRecorder?
    private var meterTimer: Timer?
    private var recordURL: URL?
    private var startedAt: Date = Date()
    private var detectedSpeech: Bool = false
    private var lastVoiceAt: Date = Date()
    private var onLevel: ((CGFloat) -> Void)?
    private var onFinish: ((Data?) -> Void)?

    func start(
        maxDuration: TimeInterval = 5.5,
        onLevel: @escaping (CGFloat) -> Void,
        onFinish: @escaping (Data?) -> Void
    ) {
        stopInternal(deliverResult: false)
        self.onLevel = onLevel
        self.onFinish = onFinish

        let session = AVAudioSession.sharedInstance()
        session.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard granted else {
                    self.finishWith(data: nil)
                    return
                }
                do {
                    try session.setCategory(.playAndRecord, mode: .default, options: [])
                    try session.setActive(true)
                    let url = FileManager.default.temporaryDirectory.appendingPathComponent("tamagoshi_voice_q.m4a")
                    try? FileManager.default.removeItem(at: url)
                    let settings: [String: Any] = [
                        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                        AVSampleRateKey: 16000.0,
                        AVNumberOfChannelsKey: 1,
                        AVEncoderBitRateKey: 24000,
                        AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
                    ]
                    let rec = try AVAudioRecorder(url: url, settings: settings)
                    rec.isMeteringEnabled = true
                    guard rec.prepareToRecord(), rec.record() else {
                        self.finishWith(data: nil)
                        return
                    }
                    self.recorder = rec
                    self.recordURL = url
                    self.startedAt = Date()
                    self.lastVoiceAt = Date()
                    self.detectedSpeech = false

                    self.meterTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] _ in
                        self?.pollMeters(maxDuration: maxDuration)
                    }
                } catch {
                    self.finishWith(data: nil)
                }
            }
        }
    }

    func stopNow() {
        stopInternal(deliverResult: true)
    }

    private func pollMeters(maxDuration: TimeInterval) {
        guard let rec = recorder, rec.isRecording else {
            stopInternal(deliverResult: true)
            return
        }
        rec.updateMeters()
        let power = rec.averagePower(forChannel: 0) // -160 .. 0 dB
        let normalized = CGFloat(max(0.0, min(1.0, (power + 48.0) / 42.0)))
        onLevel?(normalized)

        let now = Date()
        let elapsed = now.timeIntervalSince(startedAt)
        if power > -34.0 {
            detectedSpeech = true
            lastVoiceAt = now
        }

        // Auto-stop after 1.3s of quiet once child spoke, or after hard cap
        if (detectedSpeech && elapsed >= 1.5 && now.timeIntervalSince(lastVoiceAt) >= 1.3) || elapsed >= maxDuration {
            stopInternal(deliverResult: true)
        }
    }

    private func stopInternal(deliverResult: Bool) {
        meterTimer?.invalidate()
        meterTimer = nil
        let url = recordURL
        if let rec = recorder {
            rec.stop()
        }
        recorder = nil
        recordURL = nil

        // Switch audio session cleanly back to loud speaker playback
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        if deliverResult {
            let data = url.flatMap { try? Data(contentsOf: $0) }
            finishWith(data: data)
        } else {
            onFinish = nil
            onLevel = nil
        }
    }

    private func finishWith(data: Data?) {
        let cb = onFinish
        onFinish = nil
        onLevel = nil
        cb?(data)
    }
}

/// Ultra-low-power 5 Hz Accelerometer-only listener (NO Gyroscope = ~15x less battery drain on Series 3!).
/// Separates gravity via low-pass filter (alpha = 0.78) and linear shake acceleration via high-pass residual.
private final class WatchMotionSensorManager {
    private let motionManager = CMMotionManager()
    private var isRunning: Bool = false
    private var needsBaseline = true
    private var gravX: Double = 0.0
    private var gravY: Double = 0.0
    private var gravZ: Double = -1.0

    func start(
        onSample: @escaping (Double, Double, Double, Double, Double) -> Void
    ) {
        guard !isRunning, motionManager.isAccelerometerAvailable else { return }
        isRunning = true
        needsBaseline = true
        motionManager.accelerometerUpdateInterval = 0.20 // 5 Hz battery-saver rate
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let a = data?.acceleration else { return }
            if self.needsBaseline {
                self.gravX = a.x
                self.gravY = a.y
                self.gravZ = a.z
                self.needsBaseline = false
            }
            let alpha = 0.78
            self.gravX = alpha * self.gravX + (1.0 - alpha) * a.x
            self.gravY = alpha * self.gravY + (1.0 - alpha) * a.y
            self.gravZ = alpha * self.gravZ + (1.0 - alpha) * a.z
            let userX = a.x - self.gravX
            let userY = a.y - self.gravY
            let userZ = a.z - self.gravZ
            onSample(self.gravX, self.gravY, userX, userY, userZ)
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        motionManager.stopAccelerometerUpdates()
    }
}

/// Brief 4-second microphone airflow detector for blowing soap bubbles during bath mode!
private final class WatchBlowDetector {
    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var loudTicks: Int = 0
    private var startedAt: Date = Date()
    private var onBlow: (() -> Void)?

    func start(duration: TimeInterval = 4.0, onBlow: @escaping () -> Void) {
        stop()
        self.onBlow = onBlow
        let session = AVAudioSession.sharedInstance()
        guard session.recordPermission == .granted else { return }
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("tamagoshi_blow.m4a")
            try? FileManager.default.removeItem(at: url)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 16000.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 16000
            ]
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.isMeteringEnabled = true
            guard rec.prepareToRecord(), rec.record() else { return }
            recorder = rec
            loudTicks = 0
            startedAt = Date()
            timer = Timer.scheduledTimer(withTimeInterval: 0.10, repeats: true) { [weak self] _ in
                self?.poll(maxDuration: duration)
            }
        } catch {
            stop()
        }
    }

    private func poll(maxDuration: TimeInterval) {
        guard let rec = recorder, rec.isRecording else {
            stop()
            return
        }
        rec.updateMeters()
        let power = rec.averagePower(forChannel: 0)
        if power > -24.0 {
            loudTicks += 1
            if loudTicks >= 3 {
                let cb = onBlow
                stop()
                cb?()
                return
            }
        } else {
            loudTicks = max(0, loudTicks - 1)
        }
        if Date().timeIntervalSince(startedAt) >= maxDuration {
            stop()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        onBlow = nil
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }
}

@MainActor
public final class WatchGameViewModel: ObservableObject {
    @Published public var petState: PetState
    @Published public var aiConfig: AIConfig
    @Published public var aiStatus: AIServiceStatus = .unconfigured
    @Published public var speechBubble: String = "Cześć! Pogłaszcz mnie!"
    @Published public var chatHistory: [ChatTurn] = []
    @Published public var isSendingAI: Bool = false
    @Published public var spriteFrame: Int = 0
    @Published public var showChatSheet: Bool = false
    @Published public var showMiniGameSheet: Bool = false
    @Published public var showSettingsSheet: Bool = false

    // Cute live animation states for 6-year-old interaction (no text needed!)
    @Published public var visualAnimation: PetVisualAnimation = .idle
    @Published public var floatingEffect: FloatingEffectKind = .none
    @Published public var effectPulse: Bool = false
    @Published public var petOffsetX: CGFloat = 0.0
    @Published public var petBounceY: CGFloat = 0.0
    @Published public var petScale: CGFloat = 1.0
    @Published public var voicePhase: VoiceInteractionPhase = .idle
    @Published public var micLevel: CGFloat = 0.0

    // Interactive body touch-zone requests ("Podrap mnie po lewym uszku / prawym / nosku / brzuszku!")
    @Published public var requestedTouchZone: PetTouchZone? = nil

    // Interactive spoon-feeding mode with animated spoon & feeding progress bar!
    @Published public var isFeedingMode: Bool = false
    @Published public var feedingProgress: Double = 0.0
    @Published public var spoonAtMouth: Bool = false

    // Subtle real-time tilt offset from CoreMotion accelerometer
    @Published public var tiltOffsetX: CGFloat = 0.0

    // Continuous smooth 60-FPS plush 3D squash/stretch & head-wiggle channels (zero choppy frame jumps!)
    @Published public var petTiltAngle: Double = 0.0
    @Published public var petSquashX: CGFloat = 1.0
    @Published public var petSquashY: CGFloat = 1.0
    @Published public var breathPhase: Bool = false

    // Live Watch Wi-Fi reachability indicator (green when standalone 2.4 GHz Wi-Fi is online!)
    @Published public var wifiReachable: Bool? = nil
    @Published public var wifiLatencyNote: String = "Sprawdzam Wi-Fi..."

    // Muse-style Living Companion channels: real-time lip-sync, eye gaze (-1/0/+1), and 2D finger sparkle trail!
    @Published public var isTalkingMouthOpen: Bool = false
    @Published public var isSpeakingActive: Bool = false
    @Published public var gazeDirection: Int = 0
    @Published public var fingerTrailOffset: CGPoint? = nil

    private let syncManager = WatchSyncManager.shared
    private let voiceRecorder = WatchVoiceRecorder()
    private let motionManager = WatchMotionSensorManager()
    private let blowDetector = WatchBlowDetector()
    private var motionClassifier = WatchMotionClassifier()
    private var wiggleGeneration: Int = 0
    private var isWigglingActive: Bool = false
    private var postMealPoopWork: DispatchWorkItem?
    private var lastRubSoundAt: Date = .distantPast
    private var nextStoryIndex: Int = 0
    private var nextIdlePromptIndex: Int = 0
    private var feedingIdleTicks: Int = 0
    private var animTicksRemaining: Int = 0
    private var idleTicksSinceInteraction: Int = 0
    private var walkDirection: CGFloat = 1.0
    private var tickCounter: Int = 0

    public init() {
        var loadedState = PetPersistence.loadState()
        // Never wake up stuck in auto-sleep; only explicit double-tap sleeps the pet!
        loadedState.isSleeping = false
        TamagoshiEngine.advanceTime(state: &loadedState, now: Date())
        PetPersistence.saveState(loadedState)
        self.petState = loadedState

        var loadedConfig = PetPersistence.loadConfig()
        // One-time v1.8 software 180-deg flip lock to landscapeLeft (-90 deg = Digital Crown at bottom-right!)
        let v18OrientKey = "tamagoshi_v18_force_landscapeLeft"
        if !UserDefaults.standard.bool(forKey: v18OrientKey) {
            UserDefaults.standard.set(true, forKey: v18OrientKey)
            loadedConfig.orientationMode = .landscapeLeft
            PetPersistence.saveConfig(loadedConfig)
        }
        // v1.9: Menu selection confirmed by tapping screen (no surprise Crown auto-fire!)
        let v19TapMenuKey = "tamagoshi_v19_tap_to_confirm_menu"
        if !UserDefaults.standard.bool(forKey: v19TapMenuKey) {
            UserDefaults.standard.set(true, forKey: v19TapMenuKey)
            loadedConfig.crownAutoConfirm = false
            PetPersistence.saveConfig(loadedConfig)
        }
        self.aiConfig = loadedConfig
        self.aiStatus = Self.statusFromConfig(loadedConfig)
        self.visualAnimation = .idle

        syncManager.onConfigReceived = { [weak self] newConfig in
            Task { @MainActor in
                self?.applyIncomingConfig(newConfig)
            }
        }
        syncManager.activate()
        syncManager.requestConfigFromPhone(completion: nil)
        syncManager.pushPetStateToPhone(loadedState)
        wireSpeechLipSync()
        ensureStayAwakeSession()
        refreshWiFiConnectivity()
    }

    private func wireSpeechLipSync() {
        SpeechHelper.shared.onMouthOpenChanged = { [weak self] isOpen in
            Task { @MainActor in
                guard let self = self else { return }
                self.isTalkingMouthOpen = isOpen
                if isOpen && !self.isWigglingActive && !self.petState.isSleeping {
                    self.petBounceY = -2.2
                } else if !isOpen && !self.isWigglingActive {
                    self.petBounceY = 0.0
                }
            }
        }
        SpeechHelper.shared.onSpeakingActiveChanged = { [weak self] active in
            Task { @MainActor in
                self?.isSpeakingActive = active
                if !active {
                    self?.isTalkingMouthOpen = false
                }
            }
        }
    }

    public func refreshWiFiConnectivity() {
        Task {
            let res = await TamagoshiAIClient.probeWiFiConnectivity()
            self.wifiReachable = res.reachable
            self.wifiLatencyNote = res.notePL
        }
    }

    public func ensureStayAwakeSession() {
        WatchKeepAwakeManager.shared.ensureActive()
        if !petState.isSleeping {
            startMotionSensors()
        }
    }

    public func startMotionSensors() {
        motionManager.start { [weak self] gx, gy, ax, ay, az in
            Task { @MainActor in
                self?.handleMotionSample(gx: gx, gy: gy, ax: ax, ay: ay, az: az)
            }
        }
    }

    public func stopMotionSensors() {
        motionManager.stop()
        motionClassifier = WatchMotionClassifier()
        blowDetector.stop()
        tiltOffsetX = 0.0
    }

    private func handleMotionSample(gx: Double, gy: Double, ax: Double, ay: Double, az: Double) {
        guard !showChatSheet, !showMiniGameSheet, !showSettingsSheet,
              voicePhase == .idle, !isFeedingMode,
              !petState.isHibernating else {
            tiltOffsetX = 0.0
            return
        }

        let orient = aiConfig.orientationMode
        let aligned = WatchMotionClassifier.screenAlignedGravity(gx: gx, gy: gy, orientation: orient)
        if !petState.isSleeping && requestedTouchZone == nil {
            let targetTilt = CGFloat(max(-14.0, min(14.0, aligned.horizontal * 16.0)))
            tiltOffsetX = tiltOffsetX * 0.7 + targetTilt * 0.3
            if abs(aligned.horizontal) > 0.40 && fingerTrailOffset == nil {
                gazeDirection = aligned.horizontal > 0 ? 1 : -1
            }
        } else {
            tiltOffsetX = 0.0
        }

        guard let event = motionClassifier.processSample(
            gx: gx, gy: gy, ax: ax, ay: ay, az: az,
            orientation: orient,
            now: Date()
        ) else {
            return
        }

        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        requestedTouchZone = nil

        switch event {
        case .shake:
            guard !petState.isSleeping else { return }
            triggerVisualReaction(.dizzy, effect: .stars, ticks: 7, scale: 1.18)
            playHaptic("notification")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .giggle,
                clipName: "voice_motion_shake",
                fallbackText: "Ojej, ale mną potrząsasz! Aż mi się zakręciło w główce!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 0.56
            )

        case .upsideDown:
            guard !petState.isSleeping else { return }
            triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 7, scale: 1.16)
            playHaptic("directionUp")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .giggle,
                clipName: "voice_motion_upside_down",
                fallbackText: "Ojej, wiszę do góry nogami! Ale śmiesznie!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 0.56
            )

        case .gentleRock:
            guard !petState.isSleeping, petState.stage != .egg else { return }
            var updated = petState
            updated.isSleeping = true
            petState = updated
            PetPersistence.saveState(updated)
            syncManager.pushPetStateToPhone(updated)
            stopMotionSensors() // Save battery while sleeping!
            visualAnimation = .sleeping
            floatingEffect = .sleepZzz
            animTicksRemaining = 0
            petScale = 1.0
            playHaptic("notification")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .lullaby,
                clipName: "voice_motion_rock",
                fallbackText: "Ale przyjemnie mnie kołyszesz. Dobranoc!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 0.54
            )
        }
    }

    /// Plays a warm tactile 3-beat "lub-dub... lub-dub..." heartbeat via Apple Watch Taptic Engine when hugging!
    public func playHeartbeatHaptic() {
        let beats: [Double] = [0.0, 0.68, 1.36]
        for start in beats {
            DispatchQueue.main.asyncAfter(deadline: .now() + start) {
                WKInterfaceDevice.current().play(.click)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + start + 0.15) {
                WKInterfaceDevice.current().play(.directionUp)
            }
        }
    }

    private func primaryVoiceEffect(forHug: Bool = false) -> KawaiiSoundEffect {
        switch aiConfig.petSpecies {
        case .kitty:  return forHug ? .kittyPurr : .kittyMeow
        case .bunny:  return .bunnyChirp
        case .turtle: return .turtleBoop
        case .tracee: return .traceeChirp
        }
    }

    private static func statusFromConfig(_ config: AIConfig) -> AIServiceStatus {
        return config.isConfiguredForOnline
            ? .okOnline(providerLabel: config.activeProviderShortLabel)
            : .unconfigured
    }

    private func applyIncomingConfig(_ newConfig: AIConfig) {
        var merged = newConfig
        // Preserve Watch's -90 deg software rotation unless explicitly changed after v1.8
        if UserDefaults.standard.bool(forKey: "tamagoshi_v18_force_landscapeLeft")
            && newConfig.orientationMode == .landscapeRight
            && aiConfig.orientationMode == .landscapeLeft {
            merged.orientationMode = .landscapeLeft
        }
        if UserDefaults.standard.bool(forKey: "tamagoshi_v19_tap_to_confirm_menu") {
            merged.crownAutoConfirm = aiConfig.crownAutoConfirm
        }
        aiConfig = merged
        aiStatus = Self.statusFromConfig(merged)
        PetPersistence.saveConfig(merged)
        triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 5, scale: 1.15)
        playHaptic("success")
    }

    public func pullConfigFromPhone(completion: ((Bool) -> Void)? = nil) {
        syncManager.requestConfigFromPhone { ok in
            completion?(ok)
        }
    }

    public func switchWatchProvider(_ preset: AIProviderPreset) {
        var updated = aiConfig
        updated.applyPreset(preset)
        aiConfig = updated
        aiStatus = Self.statusFromConfig(updated)
        PetPersistence.saveConfig(updated)
        playHaptic(updated.isConfiguredForOnline ? "success" : "failure")
    }

    public func cycleNetworkMode() {
        var updated = aiConfig
        switch updated.networkMode {
        case .directWiFi:
            updated.networkMode = .autoWiFiThenPhone
        case .autoWiFiThenPhone:
            updated.networkMode = .phoneRelayFirst
        case .phoneRelayFirst:
            updated.networkMode = .directWiFi
        }
        updated.preferIPhoneRelay = (updated.networkMode == .phoneRelayFirst)
        aiConfig = updated
        PetPersistence.saveConfig(updated)
        playHaptic("click")
    }

    public func cycleOrientationMode() {
        var updated = aiConfig
        switch updated.orientationMode {
        case .landscapeRight:
            updated.orientationMode = .landscapeLeft
        case .landscapeLeft:
            updated.orientationMode = .portrait
        case .portrait:
            updated.orientationMode = .landscapeRight
        }
        aiConfig = updated
        PetPersistence.saveConfig(updated)
        playHaptic("click")
    }

    public func testDirectAIConnection(completion: @escaping (String) -> Void) {
        let cfg = aiConfig
        let state = petState
        Task {
            let wifi = await TamagoshiAIClient.probeWiFiConnectivity()
            self.wifiReachable = wifi.reachable
            self.wifiLatencyNote = wifi.notePL
            if !wifi.reachable && cfg.networkMode == .directWiFi {
                self.playHaptic("failure")
                completion("❌ \(wifi.notePL)")
                return
            }
            let res = await performAIChatRequest(
                config: cfg,
                petState: state,
                history: [],
                userMessage: "Powiedz jednym miłym słowem po polsku, że działasz!"
            )
            self.aiStatus = res.status
            self.playHaptic(res.isFromAI ? "success" : "failure")
            completion("\(wifi.notePL) | [\(res.status.badgeText)] \(res.replyText)")
        }
    }

    public func tickAnimationAndTime() {
        tickCounter += 1
        spriteFrame = (spriteFrame + 1) % 2
        breathPhase.toggle()

        // Smooth living plush breathing when not in a rapid wiggle
        if !isWigglingActive && !isFeedingMode {
            petSquashX = breathPhase ? 1.025 : 0.985
            petSquashY = breathPhase ? 0.980 : 1.025
        }

        var updated = petState
        TamagoshiEngine.advanceTime(state: &updated, now: Date())
        if updated != petState {
            petState = updated
            PetPersistence.saveState(updated)
        }

        if petState.isSleeping {
            visualAnimation = .sleeping
            floatingEffect = .sleepZzz
            petOffsetX = 0.0
            petBounceY = (spriteFrame == 0) ? 0.0 : 2.0
            petScale = 1.0
            effectPulse.toggle()
            return
        }

        // Active reaction animation countdown
        if animTicksRemaining > 0 {
            animTicksRemaining -= 1
            effectPulse.toggle()
            if visualAnimation == .knocking {
                // Playful knock-knock motion & double haptic tap on glass!
                petBounceY = (animTicksRemaining % 2 == 0) ? -4.0 : 2.0
                if animTicksRemaining == 5 || animTicksRemaining == 3 {
                    playHaptic("click")
                }
            } else if visualAnimation == .hugging || visualAnimation == .petting || visualAnimation == .sendingHearts || visualAnimation == .scratchLeftEar || visualAnimation == .scratchRightEar {
                petBounceY = (animTicksRemaining % 2 == 0) ? -6.0 : 0.0
            } else if visualAnimation == .sneezing {
                petBounceY = (animTicksRemaining % 2 == 0) ? -5.0 : 4.0
            } else if visualAnimation == .eating || visualAnimation == .bathing {
                petBounceY = (animTicksRemaining % 2 == 0) ? -3.0 : 1.0
            }

            if animTicksRemaining == 0 {
                visualAnimation = .idle
                floatingEffect = .none
                petBounceY = 0.0
                petScale = 1.0
            }
            return
        }

        // Auto-exit spoon-feeding mode gently if child pauses for >14s
        if isFeedingMode {
            petOffsetX = 0.0
            gazeDirection = spoonAtMouth ? 0 : 1 // Pet looks eagerly right at the spoon!
            feedingIdleTicks += 1
            if feedingIdleTicks >= 22 {
                cancelSpoonFeeding()
            }
            return
        }

        // Occasional living eye-gaze curiosity while awake & idle
        if fingerTrailOffset == nil {
            if tickCounter % 7 == 0 {
                gazeDirection = (walkDirection > 0) ? 1 : -1
            } else if tickCounter % 4 == 0 {
                gazeDirection = 0
            }
        }

        // Spontaneous cute behavior while idle!
        idleTicksSinceInteraction += 1

        // Gentle walking around the pastel room (stay centered while asking for a specific ear/nose scratch!)
        if requestedTouchZone == nil && petState.stage != .egg && !petState.isHibernating && tickCounter % 2 == 0 {
            let nextX = petOffsetX + (walkDirection * 5.0)
            if nextX > 22.0 {
                walkDirection = -1.0
            } else if nextX < -22.0 {
                walkDirection = 1.0
            } else {
                petOffsetX = nextX
            }
            petBounceY = (spriteFrame == 0) ? -2.0 : 0.0
        } else if requestedTouchZone != nil {
            petOffsetX = 0.0
        }

        // Cute blinking every ~6 seconds
        if tickCounter % 10 == 0 {
            visualAnimation = .blinking
        } else {
            visualAnimation = .idle
        }

        // Every ~15 seconds (24 ticks * 0.65s) of idle, ask the child for an interactive touch (ear/nose/tummy), knock, or send hearts!
        if voicePhase == .idle && !petState.isHibernating && !showChatSheet && !showMiniGameSheet && !showSettingsSheet && idleTicksSinceInteraction >= 24 {
            idleTicksSinceInteraction = 0
            petOffsetX = 0.0
            let promptSlot = nextIdlePromptIndex % 6
            nextIdlePromptIndex += 1
            switch promptSlot {
            case 0:
                askForTouchZone(.leftEar)
            case 1:
                askForTouchZone(.nose)
            case 2:
                askForTouchZone(.rightEar)
            case 3:
                // Run right up to the glass and knock!
                requestedTouchZone = nil
                triggerVisualReaction(.knocking, effect: .knock, ticks: 6, scale: 1.28)
                playHaptic("notification")
                if aiConfig.ttsEnabled {
                    let knockClip = Bool.random() ? "voice_knock_1" : "voice_knock_2"
                    SpeechHelper.shared.playEffectAndVoiceClip(
                        .glassKnock,
                        clipName: knockClip,
                        fallbackText: "Hej! Jesteś tam? Pobawisz się ze mną?",
                        enabled: true,
                        delaySeconds: 0.36
                    )
                }
            case 4:
                askForTouchZone(.tummy)
            default:
                // Send flying hearts to the 6-year-old!
                requestedTouchZone = nil
                triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.16)
                playHaptic("success")
                if aiConfig.ttsEnabled {
                    SpeechHelper.shared.playEffectAndVoiceClip(
                        primaryVoiceEffect(forHug: false),
                        clipName: "voice_hearts",
                        fallbackText: "Wysyłam Ci wielkie, różowe serduszko!",
                        enabled: true,
                        delaySeconds: 0.42
                    )
                }
            }
        }
    }

    private func askForTouchZone(_ zone: PetTouchZone) {
        requestedTouchZone = zone
        petOffsetX = 0.0
        triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 5, scale: 1.10)
        playHaptic("directionUp")
        let clip: String
        let fallback: String
        switch zone {
        case .leftEar:
            clip = "voice_ask_left_ear"
            fallback = "Podrap mnie po lewym uszku, proszę!"
        case .rightEar:
            clip = "voice_ask_right_ear"
            fallback = "Podrap mnie po prawym uszku, proszę!"
        case .nose:
            clip = "voice_ask_nose"
            fallback = "Podrap mnie delikatnie po nosku!"
        case .tummy:
            clip = "voice_ask_tummy"
            fallback = "Połaskocz mnie troszkę po brzuszku!"
        }
        SpeechHelper.shared.playEffectAndVoiceClip(
            primaryVoiceEffect(forHug: false),
            clipName: clip,
            fallbackText: fallback,
            enabled: aiConfig.ttsEnabled,
            delaySeconds: 0.42
        )
    }

    private func triggerVisualReaction(
        _ anim: PetVisualAnimation,
        effect: FloatingEffectKind,
        ticks: Int,
        scale: CGFloat = 1.12
    ) {
        visualAnimation = anim
        floatingEffect = effect
        animTicksRemaining = ticks
        petScale = scale
        effectPulse.toggle()
        startSmoothReactionWiggle(for: anim)
    }

    /// Drives silky-smooth 60-FPS SwiftUI spring oscillations (9 Hz) during scratching, tickling, sneezing & hugging!
    private func startSmoothReactionWiggle(for anim: PetVisualAnimation) {
        wiggleGeneration += 1
        let gen = wiggleGeneration

        let totalSteps: Int
        let baseAngle: Double
        let swingAngle: Double
        switch anim {
        case .scratchLeftEar:
            totalSteps = 10
            baseAngle = -8.0
            swingAngle = 4.5
        case .scratchRightEar:
            totalSteps = 10
            baseAngle = 8.0
            swingAngle = 4.5
        case .petting, .hugging, .dizzy:
            totalSteps = 10
            baseAngle = 0.0
            swingAngle = 7.5
        case .sneezing:
            isWigglingActive = true
            petTiltAngle = -6.0
            petSquashX = 0.93
            petSquashY = 1.09
            petBounceY = -5.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
                guard let self = self, self.wiggleGeneration == gen else { return }
                self.petTiltAngle = 5.0
                self.petSquashX = 1.10
                self.petSquashY = 0.90
                self.petBounceY = 5.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) { [weak self] in
                guard let self = self, self.wiggleGeneration == gen else { return }
                self.isWigglingActive = false
                self.petTiltAngle = 0.0
                self.petSquashX = 1.0
                self.petSquashY = 1.0
                self.petBounceY = 0.0
            }
            return
        default:
            isWigglingActive = false
            petTiltAngle = 0.0
            return
        }

        isWigglingActive = true
        for step in 1...totalSteps {
            let delay = Double(step) * 0.11
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self = self, self.wiggleGeneration == gen else { return }
                if step >= totalSteps || self.animTicksRemaining == 0 {
                    self.isWigglingActive = false
                    self.petTiltAngle = 0.0
                    self.petSquashX = 1.0
                    self.petSquashY = 1.0
                    self.petBounceY = 0.0
                    return
                }
                let even = (step % 2 == 0)
                let dir: Double = even ? 1.0 : -1.0
                self.petTiltAngle = baseAngle + dir * swingAngle
                self.petSquashX = even ? 1.05 : 0.96
                self.petSquashY = even ? 0.96 : 1.05
                self.petBounceY = even ? -4.5 : 0.5
            }
        }
    }

    /// Real-time 60-FPS 2D Mochi/Origami elastic direct-manipulation physics + finger sparkle trail!
    public func rubPet(
        locationX: CGFloat,
        locationY: CGFloat,
        translationX: CGFloat,
        translationY: CGFloat,
        startY: CGFloat,
        petSize: CGFloat
    ) {
        guard !isFeedingMode, voicePhase == .idle, !petState.isSleeping, !petState.isHibernating else { return }
        idleTicksSinceInteraction = 0
        let clampedX = max(-26.0, min(26.0, translationX))
        let clampedY = max(-22.0, min(22.0, translationY))
        petTiltAngle = Double(clampedX) * 0.52

        // 2D elastic mochi deformation: pulling up stretches taller, pushing down squishes chubby & wide!
        let stretchY = 1.0 - (clampedY / 160.0)
        let stretchX = 1.0 + (clampedY / 190.0) + abs(clampedX) / 420.0
        petSquashX = max(0.88, min(1.14, stretchX))
        petSquashY = max(0.88, min(1.14, stretchY))

        // Eyes follow the child's fingertip!
        let relX = locationX - (petSize * 0.5)
        gazeDirection = relX < -10 ? -1 : (relX > 10 ? 1 : 0)
        fingerTrailOffset = CGPoint(
            x: max(-petSize * 0.45, min(petSize * 0.45, relX)),
            y: max(-petSize * 0.45, min(petSize * 0.45, locationY - petSize * 0.5))
        )

        visualAnimation = (startY < petSize * 0.45)
            ? (clampedX < 0 ? .scratchLeftEar : .scratchRightEar)
            : .petting
        floatingEffect = .hearts

        let now = Date()
        if now.timeIntervalSince(lastRubSoundAt) >= 1.35 {
            lastRubSoundAt = now
            playHaptic("click")
            let isEar = startY < petSize * 0.45
            SpeechHelper.shared.playEffect(isEar ? .earBliss : .giggle, enabled: aiConfig.ttsEnabled)
            effectPulse.toggle()
        }
    }

    public func endRubPet() {
        guard !isFeedingMode else { return }
        petTiltAngle = 0.0
        petSquashX = 1.0
        petSquashY = 1.0
        gazeDirection = 0
        fingerTrailOffset = nil
        if animTicksRemaining == 0 {
            visualAnimation = .idle
            floatingEffect = .none
        }
        var updated = petState
        updated.happiness = min(100.0, updated.happiness + 4.0)
        updated.xp += 2
        petState = updated
        PetPersistence.saveState(updated)
    }

    public func triggerCarouselAction(_ action: WatchCarouselAction) {
        if isFeedingMode && action != .pet && action != .feed {
            cancelSpoonFeeding()
        }
        idleTicksSinceInteraction = 0
        if action == .settings {
            playHaptic("click")
            showSettingsSheet = true
            return
        }

        if petState.isHibernating {
            applyPetAction(.revive)
            return
        }

        switch action {
        case .pet:
            tapPet()
        case .feed:
            startSpoonFeeding()
        case .story:
            tellFairytaleStory()
        case .chat:
            startInPlaceVoiceQuestion()
        case .miniGame:
            if petState.stage == .egg {
                applyPetAction(.play)
                triggerVisualReaction(.petting, effect: .stars, ticks: 5, scale: 1.15)
            } else if petState.isSleeping {
                playHaptic("failure")
                SpeechHelper.shared.speak("Jeszcze chwilkę śpię!", enabled: aiConfig.ttsEnabled)
            } else if petState.energy < 15.0 {
                playHaptic("failure")
                SpeechHelper.shared.speak("Jestem śpiący, połóż mnie spać!", enabled: aiConfig.ttsEnabled)
            } else {
                playHaptic("click")
                showMiniGameSheet = true
            }
        case .clean:
            cleanPoopAndBubbleWash()
        case .settings:
            showSettingsSheet = true
        }
    }

    /// Double-tap toggles sleep <-> awake (the only manual way to sleep/wake the pet).
    public func handleDoubleTapSleepToggle() {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        requestedTouchZone = nil
        if isFeedingMode {
            cancelSpoonFeeding()
            return
        }
        if petState.isHibernating {
            applyPetAction(.revive)
            triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.20)
            return
        }
        var updated = petState
        if updated.stage == .egg {
            // Egg wakes up with hearts on double tap too
            applyPetAction(.pet)
            triggerVisualReaction(.petting, effect: .hearts, ticks: 5, scale: 1.18)
            return
        }
        updated.isSleeping.toggle()
        petState = updated
        PetPersistence.saveState(updated)
        syncManager.pushPetStateToPhone(updated)

        if updated.isSleeping {
            stopMotionSensors() // Pause accelerometer while sleeping to save Watch battery!
            visualAnimation = .sleeping
            floatingEffect = .sleepZzz
            animTicksRemaining = 0
            petScale = 1.0
            playHaptic("notification")
            SpeechHelper.shared.playEffectAndVoiceClip(.lullaby, clipName: "voice_sleep", fallbackText: "Dobranoc, słodkich snów!", enabled: aiConfig.ttsEnabled, delaySeconds: 0.50)
        } else {
            startMotionSensors()
            triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 6, scale: 1.18)
            playHaptic("directionUp")
            SpeechHelper.shared.playEffectAndVoiceClip(.wakeChime, clipName: "voice_wake", fallbackText: "Dzień dobry! Już nie śpię!", enabled: aiConfig.ttsEnabled, delaySeconds: 0.46)
        }
    }

    /// Unified multi-tap dispatcher:
    /// - 4+ taps -> Wakes pet if needed & starts Hands-Free AI Voice Assistant immediately!
    /// - 3 taps  -> Toggles Sleep <-> Wake (completely isolated from normal 1-2x taps!)
    /// - 1-2 taps -> Feeds spoon or touches pet body zone.
    public func handleResolvedTapBurst(
        tapCount: Int,
        zone: PetTouchZone?,
        onResetMenuToPet: () -> Void
    ) {
        switch MultiTapResolver.resolve(tapCount: tapCount) {
        case .startAIVoiceAgent:
            guard voicePhase == .idle, !isSendingAI else { return }
            if isFeedingMode {
                cancelSpoonFeeding()
            }
            if petState.isHibernating {
                applyPetAction(.revive)
            } else if petState.isSleeping {
                var st = petState
                st.isSleeping = false
                petState = st
                PetPersistence.saveState(st)
                startMotionSensors()
            }
            onResetMenuToPet()
            startInPlaceVoiceQuestion()

        case .toggleSleep:
            handleDoubleTapSleepToggle()

        case .confirmMenuOrTouchPet:
            if isFeedingMode {
                tapSpoonFeed()
                return
            }
            if voicePhase == .listening {
                playHaptic("click")
                voiceRecorder.stopNow()
                return
            }
            if let z = zone {
                touchPetZone(z)
            } else {
                tapPet()
            }
        }
    }

    /// Called automatically when the watch display dims / enters inactive or background phase.
    public func enterSleepOnScreenDim() {
        guard !petState.isHibernating, petState.stage != .egg else { return }
        if !petState.isSleeping {
            var updated = petState
            updated.isSleeping = true
            petState = updated
            PetPersistence.saveState(updated)
        }
        visualAnimation = .sleeping
        floatingEffect = .sleepZzz
        animTicksRemaining = 0
        petOffsetX = 0.0
        petBounceY = 0.0
        petScale = 1.0
        SpeechHelper.shared.stop()
    }

    public func tapPet() {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        if isFeedingMode {
            tapSpoonFeed()
            return
        }
        if voicePhase == .listening {
            // Tapping early stops listening and sends the question immediately!
            playHaptic("click")
            voiceRecorder.stopNow()
            return
        }
        if voicePhase != .idle {
            return
        }
        if petState.isHibernating {
            applyPetAction(.revive)
            triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.20)
        } else if petState.isSleeping {
            // While sleeping, only double-tap wakes the pet up; single tap gently purrs in sleep.
            playHaptic("click")
        } else if visualAnimation == .knocking {
            applyPetAction(.hug)
            triggerVisualReaction(.hugging, effect: .bigHugHearts, ticks: 7, scale: 1.30)
        } else {
            applyPetAction(.pet)
            triggerVisualReaction(.petting, effect: .hearts, ticks: 5, scale: 1.16)
        }
    }

    public func hugPet() {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        requestedTouchZone = nil
        if isFeedingMode {
            cancelSpoonFeeding()
        }
        if petState.isHibernating {
            applyPetAction(.revive)
            triggerVisualReaction(.hugging, effect: .bigHugHearts, ticks: 8, scale: 1.32)
        } else if petState.isSleeping {
            playHaptic("click")
        } else {
            applyPetAction(.hug)
            triggerVisualReaction(.hugging, effect: .bigHugHearts, ticks: 8, scale: 1.32)
            playHeartbeatHaptic()
        }
    }

    /// Interactive body touch-zone handler (Left Ear, Right Ear, Nose -> Sneeze!, Tummy).
    public func touchPetZone(_ zone: PetTouchZone) {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0

        if isFeedingMode {
            tapSpoonFeed()
            return
        }
        if voicePhase == .listening {
            playHaptic("click")
            voiceRecorder.stopNow()
            return
        }
        if voicePhase != .idle {
            return
        }
        if petState.isHibernating {
            applyPetAction(.revive)
            triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.20)
            return
        }
        if petState.isSleeping {
            playHaptic("click")
            return
        }
        if petState.stage == .egg {
            applyPetAction(.pet)
            triggerVisualReaction(.petting, effect: .hearts, ticks: 5, scale: 1.16)
            return
        }

        let fulfilledRequest = (requestedTouchZone == zone)
        if fulfilledRequest {
            requestedTouchZone = nil
        }

        var updated = petState
        updated.happiness = min(100.0, updated.happiness + (fulfilledRequest ? 12.0 : 6.0))
        updated.xp += (fulfilledRequest ? 6 : 3)
        petState = updated
        PetPersistence.saveState(updated)
        syncManager.pushPetStateToPhone(updated)

        switch zone {
        case .leftEar:
            triggerVisualReaction(.scratchLeftEar, effect: fulfilledRequest ? .bigHugHearts : .hearts, ticks: 6, scale: 1.14)
            playHaptic("success")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .earBliss,
                clipName: "voice_thanks_left_ear",
                fallbackText: "Ale przyjemnie! Bardzo dziękuję za podrapanie po lewym uszku!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 0.95
            )

        case .rightEar:
            triggerVisualReaction(.scratchRightEar, effect: fulfilledRequest ? .bigHugHearts : .hearts, ticks: 6, scale: 1.14)
            playHaptic("success")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .earBliss,
                clipName: "voice_thanks_right_ear",
                fallbackText: "Cudownie! Dziękuję, że podrapałaś mnie po prawym uszku!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 0.95
            )

        case .nose:
            // Touching the nose ALWAYS triggers the adorable sneeze animation + real recorded baby sneeze sound!
            triggerVisualReaction(.sneezing, effect: .sneezePuff, ticks: 6, scale: 1.18)
            playHaptic("notification")
            let sneezeClip = Bool.random() ? "voice_nose_sneeze_1" : "voice_nose_sneeze_2"
            SpeechHelper.shared.playEffectAndVoiceClip(
                .sneeze,
                clipName: sneezeClip,
                fallbackText: "Ojej, ale mnie zakręciło w nosku! Na zdrowie dla mnie!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 1.05
            )

        case .tummy:
            triggerVisualReaction(.petting, effect: fulfilledRequest ? .bigHugHearts : .hearts, ticks: 6, scale: 1.16)
            playHaptic("success")
            SpeechHelper.shared.playEffectAndVoiceClip(
                .giggle,
                clipName: "voice_thanks_tummy",
                fallbackText: "Ale przyjemnie mnie łaskoczesz po brzuszku! Dziękuję!",
                enabled: aiConfig.ttsEnabled,
                delaySeconds: 1.25
            )
        }
    }

    /// Cleans any poops on screen and washes the pet with sparkling soap bubbles (+ optional mic blow burst!).
    public func cleanPoopAndBubbleWash() {
        postMealPoopWork?.cancel()
        postMealPoopWork = nil
        idleTicksSinceInteraction = 0
        requestedTouchZone = nil
        applyPetAction(.clean)
        triggerVisualReaction(.bathing, effect: .bubbles, ticks: 8, scale: 1.14)

        blowDetector.start(duration: 4.0) { [weak self] in
            Task { @MainActor in
                guard let self = self, self.voicePhase == .idle else { return }
                self.idleTicksSinceInteraction = 0
                self.triggerVisualReaction(.bathing, effect: .bubbles, ticks: 8, scale: 1.22)
                self.playHaptic("success")
                SpeechHelper.shared.playEffectAndVoiceClip(
                    .bubbles,
                    clipName: "voice_blow_bubbles",
                    fallbackText: "Ale pięknie dmuchasz! Bąbelki fruwają wszędzie!",
                    enabled: self.aiConfig.ttsEnabled,
                    delaySeconds: 0.44
                )
            }
        }
    }

    /// Schedules a cute post-meal poop ~7s after finishing spoon-feeding so the child can clean & wash with bubbles!
    private func schedulePostMealPoop() {
        postMealPoopWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self = self,
                      !self.isFeedingMode,
                      !self.petState.isSleeping,
                      !self.petState.isHibernating,
                      self.voicePhase == .idle else {
                    return
                }
                var st = self.petState
                st.poopCount = min(3, st.poopCount + 1)
                st.hygiene = max(15.0, st.hygiene - 30.0)
                self.petState = st
                PetPersistence.saveState(st)
                self.syncManager.pushPetStateToPhone(st)

                self.playHaptic("notification")
                self.triggerVisualReaction(.petting, effect: .stars, ticks: 5, scale: 1.08)
                SpeechHelper.shared.playEffectAndVoiceClip(
                    .turtleBoop,
                    clipName: "voice_made_poop",
                    fallbackText: "Ojej, po tym jedzonku zrobiłem kupkę! Trzeba posprzątać i umyć mnie bąbelkami.",
                    enabled: self.aiConfig.ttsEnabled,
                    delaySeconds: 0.42
                )
            }
        }
        postMealPoopWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 7.0, execute: work)
    }

    /// Starts interactive spoon-feeding mode right on the main pet stage with a glowing progress bar!
    public func startSpoonFeeding() {
        idleTicksSinceInteraction = 0
        feedingIdleTicks = 0
        petOffsetX = 0.0
        requestedTouchZone = nil

        if petState.stage == .egg {
            applyPetAction(.feed)
            triggerVisualReaction(.petting, effect: .stars, ticks: 5, scale: 1.16)
            return
        }
        if petState.isSleeping {
            var updated = petState
            updated.isSleeping = false
            petState = updated
            PetPersistence.saveState(updated)
        }

        isFeedingMode = true
        spoonAtMouth = false
        // Always give 4-5 joyful spoonfuls to reach 100%!
        feedingProgress = 0.0
        visualAnimation = .idle
        floatingEffect = .none
        petScale = 1.06
        playHaptic("directionUp")
        SpeechHelper.shared.playVoiceClip(
            "voice_feed_start",
            fallbackText: "Nakarm mnie łyżeczką, klikaj w ekran!",
            enabled: aiConfig.ttsEnabled
        )
    }

    /// One tap during spoon-feeding sends the spoon in an arc into the pet's mouth and fills the progress bar!
    public func tapSpoonFeed() {
        guard isFeedingMode, !spoonAtMouth else { return }
        idleTicksSinceInteraction = 0
        feedingIdleTicks = 0
        spoonAtMouth = true
        playHaptic("click")
        SpeechHelper.shared.playEffect(.munch, enabled: aiConfig.ttsEnabled)
        triggerVisualReaction(.eating, effect: .cupcakes, ticks: 4, scale: 1.16)

        let nextProgress = min(1.0, feedingProgress + 0.20)
        feedingProgress = nextProgress

        var updated = petState
        updated.hunger = min(100.0, updated.hunger + 18.0)
        updated.happiness = min(100.0, updated.happiness + 3.0)
        updated.xp += 2
        petState = updated
        PetPersistence.saveState(updated)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { [weak self] in
            guard let self = self else { return }
            self.spoonAtMouth = false
            if self.feedingProgress >= 1.0 && self.isFeedingMode {
                var fullState = self.petState
                fullState.hunger = 100.0
                fullState.happiness = min(100.0, fullState.happiness + 8.0)
                fullState.xp += 5
                self.petState = fullState
                PetPersistence.saveState(fullState)
                self.syncManager.pushPetStateToPhone(fullState)

                self.triggerVisualReaction(.sendingHearts, effect: .bigHugHearts, ticks: 8, scale: 1.22)
                self.playHaptic("success")
                SpeechHelper.shared.playEffectAndVoiceClip(
                    .wakeChime,
                    clipName: "voice_feed_full",
                    fallbackText: "Mój brzuszek jest już pełny! Bardzo Ci dziękuję!",
                    enabled: self.aiConfig.ttsEnabled,
                    delaySeconds: 0.45
                )
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.55) { [weak self] in
                    self?.isFeedingMode = false
                    self?.feedingProgress = 0.0
                    self?.schedulePostMealPoop()
                }
            }
        }
    }

    public func cancelSpoonFeeding() {
        isFeedingMode = false
        spoonAtMouth = false
        feedingProgress = 0.0
        feedingIdleTicks = 0
        syncManager.pushPetStateToPhone(petState)
    }

    /// Rewards popping one of the floating background balloon hearts!
    public func rewardHeartPop() {
        idleTicksSinceInteraction = 0
        var updated = petState
        updated.happiness = min(100.0, updated.happiness + 1.5)
        petState = updated
        PetPersistence.saveState(updated)
        if animTicksRemaining == 0 && !petState.isSleeping && !isFeedingMode {
            petBounceY = -3.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
                if self?.animTicksRemaining == 0 {
                    self?.petBounceY = 0.0
                }
            }
        }
    }

    public func finishMiniGame(score: Int) {
        showMiniGameSheet = false
        idleTicksSinceInteraction = 0
        applyPetAction(.miniGameScore(score))
        triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 6, scale: 1.18)
    }

    public func applyPetAction(_ action: PetAction) {
        var updated = petState
        let outcome = TamagoshiEngine.perform(action, state: &updated, now: Date())
        petState = updated
        PetPersistence.saveState(updated)
        syncManager.pushPetStateToPhone(updated)

        speechBubble = outcome.reactionTextPL
        playHaptic(outcome.hapticKind)

        // Pair realistic cute animal/cartoon sound effect with studio fairytale Polish voice clip!
        let fx: KawaiiSoundEffect
        let clip: String
        switch action {
        case .feed:
            fx = .munch
            clip = Bool.random() ? "voice_feed_1" : "voice_feed_2"
        case .clean:
            fx = .bubbles
            clip = Bool.random() ? "voice_clean_1" : "voice_clean_2"
        case .hug:
            fx = primaryVoiceEffect(forHug: true)
            clip = ["voice_hug_1", "voice_hug_2", "voice_hug_3"].randomElement() ?? "voice_hug_1"
        case .pet:
            fx = primaryVoiceEffect(forHug: false)
            clip = ["voice_pet_1", "voice_pet_2", "voice_pet_3", "voice_pet_4"].randomElement() ?? "voice_pet_1"
        case .revive:
            fx = .wakeChime
            clip = "voice_wake"
        case .miniGameScore:
            fx = .wakeChime
            clip = "voice_win"
        case .play:
            fx = primaryVoiceEffect(forHug: false)
            clip = "voice_pet_2"
        case .toggleSleep:
            fx = updated.isSleeping ? .lullaby : .wakeChime
            clip = updated.isSleeping ? "voice_sleep" : "voice_wake"
        }
        SpeechHelper.shared.playEffectAndVoiceClip(fx, clipName: clip, fallbackText: outcome.reactionTextPL, enabled: aiConfig.ttsEnabled, delaySeconds: 0.38)
    }

    public func sendUserMessage(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSendingAI, voicePhase == .idle else { return }

        idleTicksSinceInteraction = 0
        var updated = petState
        TamagoshiEngine.advanceTime(state: &updated, now: Date())
        petState = updated

        let snapshotHistory = chatHistory
        let userTurn = ChatTurn(role: "user", text: trimmed, isFromAI: false)
        appendHistory(userTurn)
        isSendingAI = true
        aiStatus = .loading
        playHaptic("click")

        let currentConfig = aiConfig
        let currentState = petState

        Task {
            let finalResult = await performAIChatRequest(
                config: currentConfig,
                petState: currentState,
                history: snapshotHistory,
                userMessage: trimmed
            )

            self.isSendingAI = false
            self.aiStatus = finalResult.status
            self.speechBubble = finalResult.replyText

            if finalResult.moodDelta != 0 {
                var moodState = self.petState
                TamagoshiEngine.applyMoodDelta(finalResult.moodDelta, state: &moodState)
                self.petState = moodState
                PetPersistence.saveState(moodState)
                self.syncManager.pushPetStateToPhone(moodState)
            }

            let assistantTurn = ChatTurn(
                role: "assistant",
                text: finalResult.replyText,
                isFromAI: finalResult.isFromAI
            )
            self.appendHistory(assistantTurn)
            self.playHaptic(finalResult.isFromAI ? "success" : "notification")
            self.triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.18)
            SpeechHelper.shared.speak(finalResult.replyText, enabled: self.aiConfig.ttsEnabled)
        }
    }

    private func performAIChatRequest(
        config: AIConfig,
        petState: PetState,
        history: [ChatTurn],
        userMessage: String
    ) async -> AIExchangeResult {
        switch config.networkMode {
        case .directWiFi:
            return await TamagoshiAIClient.sendChat(
                config: config,
                petState: petState,
                history: history,
                userMessage: userMessage,
                session: TamagoshiAIClient.directWiFiSession
            )

        case .autoWiFiThenPhone:
            let direct = await TamagoshiAIClient.sendChat(
                config: config,
                petState: petState,
                history: history,
                userMessage: userMessage,
                session: TamagoshiAIClient.directWiFiSession
            )
            if direct.isFromAI || !config.isConfiguredForOnline {
                return direct
            }
            if let relayed = await syncManager.relayAIRequestToPhone(
                config: config,
                petState: petState,
                history: history,
                userMessage: userMessage
            ) {
                return relayed
            }
            return direct

        case .phoneRelayFirst:
            if config.isConfiguredForOnline,
               let relayed = await syncManager.relayAIRequestToPhone(
                config: config,
                petState: petState,
                history: history,
                userMessage: userMessage
               ) {
                return relayed
            }
            return await TamagoshiAIClient.sendChat(
                config: config,
                petState: petState,
                history: history,
                userMessage: userMessage,
                session: TamagoshiAIClient.directWiFiSession
            )
        }
    }

    public func toggleTTS() {
        aiConfig.ttsEnabled.toggle()
        PetPersistence.saveConfig(aiConfig)
        if !aiConfig.ttsEnabled {
            SpeechHelper.shared.stop()
        }
        playHaptic("click")
    }


    /// Tells one of 8 rotating Polish fairytale mini-stories & riddles right on the pet screen!
    public func tellFairytaleStory() {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        let stories = [
            "voice_story_1", "voice_story_2", "voice_story_3", "voice_story_4",
            "voice_story_5", "voice_story_6", "voice_story_7", "voice_story_8"
        ]
        let clip = stories[nextStoryIndex % stories.count]
        nextStoryIndex = (nextStoryIndex + 1) % stories.count

        triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 22, scale: 1.12)
        playHaptic("success")
        SpeechHelper.shared.playEffectAndVoiceClip(
            primaryVoiceEffect(forHug: false),
            clipName: clip,
            fallbackText: "Posłuchaj bajeczki!",
            enabled: aiConfig.ttsEnabled,
            delaySeconds: 0.42
        )
    }

    /// Magical hands-free voice Q&A right on the main pet screen (NEVER leaves the pet screen!):
    /// 1) Pet asks "Słucham Cię! O co chcesz zapytać?"
    /// 2) Records Watch microphone in-place with glowing violet listening aura (auto-stops on silence)
    /// 3) Sends audio directly to Gemini multimodal API over Wi-Fi and speaks the answer aloud!
    public func startInPlaceVoiceQuestion() {
        guard !isSendingAI else { return }
        blowDetector.stop()
        guard voicePhase == .idle else {
            if voicePhase == .listening {
                voiceRecorder.stopNow()
            }
            return
        }
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
        voicePhase = .prompting
        micLevel = 0.0
        triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 12, scale: 1.14)
        playHaptic("directionUp")

        SpeechHelper.shared.playVoiceClip(
            "voice_ask_prompt",
            fallbackText: "Słucham Cię! O co chcesz zapytać?",
            enabled: aiConfig.ttsEnabled
        ) { [weak self] in
            Task { @MainActor in
                self?.beginMicCapture()
            }
        }
    }

    private func beginMicCapture() {
        guard voicePhase == .prompting else { return }
        voicePhase = .listening
        playHaptic("click")

        voiceRecorder.start(
            maxDuration: 5.5,
            onLevel: { [weak self] lvl in
                Task { @MainActor in
                    self?.micLevel = lvl
                }
            },
            onFinish: { [weak self] audioData in
                Task { @MainActor in
                    self?.handleRecordedQuestion(audioData)
                }
            }
        )
    }

    private func handleRecordedQuestion(_ audioData: Data?) {
        micLevel = 0.0
        guard let data = audioData, data.count > 400 else {
            voicePhase = .idle
            playHaptic("failure")
            SpeechHelper.shared.playVoiceClip(
                "voice_knock_2",
                fallbackText: "Nie usłyszałem dobrze, spróbujmy jeszcze raz!",
                enabled: aiConfig.ttsEnabled
            )
            return
        }

        voicePhase = .thinking
        triggerVisualReaction(.idle, effect: .stars, ticks: 12, scale: 1.06)
        playHaptic("click")
        SpeechHelper.shared.playVoiceClip(
            "voice_thinking",
            fallbackText: "Hmm, już myślę!",
            enabled: aiConfig.ttsEnabled
        )

        let cfg = aiConfig
        let state = petState
        Task {
            let result = await TamagoshiAIClient.sendAudioChat(
                config: cfg,
                petState: state,
                audioData: data,
                mimeType: "audio/mp4",
                session: TamagoshiAIClient.directWiFiSession
            )
            self.voicePhase = .idle
            self.aiStatus = result.status
            self.speechBubble = result.replyText
            if result.moodDelta != 0 {
                var moodState = self.petState
                TamagoshiEngine.applyMoodDelta(result.moodDelta, state: &moodState)
                self.petState = moodState
                PetPersistence.saveState(moodState)
                self.syncManager.pushPetStateToPhone(moodState)
            }
            self.triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 8, scale: 1.18)
            self.playHaptic(result.isFromAI ? "success" : "notification")
            SpeechHelper.shared.speak(result.replyText, enabled: self.aiConfig.ttsEnabled)
        }
    }

    public func togglePetSpecies() {
        var updated = aiConfig
        switch updated.petSpecies {
        case .bunny:  updated.petSpecies = .turtle
        case .turtle: updated.petSpecies = .kitty
        case .kitty:  updated.petSpecies = .tracee
        case .tracee: updated.petSpecies = .bunny
        }
        aiConfig = updated
        PetPersistence.saveConfig(updated)

        var state = petState
        state.name = updated.petSpecies.defaultNamePL
        petState = state
        PetPersistence.saveState(state)

        triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.18)
        playHaptic("success")
        let helloClip: String
        let greeting: String
        switch updated.petSpecies {
        case .bunny:
            helloClip = "voice_hello_bunny"
            greeting = "Cześć! Jestem króliczek Puszek!"
        case .turtle:
            helloClip = "voice_hello_turtle"
            greeting = "Cześć! Jestem żółwik Tuptuś!"
        case .kitty:
            helloClip = "voice_hello_kitty"
            greeting = "Cześć! Jestem Kicia Kocia! Pobawisz się ze mną?"
        case .tracee:
            helloClip = "voice_hello_tracee"
            greeting = "Cześć! Jestem Trejsi, mały pajączek robocik Spajdiego!"
        }
        SpeechHelper.shared.playEffectAndVoiceClip(primaryVoiceEffect(forHug: false), clipName: helloClip, fallbackText: greeting, enabled: aiConfig.ttsEnabled, delaySeconds: 0.44)
    }

    public func speakLastReply() {
        SpeechHelper.shared.speak(speechBubble, enabled: true)
    }

    private func appendHistory(_ turn: ChatTurn) {
        chatHistory.append(turn)
        if chatHistory.count > TamagoshiAIClient.maxHistoryCount {
            chatHistory.removeFirst(chatHistory.count - TamagoshiAIClient.maxHistoryCount)
        }
    }

    public func playHaptic(_ kind: String) {
        let device = WKInterfaceDevice.current()
        switch kind {
        case "success": device.play(.success)
        case "failure": device.play(.failure)
        case "notification": device.play(.notification)
        case "directionUp": device.play(.directionUp)
        default: device.play(.click)
        }
    }
}
