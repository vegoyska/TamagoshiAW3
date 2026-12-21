import Foundation
import SwiftUI
import WatchKit
import AVFoundation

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

    private let syncManager = WatchSyncManager.shared
    private let voiceRecorder = WatchVoiceRecorder()
    private var nextStoryIndex: Int = 0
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
        // One-time v1.7 orientation lock to landscapeLeft (-90 deg = Digital Crown at bottom-right)
        let v17OrientKey = "tamagoshi_v17_force_landscapeLeft"
        if !UserDefaults.standard.bool(forKey: v17OrientKey) {
            UserDefaults.standard.set(true, forKey: v17OrientKey)
            loadedConfig.orientationMode = .landscapeLeft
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
        ensureStayAwakeSession()
    }

    public func ensureStayAwakeSession() {
        WatchKeepAwakeManager.shared.ensureActive()
    }

    private func primaryVoiceEffect(forHug: Bool = false) -> KawaiiSoundEffect {
        switch aiConfig.petSpecies {
        case .kitty:  return forHug ? .kittyPurr : .kittyMeow
        case .bunny:  return .bunnyChirp
        case .turtle: return .turtleBoop
        }
    }

    private static func statusFromConfig(_ config: AIConfig) -> AIServiceStatus {
        return config.isConfiguredForOnline
            ? .okOnline(providerLabel: config.activeProviderShortLabel)
            : .unconfigured
    }

    private func applyIncomingConfig(_ newConfig: AIConfig) {
        var merged = newConfig
        // Preserve Watch's current orientation unless user explicitly changed it on phone after v1.7
        if UserDefaults.standard.bool(forKey: "tamagoshi_v17_force_landscapeLeft")
            && newConfig.orientationMode == .landscapeRight
            && aiConfig.orientationMode == .landscapeLeft {
            merged.orientationMode = .landscapeLeft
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
            let res = await performAIChatRequest(
                config: cfg,
                petState: state,
                history: [],
                userMessage: "Powiedz jednym miłym słowem, że działasz!"
            )
            self.aiStatus = res.status
            self.playHaptic(res.isFromAI ? "success" : "failure")
            completion("[\(res.status.badgeText)] \(res.replyText)")
        }
    }

    public func tickAnimationAndTime() {
        tickCounter += 1
        spriteFrame = (spriteFrame + 1) % 2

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
            } else if visualAnimation == .hugging || visualAnimation == .petting || visualAnimation == .sendingHearts {
                petBounceY = (animTicksRemaining % 2 == 0) ? -6.0 : 0.0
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

        // Spontaneous cute behavior while idle!
        idleTicksSinceInteraction += 1

        // Gentle walking around the pastel room
        if petState.stage != .egg && !petState.isHibernating && tickCounter % 2 == 0 {
            let nextX = petOffsetX + (walkDirection * 5.0)
            if nextX > 22.0 {
                walkDirection = -1.0
            } else if nextX < -22.0 {
                walkDirection = 1.0
            } else {
                petOffsetX = nextX
            }
            petBounceY = (spriteFrame == 0) ? -2.0 : 0.0
        }

        // Cute blinking every ~6 seconds
        if tickCounter % 10 == 0 {
            visualAnimation = .blinking
        } else {
            visualAnimation = .idle
        }

        // Every ~18 seconds (28 ticks * 0.65s) of idle, spontaneously knock on the glass OR send hearts to the child!
        if voicePhase == .idle && !petState.isHibernating && !showChatSheet && !showMiniGameSheet && !showSettingsSheet && idleTicksSinceInteraction >= 28 {
            idleTicksSinceInteraction = 0
            petOffsetX = 0.0
            if Bool.random() {
                // Run right up to the glass and knock!
                triggerVisualReaction(.knocking, effect: .knock, ticks: 6, scale: 1.28)
                playHaptic("notification")
                if aiConfig.ttsEnabled {
                    let knockClip = Bool.random() ? "voice_knock_1" : "voice_knock_2"
                    SpeechHelper.shared.playEffectAndVoiceClip(
                        .glassKnock,
                        clipName: knockClip,
                        fallbackText: "Puk, puk! Pobawisz się ze mną?",
                        enabled: true,
                        delaySeconds: 0.34
                    )
                }
            } else {
                // Send flying hearts to the 6-year-old!
                triggerVisualReaction(.sendingHearts, effect: .hearts, ticks: 6, scale: 1.16)
                playHaptic("success")
                if aiConfig.ttsEnabled {
                    SpeechHelper.shared.playEffectAndVoiceClip(
                        primaryVoiceEffect(forHug: false),
                        clipName: "voice_hearts",
                        fallbackText: "Wysyłam Ci wielkie, różowe serduszko!",
                        enabled: true,
                        delaySeconds: 0.40
                    )
                }
            }
        }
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
    }

    public func triggerCarouselAction(_ action: WatchCarouselAction) {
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
            applyPetAction(.feed)
            triggerVisualReaction(.eating, effect: .cupcakes, ticks: 6, scale: 1.14)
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
            applyPetAction(.clean)
            triggerVisualReaction(.bathing, effect: .bubbles, ticks: 6, scale: 1.12)
        case .settings:
            showSettingsSheet = true
        }
    }

    /// Double-tap toggles sleep <-> awake (the only manual way to sleep/wake the pet).
    public func handleDoubleTapSleepToggle() {
        idleTicksSinceInteraction = 0
        petOffsetX = 0.0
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
            visualAnimation = .sleeping
            floatingEffect = .sleepZzz
            animTicksRemaining = 0
            petScale = 1.0
            playHaptic("notification")
            SpeechHelper.shared.playEffectAndVoiceClip(.lullaby, clipName: "voice_sleep", fallbackText: "Dobranoc, słodkich snów!", enabled: aiConfig.ttsEnabled, delaySeconds: 0.50)
        } else {
            triggerVisualReaction(.sendingHearts, effect: .stars, ticks: 6, scale: 1.18)
            playHaptic("directionUp")
            SpeechHelper.shared.playEffectAndVoiceClip(.wakeChime, clipName: "voice_wake", fallbackText: "Dzień dobry! Już nie śpię!", enabled: aiConfig.ttsEnabled, delaySeconds: 0.46)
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
        if petState.isHibernating {
            applyPetAction(.revive)
            triggerVisualReaction(.hugging, effect: .bigHugHearts, ticks: 8, scale: 1.32)
        } else if petState.isSleeping {
            playHaptic("click")
        } else {
            applyPetAction(.hug)
            triggerVisualReaction(.hugging, effect: .bigHugHearts, ticks: 8, scale: 1.32)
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
        guard !trimmed.isEmpty, !isSendingAI else { return }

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

    public func toggleCrownAutoConfirm() {
        aiConfig.crownAutoConfirm.toggle()
        PetPersistence.saveConfig(aiConfig)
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
        case .bunny: updated.petSpecies = .turtle
        case .turtle: updated.petSpecies = .kitty
        case .kitty: updated.petSpecies = .bunny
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
            greeting = "Miau! Cześć, jestem Kicia Kocia!"
        }
        SpeechHelper.shared.playEffectAndVoiceClip(primaryVoiceEffect(forHug: false), clipName: helloClip, fallbackText: greeting, enabled: aiConfig.ttsEnabled, delaySeconds: 0.40)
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
