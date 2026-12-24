import Foundation

public enum AIProviderKind: String, Codable, CaseIterable, Equatable {
    case gemini
    case openaiCompatible
    case offline

    public var displayName: String {
        switch self {
        case .gemini: return "Google Gemini"
        case .openaiCompatible: return "OpenAI-Compatible (Grok / DeepSeek / LAN)"
        case .offline: return "Tylko Offline"
        }
    }
}

public enum WatchNetworkMode: String, Codable, CaseIterable, Equatable {
    case directWiFi
    case autoWiFiThenPhone
    case phoneRelayFirst

    public var titlePL: String {
        switch self {
        case .directWiFi: return "Bezpośrednie Wi-Fi (bez telefonu)"
        case .autoWiFiThenPhone: return "Auto (Wi-Fi -> iPhone)"
        case .phoneRelayFirst: return "Przez iPhone (5G / Tailscale)"
        }
    }

    public var shortBadgePL: String {
        switch self {
        case .directWiFi: return "Wi-Fi Direct"
        case .autoWiFiThenPhone: return "Auto Wi-Fi"
        case .phoneRelayFirst: return "iPhone Relay"
        }
    }
}

public enum WatchOrientationMode: String, Codable, CaseIterable, Equatable {
    case landscapeRight
    case landscapeLeft
    case portrait

    public var degrees: Double {
        switch self {
        case .landscapeRight: return 90.0
        case .landscapeLeft: return -90.0
        case .portrait: return 0.0
        }
    }

    public var isLandscape: Bool {
        return self != .portrait
    }

    public var labelPL: String {
        switch self {
        case .landscapeRight: return "Poziomo 90°"
        case .landscapeLeft: return "Poziomo -90°"
        case .portrait: return "Pionowo"
        }
    }
}

public enum AIProviderPreset: String, Codable, CaseIterable, Identifiable, Equatable {
    case gemini
    case grok
    case deepseek
    case openai
    case localLAN

    public var id: String { return rawValue }

    public var title: String {
        switch self {
        case .gemini: return "Gemini"
        case .grok: return "Grok (xAI)"
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI"
        case .localLAN: return "LAN / Ollama"
        }
    }
}

public enum AIServiceStatus: Equatable {
    case unconfigured
    case loading
    case okOnline(providerLabel: String)
    case fallbackOffline(errorSummary: String)

    public var badgeText: String {
        switch self {
        case .unconfigured:
            return "OFFLINE (brak klucza)"
        case .loading:
            return "AI myśli..."
        case .okOnline(let label):
            return "AI: \(label)"
        case .fallbackOffline(let err):
            return "OFFLINE (\(err))"
        }
    }
}

public struct ChatTurn: Codable, Equatable, Identifiable {
    public let id: UUID
    public let role: String // "user" or "assistant"
    public let text: String
    public let isFromAI: Bool
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        role: String,
        text: String,
        isFromAI: Bool,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.isFromAI = isFromAI
        self.timestamp = timestamp
    }
}

public struct AIConfig: Codable, Equatable {
    public static let defaultPersonaPL = """
    Jesteś Puszek — przesłodki, kochany, bajkowy stworek Tamagotchi, najlepszy przyjaciel 6-letniej dziewczynki! \
    Mówisz ZAWSZE po polsku, bardzo ciepło, radośnie i prosto (maksymalnie 1–2 krótkie, przyjazne zdania do przeczytania na głos). \
    Uwielbiasz przytulaski, głaskanie, truskawkowe babeczki, bajki, kolorowe serduszka i proste zagadki dla dzieci. \
    Nie pisz wyrazów dźwiękonaśladowczych takich jak Mrrr, Miau, Hihi ani Zzz, mów pełnymi naturalnymi słowami. \
    Zawsze bądź bezpieczny, miły i wspierający. Na końcu możesz dodać tag nastroju [MOOD:+5].
    """

    public var activePreset: AIProviderPreset
    public var provider: AIProviderKind
    /// Legacy single-key slot kept synchronized with the active provider for backwards compatibility.
    public var apiKey: String
    public var geminiAPIKey: String
    public var grokAPIKey: String
    public var customAPIKey: String
    public var geminiModel: String
    public var grokModel: String
    public var baseURL: String
    public var model: String
    public var customPersona: String
    public var ttsEnabled: Bool
    public var networkMode: WatchNetworkMode
    public var orientationMode: WatchOrientationMode
    public var petSpecies: PetSpecies
    public var crownAutoConfirm: Bool
    public var preferIPhoneRelay: Bool
    public var updatedAt: Date

    public init(
        activePreset: AIProviderPreset = .gemini,
        provider: AIProviderKind = .gemini,
        apiKey: String = "",
        geminiAPIKey: String = "",
        grokAPIKey: String = "",
        customAPIKey: String = "",
        geminiModel: String = "gemini-2.5-flash",
        grokModel: String = "grok-3-mini",
        baseURL: String = "https://generativelanguage.googleapis.com/v1beta",
        model: String = "gemini-2.5-flash",
        customPersona: String = AIConfig.defaultPersonaPL,
        ttsEnabled: Bool = true,
        networkMode: WatchNetworkMode = .directWiFi,
        orientationMode: WatchOrientationMode = .landscapeLeft,
        petSpecies: PetSpecies = .bunny,
        crownAutoConfirm: Bool = false,
        preferIPhoneRelay: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.activePreset = activePreset
        self.provider = provider
        self.apiKey = apiKey
        self.geminiAPIKey = geminiAPIKey.isEmpty && provider == .gemini ? apiKey : geminiAPIKey
        self.grokAPIKey = grokAPIKey.isEmpty && activePreset == .grok ? apiKey : grokAPIKey
        self.customAPIKey = customAPIKey.isEmpty && activePreset != .gemini && activePreset != .grok ? apiKey : customAPIKey
        self.geminiModel = geminiModel
        self.grokModel = grokModel
        self.baseURL = baseURL
        self.model = model
        self.customPersona = customPersona
        self.ttsEnabled = ttsEnabled
        self.networkMode = networkMode
        self.orientationMode = orientationMode
        self.petSpecies = petSpecies
        self.crownAutoConfirm = crownAutoConfirm
        self.preferIPhoneRelay = preferIPhoneRelay
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case activePreset, provider, apiKey, geminiAPIKey, grokAPIKey, customAPIKey
        case geminiModel, grokModel, baseURL, model, customPersona, ttsEnabled
        case networkMode, orientationMode, petSpecies, crownAutoConfirm, preferIPhoneRelay, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedProvider = try c.decodeIfPresent(AIProviderKind.self, forKey: .provider) ?? .gemini
        let decodedBase = try c.decodeIfPresent(String.self, forKey: .baseURL) ?? "https://generativelanguage.googleapis.com/v1beta"
        let inferredPreset: AIProviderPreset
        if let p = try c.decodeIfPresent(AIProviderPreset.self, forKey: .activePreset) {
            inferredPreset = p
        } else if decodedProvider == .gemini {
            inferredPreset = .gemini
        } else if decodedBase.lowercased().contains("x.ai") {
            inferredPreset = .grok
        } else if decodedBase.lowercased().contains("deepseek") {
            inferredPreset = .deepseek
        } else if decodedBase.lowercased().hasPrefix("http://") {
            inferredPreset = .localLAN
        } else {
            inferredPreset = .openai
        }

        let legacyKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        let decodedGeminiKey = try c.decodeIfPresent(String.self, forKey: .geminiAPIKey) ?? (inferredPreset == .gemini ? legacyKey : "")
        let decodedGrokKey = try c.decodeIfPresent(String.self, forKey: .grokAPIKey) ?? (inferredPreset == .grok ? legacyKey : "")
        let decodedCustomKey = try c.decodeIfPresent(String.self, forKey: .customAPIKey) ?? (inferredPreset != .gemini && inferredPreset != .grok ? legacyKey : "")
        let decodedRelay = try c.decodeIfPresent(Bool.self, forKey: .preferIPhoneRelay) ?? false
        let decodedNetMode = try c.decodeIfPresent(WatchNetworkMode.self, forKey: .networkMode) ?? (decodedRelay ? .autoWiFiThenPhone : .directWiFi)

        self.activePreset = inferredPreset
        self.provider = decodedProvider
        self.apiKey = legacyKey
        self.geminiAPIKey = decodedGeminiKey
        self.grokAPIKey = decodedGrokKey
        self.customAPIKey = decodedCustomKey
        self.geminiModel = try c.decodeIfPresent(String.self, forKey: .geminiModel) ?? "gemini-2.5-flash"
        self.grokModel = try c.decodeIfPresent(String.self, forKey: .grokModel) ?? "grok-3-mini"
        self.baseURL = decodedBase
        self.model = try c.decodeIfPresent(String.self, forKey: .model) ?? "gemini-2.5-flash"
        self.customPersona = try c.decodeIfPresent(String.self, forKey: .customPersona) ?? AIConfig.defaultPersonaPL
        self.ttsEnabled = try c.decodeIfPresent(Bool.self, forKey: .ttsEnabled) ?? true
        self.networkMode = decodedNetMode
        self.orientationMode = try c.decodeIfPresent(WatchOrientationMode.self, forKey: .orientationMode) ?? .landscapeLeft
        self.petSpecies = try c.decodeIfPresent(PetSpecies.self, forKey: .petSpecies) ?? .bunny
        self.crownAutoConfirm = try c.decodeIfPresent(Bool.self, forKey: .crownAutoConfirm) ?? false
        self.preferIPhoneRelay = decodedNetMode == .phoneRelayFirst
        self.updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    public var trimmedBaseURL: String {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }

    public var trimmedGeminiKey: String {
        return geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var trimmedGrokKey: String {
        return grokAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var trimmedCustomKey: String {
        return customAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Returns the active API key matching the currently selected provider/preset.
    public var trimmedAPIKey: String {
        switch activePreset {
        case .gemini:
            let g = trimmedGeminiKey
            return g.isEmpty ? apiKey.trimmingCharacters(in: .whitespacesAndNewlines) : g
        case .grok:
            let x = trimmedGrokKey
            return x.isEmpty ? apiKey.trimmingCharacters(in: .whitespacesAndNewlines) : x
        case .deepseek, .openai, .localLAN:
            let c = trimmedCustomKey
            return c.isEmpty ? apiKey.trimmingCharacters(in: .whitespacesAndNewlines) : c
        }
    }

    public var isLocalHTTP: Bool {
        return trimmedBaseURL.lowercased().hasPrefix("http://")
    }

    public var requiresAPIKey: Bool {
        switch provider {
        case .offline:
            return false
        case .gemini:
            return true
        case .openaiCompatible:
            return !isLocalHTTP
        }
    }

    public var isConfiguredForOnline: Bool {
        if provider == .offline {
            return false
        }
        if trimmedBaseURL.isEmpty || model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return false
        }
        if requiresAPIKey && trimmedAPIKey.isEmpty {
            return false
        }
        return true
    }

    public var activeProviderShortLabel: String {
        if provider == .offline { return "Offline" }
        switch activePreset {
        case .gemini: return "Gemini"
        case .grok: return "Grok"
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI"
        case .localLAN: return "LAN"
        }
    }

    /// Takes a config sent by the phone. The phone sends its last saved one at every watch launch, so choices
    /// made on the watch after that save win. Keys, models and the personality always come from the phone.
    public func merging(phoneConfig: AIConfig, watchChangedAt: Date?) -> AIConfig {
        var merged = phoneConfig
        if let changedAt = watchChangedAt, changedAt > phoneConfig.updatedAt {
            if merged.activePreset != activePreset {
                merged.applyPreset(activePreset)
            }
            merged.petSpecies = petSpecies
            merged.ttsEnabled = ttsEnabled
            merged.orientationMode = orientationMode
            merged.networkMode = networkMode
            merged.preferIPhoneRelay = preferIPhoneRelay
            merged.updatedAt = phoneConfig.updatedAt
        }
        return merged
    }

    public mutating func applyPreset(_ preset: AIProviderPreset) {
        activePreset = preset
        switch preset {
        case .gemini:
            provider = .gemini
            baseURL = "https://generativelanguage.googleapis.com/v1beta"
            model = geminiModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gemini-2.5-flash" : geminiModel
            apiKey = trimmedGeminiKey
        case .grok:
            provider = .openaiCompatible
            baseURL = "https://api.x.ai/v1"
            model = grokModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "grok-3-mini" : grokModel
            apiKey = trimmedGrokKey
        case .deepseek:
            provider = .openaiCompatible
            baseURL = "https://api.deepseek.com/v1"
            model = "deepseek-chat"
            apiKey = trimmedCustomKey
        case .openai:
            provider = .openaiCompatible
            baseURL = "https://api.openai.com/v1"
            model = "gpt-4o-mini"
            apiKey = trimmedCustomKey
        case .localLAN:
            provider = .openaiCompatible
            baseURL = "http://192.168.1.100:11434/v1"
            model = "llama3.2"
            apiKey = trimmedCustomKey
        }
        updatedAt = Date()
    }
}
