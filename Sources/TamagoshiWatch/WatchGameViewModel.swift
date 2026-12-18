import Foundation
import SwiftUI
import WatchKit

public enum WatchCarouselAction: Int, CaseIterable, Identifiable {
    case feed = 0
    case chat = 1
    case miniGame = 2
    case clean = 3
    case sleep = 4

    public var id: Int { return rawValue }

    public var icon: String {
        switch self {
        case .feed: return "🍖"
        case .chat: return "🎙️"
        case .miniGame: return "🎮"
        case .clean: return "🧼"
        case .sleep: return "💤"
        }
    }

    public var titlePL: String {
        switch self {
        case .feed: return "Karm"
        case .chat: return "AI Czat"
        case .miniGame: return "Gra"
        case .clean: return "Sprzątaj"
        case .sleep: return "Sen"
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

    private let syncManager = WatchSyncManager.shared

    public init() {
        var loadedState = PetPersistence.loadState()
        TamagoshiEngine.advanceTime(state: &loadedState, now: Date())
        PetPersistence.saveState(loadedState)
        self.petState = loadedState

        let loadedConfig = PetPersistence.loadConfig()
        self.aiConfig = loadedConfig
        self.aiStatus = loadedConfig.isConfiguredForOnline
            ? .okOnline(providerLabel: loadedConfig.provider == .gemini ? "Gemini" : loadedConfig.model)
            : .unconfigured

        syncManager.onConfigReceived = { [weak self] newConfig in
            Task { @MainActor in
                self?.aiConfig = newConfig
                self?.aiStatus = newConfig.isConfiguredForOnline
                    ? .okOnline(providerLabel: newConfig.provider == .gemini ? "Gemini" : newConfig.model)
                    : .unconfigured
                self?.speechBubble = "Nowy mózg AI załadowany!"
                self?.playHaptic("success")
            }
        }
        syncManager.activate()
        syncManager.pushPetStateToPhone(loadedState)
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
        if petState.isHibernating {
            applyPetAction(.revive)
            return
        }

        switch action {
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
            var result: AIExchangeResult?

            // Prefer iPhone relay when enabled & reachable (uses iPhone 16 Pro's 5G / 5GHz Wi-Fi / Tailscale)
            if currentConfig.preferIPhoneRelay && currentConfig.isConfiguredForOnline {
                result = await syncManager.relayAIRequestToPhone(
                    config: currentConfig,
                    petState: currentState,
                    history: snapshotHistory,
                    userMessage: trimmed
                )
            }

            // Fallback to direct URLSession from Apple Watch (2.4GHz Wi-Fi or BT proxy)
            if result == nil {
                result = await TamagoshiAIClient.sendChat(
                    config: currentConfig,
                    petState: currentState,
                    history: snapshotHistory,
                    userMessage: trimmed
                )
            }

            let finalResult = result ?? AIExchangeResult(
                replyText: TamagoshiAIClient.offlineReply(for: trimmed, petState: currentState),
                moodDelta: 0,
                isFromAI: false,
                status: .fallbackOffline(errorSummary: "brak połączenia")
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

    public func toggleTTS() {
        aiConfig.ttsEnabled.toggle()
        PetPersistence.saveConfig(aiConfig)
        if !aiConfig.ttsEnabled {
            SpeechHelper.shared.stop()
        }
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
