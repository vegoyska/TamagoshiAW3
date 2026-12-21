import Foundation
import SwiftUI
import WatchKit

public enum WatchCarouselAction: Int, CaseIterable, Identifiable {
    case pet = 0
    case feed = 1
    case chat = 2
    case miniGame = 3
    case clean = 4
    case sleep = 5
    case settings = 6

    public var id: Int { return rawValue }

    public var icon: String {
        switch self {
        case .pet: return "🐾"
        case .feed: return "🍖"
        case .chat: return "🎙️"
        case .miniGame: return "🎮"
        case .clean: return "🧼"
        case .sleep: return "💤"
        case .settings: return "⚙️"
        }
    }

    public var titlePL: String {
        switch self {
        case .pet: return "Głaszcz"
        case .feed: return "Karm"
        case .chat: return "AI Czat"
        case .miniGame: return "Gra"
        case .clean: return "Sprzątaj"
        case .sleep: return "Sen"
        case .settings: return "AI/Wi-Fi"
        }
    }
}

@MainActor
public final class WatchGameViewModel: ObservableObject {
    @Published public var petState: PetState
    @Published public var aiConfig: AIConfig
    @Published public var aiStatus: AIServiceStatus = .unconfigured
    @Published public var speechBubble: String = "Pik! Kręć koronką lub tapnij mnie!"
    @Published public var chatHistory: [ChatTurn] = []
    @Published public var isSendingAI: Bool = false
    @Published public var spriteFrame: Int = 0
    @Published public var showChatSheet: Bool = false
    @Published public var showMiniGameSheet: Bool = false
    @Published public var showSettingsSheet: Bool = false

    private let syncManager = WatchSyncManager.shared

    public init() {
        var loadedState = PetPersistence.loadState()
        TamagoshiEngine.advanceTime(state: &loadedState, now: Date())
        PetPersistence.saveState(loadedState)
        self.petState = loadedState

        let loadedConfig = PetPersistence.loadConfig()
        self.aiConfig = loadedConfig
        self.aiStatus = Self.statusFromConfig(loadedConfig)

        syncManager.onConfigReceived = { [weak self] newConfig in
            Task { @MainActor in
                self?.applyIncomingConfig(newConfig)
            }
        }
        syncManager.activate()
        syncManager.requestConfigFromPhone(completion: nil)
        syncManager.pushPetStateToPhone(loadedState)
    }

    private static func statusFromConfig(_ config: AIConfig) -> AIServiceStatus {
        return config.isConfiguredForOnline
            ? .okOnline(providerLabel: config.activeProviderShortLabel)
            : .unconfigured
    }

    private func applyIncomingConfig(_ newConfig: AIConfig) {
        aiConfig = newConfig
        aiStatus = Self.statusFromConfig(newConfig)
        PetPersistence.saveConfig(newConfig)
        speechBubble = "Załadowano AI: \(newConfig.activeProviderShortLabel) (\(newConfig.networkMode.shortBadgePL))!"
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
        speechBubble = updated.isConfiguredForOnline
            ? "Przełączono na \(updated.activeProviderShortLabel)!"
            : "Brak klucza dla \(preset.title) — wpisz w apce iPhone."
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
                userMessage: "Powiedz jednym słowem: działam!"
            )
            self.aiStatus = res.status
            self.playHaptic(res.isFromAI ? "success" : "failure")
            completion("[\(res.status.badgeText)] \(res.replyText)")
        }
    }

    public func tickAnimationAndTime() {
        spriteFrame = (spriteFrame + 1) % 2
        var updated = petState
        TamagoshiEngine.advanceTime(state: &updated, now: Date())
        if updated != petState {
            petState = updated
            PetPersistence.saveState(updated)
        }
    }

    public func triggerCarouselAction(_ action: WatchCarouselAction) {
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
            applyPetAction(.pet)
        case .feed:
            applyPetAction(.feed)
        case .chat:
            playHaptic("click")
            showChatSheet = true
        case .miniGame:
            if petState.stage == .egg {
                applyPetAction(.play)
            } else if petState.isSleeping {
                speechBubble = "Śpię! Obudź mnie najpierw."
                playHaptic("failure")
            } else if petState.energy < 15.0 {
                speechBubble = "Za mało energii na grę!"
                playHaptic("failure")
            } else {
                playHaptic("click")
                showMiniGameSheet = true
            }
        case .clean:
            applyPetAction(.clean)
        case .sleep:
            applyPetAction(.toggleSleep)
        case .settings:
            showSettingsSheet = true
        }
    }

    public func tapPet() {
        if petState.isHibernating {
            applyPetAction(.revive)
        } else {
            applyPetAction(.pet)
        }
    }

    public func finishMiniGame(score: Int) {
        showMiniGameSheet = false
        applyPetAction(.miniGameScore(score))
    }

    public func applyPetAction(_ action: PetAction) {
        var updated = petState
        let outcome = TamagoshiEngine.perform(action, state: &updated, now: Date())
        petState = updated
        PetPersistence.saveState(updated)
        syncManager.pushPetStateToPhone(updated)

        speechBubble = outcome.reactionTextPL
        playHaptic(outcome.hapticKind)
        if outcome.evolvedTo != nil {
            SpeechHelper.shared.speak(outcome.reactionTextPL, enabled: aiConfig.ttsEnabled)
        }
    }

    public func sendUserMessage(_ rawText: String) {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSendingAI else { return }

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
            // Pure standalone Apple Watch local Wi-Fi (no iPhone relay wait!)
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
