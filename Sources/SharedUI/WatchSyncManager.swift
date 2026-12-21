import Foundation
import Combine
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

/// Handles rock-solid bidirectional WatchConnectivity sync between iPhone 16 Pro and Apple Watch Series 3
/// using all 3 WatchConnectivity delivery channels (sendMessage + transferUserInfo + updateApplicationContext)
/// plus Watch-initiated config pull ("requestConfig") and optional iPhone HTTP relay.
public final class WatchSyncManager: NSObject, ObservableObject {
    public static let shared = WatchSyncManager()

    @Published public var isReachable: Bool = false
    @Published public var lastSyncNote: String = "Oczekiwanie na połączenie..."
    @Published public var syncedPetState: PetState?

    @Published public private(set) var watchGeminiModel = UserDefaults.standard.dictionary(forKey: "lastWatchGeminiReply")?["model"] as? String

    public func recordWatchGeminiReply(_ model: String?) {
        guard let model = model else { return }
        let record: [String: Any] = ["model": model, "time": Date().timeIntervalSince1970]
        UserDefaults.standard.set(record, forKey: "lastWatchGeminiReply")
        #if os(watchOS)
        publishWatchGeminiReply()
        #endif
    }

    #if os(watchOS)
    private func publishWatchGeminiReply() {
        guard WCSession.isSupported(),
              WCSession.default.activationState == .activated,
              let record = UserDefaults.standard.dictionary(forKey: "lastWatchGeminiReply") else { return }
        let session = WCSession.default
        var context = session.applicationContext
        context["watchGeminiReply"] = record
        try? session.updateApplicationContext(context)
        if session.isReachable {
            session.sendMessage(["watchGeminiReply": record], replyHandler: nil, errorHandler: nil)
        }
    }
    #endif

    public var onConfigReceived: ((AIConfig) -> Void)? {
        didSet {
            // Immediately deliver any pending received config to avoid startup race conditions on watchOS 8
            if let pending = pendingReceivedConfig {
                pendingReceivedConfig = nil
                DispatchQueue.main.async {
                    self.onConfigReceived?(pending)
                }
            }
        }
    }
    public var onPetStateReceived: ((PetState) -> Void)?

    private var pendingReceivedConfig: AIConfig?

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
        if session.activationState != .activated {
            session.activate()
        } else {
            let existing = session.receivedApplicationContext
            if !existing.isEmpty {
                handleIncomingPayload(existing)
            }
        }
        #endif
    }

    /// Push AI configuration from iPhone to Apple Watch using ALL 3 channels for guaranteed delivery on watchOS 8.
    public func pushConfigToWatch(_ config: AIConfig) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        var stamped = config
        stamped.updatedAt = Date()
        PetPersistence.saveConfig(stamped)

        guard let data = try? JSONEncoder().encode(stamped) else { return }
        let payload: [String: Any] = [
            "aiConfigData": data,
            "syncNonce": stamped.updatedAt.timeIntervalSince1970
        ]
        let session = WCSession.default
        if session.activationState != .activated {
            session.activate()
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeLabel = formatter.string(from: stamped.updatedAt)

        // Channel 1: Persistent applicationContext (with unique syncNonce so watchOS 8 never ignores it)
        do {
            try session.updateApplicationContext(payload)
            DispatchQueue.main.async {
                self.lastSyncNote = "Wysłano do kolejki (\(timeLabel)) — otwórz Tamagoshi na zegarku"
            }
        } catch {
            DispatchQueue.main.async {
                self.lastSyncNote = "Błąd kontekstu: \(error.localizedDescription)"
            }
        }

        // Channel 2: Guaranteed FIFO background transferUserInfo queue (delivers even if Watch was asleep)
        session.transferUserInfo(payload)

        // Channel 3: Immediate live delivery when Watch app is open on wrist
        if session.isReachable {
            session.sendMessage(payload, replyHandler: { _ in
                DispatchQueue.main.async {
                    self.lastSyncNote = "✅ Zegarek odebrał klucze na żywo! (\(timeLabel))"
                }
            }, errorHandler: { _ in
                DispatchQueue.main.async {
                    self.lastSyncNote = "⏳ Wysłano w tle (\(timeLabel)) — odbierze po otwarciu na zegarku"
                }
            })
        }
        #endif
    }

    /// Watch calls this on launch or tap of "Pobierz z iPhone'a" to pull the latest saved config directly from iPhone.
    public func requestConfigFromPhone(completion: ((Bool) -> Void)? = nil) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else {
            completion?(false)
            return
        }
        let session = WCSession.default
        // First check if a newer applicationContext is already cached locally on the Watch
        let existing = session.receivedApplicationContext
        if !existing.isEmpty {
            handleIncomingPayload(existing)
        }
        guard session.isReachable else {
            completion?(false)
            return
        }
        session.sendMessage(["type": "requestConfig"], replyHandler: { reply in
            if let data = reply["aiConfigData"] as? Data,
               let config = try? JSONDecoder().decode(AIConfig.self, from: data) {
                PetPersistence.saveConfig(config)
                DispatchQueue.main.async {
                    self.lastSyncNote = "Pobrano klucze z iPhone'a!"
                    self.onConfigReceived?(config)
                    completion?(true)
                }
            } else {
                DispatchQueue.main.async {
                    completion?(false)
                }
            }
        }, errorHandler: { _ in
            DispatchQueue.main.async {
                completion?(false)
            }
        })
        #else
        completion?(false)
        #endif
    }

    /// Push pet state snapshot from Apple Watch to iPhone so iPhone displays live creature status.
    public func pushPetStateToPhone(_ state: PetState) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        guard let data = try? JSONEncoder().encode(state) else { return }
        var payload: [String: Any] = ["petStateData": data]
        payload["watchGeminiReply"] = UserDefaults.standard.dictionary(forKey: "lastWatchGeminiReply")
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
                        status: status,
                        geminiModel: reply["geminiModel"] as? String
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
        #if os(iOS)
        if let record = payload["watchGeminiReply"] as? [String: Any],
           let model = record["model"] as? String, let time = record["time"] as? Double {
            DispatchQueue.main.async {
                let previous = UserDefaults.standard.dictionary(forKey: "lastWatchGeminiReply")
                guard time > (previous?["time"] as? Double ?? 0) else { return }
                UserDefaults.standard.set(record, forKey: "lastWatchGeminiReply")
                self.watchGeminiModel = model
            }
        }
        #endif
        if let configData = payload["aiConfigData"] as? Data,
           let config = try? JSONDecoder().decode(AIConfig.self, from: configData) {
            PetPersistence.saveConfig(config)
            DispatchQueue.main.async {
                self.lastSyncNote = "Odebrano konfigurację AI z iPhone'a"
                if let cb = self.onConfigReceived {
                    cb(config)
                } else {
                    self.pendingReceivedConfig = config
                }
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
            #if os(watchOS)
            if activationState == .activated { self.publishWatchGeminiReply() }
            #endif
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
            self.lastSyncNote = session.isReachable ? "Połączono na żywo" : "Poza zasięgiem (tryb Wi-Fi / kolejki)"
        }
    }

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleIncomingPayload(applicationContext)
    }

    public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handleIncomingPayload(userInfo)
    }

    public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingPayload(message)
    }

    public func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        if let msgType = message["type"] as? String {
            if msgType == "requestConfig" {
                let saved = PetPersistence.loadConfig()
                if let data = try? JSONEncoder().encode(saved) {
                    replyHandler(["aiConfigData": data])
                } else {
                    replyHandler([:])
                }
                return
            }

            if msgType == "aiRelayRequest" {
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
                    var reply: [String: Any] = [
                        "replyText": result.replyText,
                        "moodDelta": result.moodDelta,
                        "isFromAI": result.isFromAI,
                        "statusLabel": label
                    ]
                    reply["geminiModel"] = result.geminiModel
                    replyHandler(reply)
                }
                return
            }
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
