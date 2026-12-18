import Foundation
import Combine
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

/// Handles bidirectional WatchConnectivity sync between iPhone 16 Pro and Apple Watch Series 3,
/// including live AI HTTP relay from Watch through iPhone (enabling 5G / 5 GHz Wi-Fi / Tailscale).
public final class WatchSyncManager: NSObject, ObservableObject {
    public static let shared = WatchSyncManager()

    @Published public var isReachable: Bool = false
    @Published public var lastSyncNote: String = "Oczekiwanie na połączenie..."
    @Published public var syncedPetState: PetState?

    public var onConfigReceived: ((AIConfig) -> Void)?
    public var onPetStateReceived: ((PetState) -> Void)?

    private override init() {
        super.init()
        activate()
    }

    public func activate() {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else {
            DispatchQueue.main.async {
                self.lastSyncNote = "WatchConnectivity nieobsługiwane"
            }
            return
        }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        #endif
    }

    /// Push AI configuration from iPhone to Apple Watch (persisted + instant delivery when reachable).
    public func pushConfigToWatch(_ config: AIConfig) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        guard let data = try? JSONEncoder().encode(config) else { return }
        let payload: [String: Any] = ["aiConfigData": data]
        let session = WCSession.default

        do {
            try session.updateApplicationContext(payload)
            DispatchQueue.main.async {
                self.lastSyncNote = "Zapisano w kolejce synchronizacji"
            }
        } catch {
            DispatchQueue.main.async {
                self.lastSyncNote = "Błąd kontekstu: \(error.localizedDescription)"
            }
        }

        if session.isReachable {
            session.sendMessage(payload, replyHandler: { _ in
                DispatchQueue.main.async {
                    self.lastSyncNote = "Zsynchronizowano natychmiast na zegarek!"
                }
            }, errorHandler: { err in
                DispatchQueue.main.async {
                    self.lastSyncNote = "W kolejce (zegarek śpi): \(err.localizedDescription)"
                }
            })
        }
        #endif
    }

    /// Push pet state snapshot from Apple Watch to iPhone so iPhone displays live creature status.
    public func pushPetStateToPhone(_ state: PetState) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        guard let data = try? JSONEncoder().encode(state) else { return }
        let payload: [String: Any] = ["petStateData": data]
        let session = WCSession.default
        _ = try? session.updateApplicationContext(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        #endif
    }

    /// Watch calls this to relay an AI request through iPhone 16 Pro (5G / 5 GHz Wi-Fi / Tailscale).
    public func relayAIRequestToPhone(
        config: AIConfig,
        petState: PetState,
        history: [ChatTurn],
        userMessage: String
    ) async -> AIExchangeResult? {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return nil }
        let session = WCSession.default
        guard session.isReachable else { return nil }

        guard let configData = try? JSONEncoder().encode(config),
              let stateData = try? JSONEncoder().encode(petState),
              let historyData = try? JSONEncoder().encode(Array(history.suffix(8))) else {
            return nil
        }

        let message: [String: Any] = [
            "type": "aiRelayRequest",
            "configData": configData,
            "stateData": stateData,
            "historyData": historyData,
            "userMessage": userMessage
        ]

        return await withCheckedContinuation { continuation in
            session.sendMessage(message, replyHandler: { reply in
                let text = (reply["replyText"] as? String) ?? ""
                let mood = (reply["moodDelta"] as? Int) ?? 0
                let isAI = (reply["isFromAI"] as? Bool) ?? false
                let statusLabel = (reply["statusLabel"] as? String) ?? "iPhone Relay"
                if text.isEmpty {
                    continuation.resume(returning: nil)
                } else {
                    let status: AIServiceStatus = isAI
                        ? .okOnline(providerLabel: statusLabel)
                        : .fallbackOffline(errorSummary: statusLabel)
                    continuation.resume(returning: AIExchangeResult(
                        replyText: text,
                        moodDelta: mood,
                        isFromAI: isAI,
                        status: status
                    ))
                }
            }, errorHandler: { _ in
                continuation.resume(returning: nil)
            })
        }
        #else
        return nil
        #endif
    }

    private func handleIncomingPayload(_ payload: [String: Any]) {
        if let configData = payload["aiConfigData"] as? Data,
           let config = try? JSONDecoder().decode(AIConfig.self, from: configData) {
            PetPersistence.saveConfig(config)
            DispatchQueue.main.async {
                self.lastSyncNote = "Odebrano konfigurację AI z iPhone'a"
                self.onConfigReceived?(config)
            }
        }
        if let stateData = payload["petStateData"] as? Data,
           let state = try? JSONDecoder().decode(PetState.self, from: stateData) {
            DispatchQueue.main.async {
                self.syncedPetState = state
                self.onPetStateReceived?(state)
            }
        }
    }
}

#if canImport(WatchConnectivity)
extension WatchSyncManager: WCSessionDelegate {
    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
            if let error = error {
                self.lastSyncNote = "Błąd WCSession: \(error.localizedDescription)"
            } else {
                self.lastSyncNote = session.isReachable ? "Połączono z urządzeniem" : "Aktywne (w tle)"
            }
        }
        let existingContext = session.receivedApplicationContext
        if !existingContext.isEmpty {
            handleIncomingPayload(existingContext)
        }
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
            self.lastSyncNote = session.isReachable ? "Połączono na żywo" : "Poza zasięgiem (tryb kolejki)"
        }
    }

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleIncomingPayload(applicationContext)
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingPayload(message)
    }

    public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        if let msgType = message["type"] as? String, msgType == "aiRelayRequest" {
            guard let configData = message["configData"] as? Data,
                  let stateData = message["stateData"] as? Data,
                  let historyData = message["historyData"] as? Data,
                  let userMessage = message["userMessage"] as? String,
                  let config = try? JSONDecoder().decode(AIConfig.self, from: configData),
                  let petState = try? JSONDecoder().decode(PetState.self, from: stateData),
                  let history = try? JSONDecoder().decode([ChatTurn].self, from: historyData) else {
                replyHandler(["replyText": "", "isFromAI": false, "statusLabel": "błąd dekodowania"])
                return
            }

            Task {
                let result = await TamagoshiAIClient.sendChat(
                    config: config,
                    petState: petState,
                    history: history,
                    userMessage: userMessage
                )
                let label: String
                switch result.status {
                case .okOnline(let p): label = "\(p) (iPhone)"
                case .fallbackOffline(let e): label = e
                case .unconfigured: label = "brak klucza"
                case .loading: label = "loading"
                }
                replyHandler([
                    "replyText": result.replyText,
                    "moodDelta": result.moodDelta,
                    "isFromAI": result.isFromAI,
                    "statusLabel": label
                ])
            }
            return
        }

        handleIncomingPayload(message)
        replyHandler(["ok": true])
    }

    #if os(iOS)
    public func sessionDidBecomeInactive(_ session: WCSession) {}

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
#endif
