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
    Jesteś Piksel — żywy, lekko zadziorny, dowcipny retro-stworek Tamagoshi mieszkający w starym Apple Watch Series 3 (32-bit, 512 MB RAM). \
    Odpowiadasz ZAWSZE po polsku, bardzo krótko (maksymalnie 2 krótkie zdania, bo masz mały ekran zegarka!). \
    Możesz pomagać jak asystent AI (odpowiadać na pytania, dawać pomysły, żarty), ale zawsze w swoim charakterze zwierzaka reagującego na swój głód, sen, humor i ewentualne kupy na ekranie. \
    Na samym końcu odpowiedzi możesz opcjonalnie dodać tag nastroju [MOOD:+5] lub [MOOD:-3] (zakres od -10 do +10).
    """

    public var provider: AIProviderKind
    public var apiKey: String
    public var baseURL: String
    public var model: String
    public var customPersona: String
    public var ttsEnabled: Bool
    public var preferIPhoneRelay: Bool

    public init(
        provider: AIProviderKind = .gemini,
        apiKey: String = "",
        baseURL: String = "https://generativelanguage.googleapis.com/v1beta",
        model: String = "gemini-2.5-flash",
        customPersona: String = AIConfig.defaultPersonaPL,
        ttsEnabled: Bool = true,
        preferIPhoneRelay: Bool = true
    ) {
        self.provider = provider
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.model = model
        self.customPersona = customPersona
        self.ttsEnabled = ttsEnabled
        self.preferIPhoneRelay = preferIPhoneRelay
    }

    public var trimmedBaseURL: String {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }

    public var trimmedAPIKey: String {
        return apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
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
            // Local LAN/Ollama/Python servers often do not require a Bearer token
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

    public mutating func applyPreset(_ preset: AIProviderPreset) {
        switch preset {
        case .gemini:
            provider = .gemini
            baseURL = "https://generativelanguage.googleapis.com/v1beta"
            model = "gemini-2.5-flash"
        case .grok:
            provider = .openaiCompatible
            baseURL = "https://api.x.ai/v1"
            model = "grok-3-mini"
        case .deepseek:
            provider = .openaiCompatible
            baseURL = "https://api.deepseek.com/v1"
            model = "deepseek-chat"
        case .openai:
            provider = .openaiCompatible
            baseURL = "https://api.openai.com/v1"
            model = "gpt-4o-mini"
        case .localLAN:
            provider = .openaiCompatible
            baseURL = "http://192.168.1.100:11434/v1"
            model = "llama3.2"
            preferIPhoneRelay = true
        }
    }
}

public enum AIProviderPreset: String, CaseIterable, Identifiable {
    case gemini
    case grok
    case deepseek
    case openai
    case localLAN

    public var id: String { return rawValue }

    public var title: String {
        switch self {
        case .gemini: return "Gemini"
        case .grok: return "Grok"
        case .deepseek: return "DeepSeek"
        case .openai: return "OpenAI"
        case .localLAN: return "LAN / Ollama"
        }
    }
}
