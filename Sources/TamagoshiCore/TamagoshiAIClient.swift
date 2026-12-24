import Foundation

public enum AIClientError: Error, Equatable {
    case notConfigured
    case invalidURL(String)
    case httpError(code: Int, snippet: String)
    case malformedResponse
    case emptyResponse
    case networkFailure(String)

    public var shortDescriptionPL: String {
        switch self {
        case .notConfigured:
            return "brak klucza API"
        case .invalidURL:
            return "błędny adres URL"
        case .httpError(let code, let snippet):
            if let data = snippet.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let errDict = obj["error"] as? [String: Any],
               let msg = errDict["message"] as? String, !msg.isEmpty {
                return "HTTP \(code): \(String(msg.prefix(95)))"
            }
            let clean = snippet.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty {
                return "HTTP \(code)"
            }
            return "HTTP \(code): \(String(clean.prefix(95)))"
        case .malformedResponse:
            return "błędny JSON"
        case .emptyResponse:
            return "pusta odpowiedź"
        case .networkFailure(let detail):
            return detail.isEmpty ? "brak sieci/timeout" : detail
        }
    }
}

public struct ParsedAIReply: Equatable {
    public let text: String
    public let moodDelta: Int

    public var modelVersion: String? = nil

    public init(text: String, moodDelta: Int) {
        self.text = text
        self.moodDelta = moodDelta
    }
}

public struct AIExchangeResult: Equatable {
    public let replyText: String
    public let moodDelta: Int
    public let isFromAI: Bool
    public let status: AIServiceStatus

    public let geminiModel: String?

    public init(replyText: String, moodDelta: Int, isFromAI: Bool, status: AIServiceStatus, geminiModel: String? = nil) {
        self.geminiModel = geminiModel
        self.replyText = replyText
        self.moodDelta = moodDelta
        self.isFromAI = isFromAI
        self.status = status
    }
}

public enum TamagoshiAIClient {
    public static let maxHistoryCount: Int = 10
    public static let maxOutputTokens: Int = 160
    /// Gemini counts hidden thinking into this limit. With 160 the answer could come back cut off or empty.
    /// The persona prompt keeps answers short, so the limit is only a safety net.
    public static let geminiMaxOutputTokens: Int = 1024
    public static let requestTimeoutSeconds: TimeInterval = 18.0

    /// Battery-optimized URLSession for standalone Apple Watch Series 3 local Wi-Fi (2.4 GHz):
    /// reuses warm TLS connections during Q&A while releasing radio immediately on idle (waitsForConnectivity = false).
    public static let directWiFiSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15.0
        cfg.timeoutIntervalForResource = 22.0
        cfg.waitsForConnectivity = false
        cfg.allowsExpensiveNetworkAccess = true
        cfg.allowsConstrainedNetworkAccess = true
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

    /// Verifies standalone Watch Wi-Fi internet reachability (latency in ms) before testing AI credentials.
    public static func probeWiFiConnectivity(
        session: URLSession = TamagoshiAIClient.directWiFiSession
    ) async -> (reachable: Bool, latencyMs: Int, notePL: String) {
        guard let url = URL(string: "https://www.gstatic.com/generate_204") else {
            return (false, 0, "Błąd URL testu Wi-Fi")
        }
        var req = URLRequest(url: url, timeoutInterval: 6.0)
        req.httpMethod = "HEAD"
        let t0 = Date()
        do {
            let (_, resp) = try await session.data(for: req)
            let ms = max(1, Int(Date().timeIntervalSince(t0) * 1000.0))
            if let http = resp as? HTTPURLResponse, (200...399).contains(http.statusCode) {
                return (true, ms, "Wi-Fi OK (\(ms) ms)")
            }
            return (true, ms, "Wi-Fi połączone (\(ms) ms)")
        } catch {
            return (false, 0, "Brak Wi-Fi na zegarku (połącz z siecią 2.4 GHz)")
        }
    }

    /// Strips spelled-out Polish onomatopoeia (e.g. "Mrrr", "Zzz", "Brrr", "Hihi", "Miau", "Mniam", "Puk, puk")
    /// without touching real Polish words like "mruczy" or "brzuszek".
    public static func sanitizeForPolishTTS(_ text: String) -> String {
        var cleaned = text
        let patterns = [
            #"(?i)\bmr{2,}(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bz{2,}(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bbr{2,}(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bhihi+(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bhehe+(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bmiau+(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bmniam(?:\s+mniam)?(?![\p{L}\p{N}_])[\.\!,\s~]*"#,
            #"(?i)\bpuk[\s,]+puk(?![\p{L}\p{N}_])[\.\!,\s~]*"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
                let range = NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)
                cleaned = regex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "")
            }
        }
        while cleaned.contains("  ") {
            cleaned = cleaned.replacingOccurrences(of: "  ", with: " ")
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func buildSystemPrompt(
        config: AIConfig,
        petState: PetState,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "HH:mm, EEEE"
        let timeStr = formatter.string(from: now)

        let basePersona = config.customPersona.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? AIConfig.defaultPersonaPL
            : config.customPersona

        let statusBlock = """
        [STAN ZWIERZAKA TERAZ]
        Imię: \(petState.name) | Stadium: \(petState.stage.displayNamePL) | XP: \(petState.xp)
        Sytość: \(Int(petState.hunger))% | Humor: \(Int(petState.happiness))% | Energia: \(Int(petState.energy))% | Czystość: \(Int(petState.hygiene))%
        Kupy na ekranie: \(petState.poopCount) | Śpi: \(petState.isSleeping ? "tak" : "nie") | Hibernacja: \(petState.isHibernating ? "tak" : "nie")
        Aktualna godzina użytkownika: \(timeStr)
        """
        return basePersona + "\n\n" + statusBlock
    }

    /// Cleans pasted API keys (strips whitespace, newlines, quotes, and accidental "Bearer " prefix).
    public static func sanitizeAPIKey(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("bearer ") {
            s = String(s.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`"))
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Resolves the true provider so a Gemini key ("AIza...") or preset never hits OpenAI /chat/completions (HTTP 404).
    public static func resolveEffectiveProvider(for config: AIConfig) -> AIProviderKind {
        if config.provider == .offline {
            return .offline
        }
        let key = sanitizeAPIKey(config.trimmedAPIKey)
        let baseLower = config.trimmedBaseURL.lowercased()
        if config.activePreset == .gemini
            || key.hasPrefix("AIza")
            || baseLower.contains("googleapis.com")
            || baseLower.contains("aistudio.google") {
            return .gemini
        }
        if config.activePreset == .grok || key.hasPrefix("xai-") {
            return .openaiCompatible
        }
        return config.provider
    }

    /// Normalizes any Gemini model string (even if user pasted a full URL or "models/..." or ":generateContent").
    public static func normalizeGeminiModelSlug(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let modelsRange = s.range(of: "/models/", options: .backwards) {
            s = String(s[modelsRange.upperBound...])
        } else if s.hasPrefix("models/") {
            s = String(s.dropFirst("models/".count))
        }
        if let colonIdx = s.firstIndex(of: ":") {
            s = String(s[..<colonIdx])
        }
        if let qIdx = s.firstIndex(of: "?") {
            s = String(s[..<qIdx])
        }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: "/ \"'"))
        if s.isEmpty || s.contains("://") || s.contains("/") {
            return "gemini-2.5-flash"
        }
        return s
    }

    /// Keeps thinking as low as each model family allows: a child waits for the answer and the watch has little time.
    /// Gemini 2.5 takes a token budget, Gemini 3 and newer a level. Unknown names (such as aliases) use the model's default.
    static func geminiGenerationConfig(model: String) -> [String: Any] {
        var config: [String: Any] = [
            "maxOutputTokens": geminiMaxOutputTokens,
            "temperature": 0.85
        ]
        let slug = model.lowercased()
        if slug.hasPrefix("gemini-2.5-flash") {
            config["thinkingConfig"] = ["thinkingBudget": 0]
        } else if slug.hasPrefix("gemini-2.5-pro") {
            config["thinkingConfig"] = ["thinkingBudget": 128]
        } else if slug.hasPrefix("gemini-"),
                  let major = Int(slug.dropFirst("gemini-".count).prefix { $0.isNumber }), major >= 3 {
            config["thinkingConfig"] = ["thinkingLevel": "low"]
        }
        return config
    }

    /// The same request without `thinkingConfig`, or nil when it has none.
    static func withoutThinkingConfig(_ request: URLRequest) -> URLRequest? {
        guard let body = request.httpBody,
              var root = (try? JSONSerialization.jsonObject(with: body)) as? [String: Any],
              var generation = root["generationConfig"] as? [String: Any],
              generation.removeValue(forKey: "thinkingConfig") != nil else { return nil }
        root["generationConfig"] = generation
        guard let plainBody = try? JSONSerialization.data(withJSONObject: root, options: [.withoutEscapingSlashes]) else {
            return nil
        }
        var plain = request
        plain.httpBody = plainBody
        return plain
    }

    /// Sends a request. If a model rejects the thinking setting (HTTP 400), asks once more without it.
    private static func perform(_ request: URLRequest, session: URLSession) async throws -> (Data, HTTPURLResponse) {
        var (data, response) = try await session.data(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 400, let plain = withoutThinkingConfig(request) {
            (data, response) = try await session.data(for: plain)
        }
        guard let http = response as? HTTPURLResponse else {
            throw AIClientError.networkFailure("Brak odpowiedzi HTTP")
        }
        return (data, http)
    }

    private static func alternateGeminiModels(apiKey: String, excluding attempted: [String], session: URLSession) async -> [String] {
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000")!
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = root["models"] as? [[String: Any]] else { return [] }

        let specialized = ["image", "tts", "robot", "embedding", "live", "audio", "computer-use", "deep-research"]
        var choices: [String] = []
        for model in models {
            guard let methods = model["supportedGenerationMethods"] as? [String],
                  methods.contains("generateContent"),
                  let name = model["name"] as? String, name.hasPrefix("models/gemini-") else { continue }
            let slug = normalizeGeminiModelSlug(name)
            guard !attempted.contains(slug), !choices.contains(slug),
                  !specialized.contains(where: { slug.contains($0) }) else { continue }
            choices.append(slug)
        }
        let ranked = choices.sorted { left, right in
            if left.contains("flash") != right.contains("flash") { return left.contains("flash") }
            return left.localizedStandardCompare(right) == .orderedDescending
        }
        return Array(ranked.prefix(3))
    }

    public static func buildURLRequest(
        config: AIConfig,
        petState: PetState,
        history: [ChatTurn],
        userMessage: String,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) throws -> URLRequest {
        let effectiveProvider = resolveEffectiveProvider(for: config)
        let cleanedKey = sanitizeAPIKey(config.trimmedAPIKey)
        if effectiveProvider == .offline {
            throw AIClientError.notConfigured
        }
        if (effectiveProvider == .gemini || !config.isLocalHTTP) && cleanedKey.isEmpty {
            throw AIClientError.notConfigured
        }

        let trimmedModel = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let systemPrompt = buildSystemPrompt(config: config, petState: petState, now: now, calendar: calendar)
        let recentTurns = Array(history.suffix(8))

        switch effectiveProvider {
        case .offline:
            throw AIClientError.notConfigured

        case .gemini:
            // ALWAYS use canonical v1beta root — immune to any malformed Base URL saved on device!
            let cleanModel = normalizeGeminiModelSlug(trimmedModel)
            let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
            let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent"
            guard let url = URL(string: urlString) else {
                throw AIClientError.invalidURL(urlString)
            }

            var contents: [[String: Any]] = []
            for turn in recentTurns {
                let geminiRole = turn.role == "user" ? "user" : "model"
                contents.append([
                    "role": geminiRole,
                    "parts": [["text": turn.text]]
                ])
            }
            contents.append([
                "role": "user",
                "parts": [["text": userMessage]]
            ])

            let payload: [String: Any] = [
                "system_instruction": [
                    "parts": [["text": systemPrompt]]
                ],
                "contents": contents,
                "generationConfig": geminiGenerationConfig(model: cleanModel)
            ]

            var req = URLRequest(url: url, timeoutInterval: requestTimeoutSeconds)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(cleanedKey, forHTTPHeaderField: "x-goog-api-key")
            req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
            return req

        case .openaiCompatible:
            var base = config.trimmedBaseURL
            if config.activePreset == .grok || cleanedKey.hasPrefix("xai-") || base.lowercased().contains("x.ai") {
                base = "https://api.x.ai/v1"
            }
            let urlString = base.hasSuffix("/chat/completions") ? base : "\(base)/chat/completions"
            guard let url = URL(string: urlString) else {
                throw AIClientError.invalidURL(urlString)
            }

            let modelToSend = trimmedModel.isEmpty
                ? ((config.activePreset == .grok || cleanedKey.hasPrefix("xai-")) ? "grok-3-mini" : "gpt-4o-mini")
                : trimmedModel

            var messages: [[String: String]] = [
                ["role": "system", "content": systemPrompt]
            ]
            for turn in recentTurns {
                let role = turn.role == "user" ? "user" : "assistant"
                messages.append(["role": role, "content": turn.text])
            }
            messages.append(["role": "user", "content": userMessage])

            let payload: [String: Any] = [
                "model": modelToSend,
                "messages": messages,
                "max_tokens": maxOutputTokens,
                "temperature": 0.85
            ]

            var req = URLRequest(url: url, timeoutInterval: requestTimeoutSeconds)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if !cleanedKey.isEmpty {
                req.setValue("Bearer \(cleanedKey)", forHTTPHeaderField: "Authorization")
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
            return req
        }
    }

    public static func parseAIResponse(
        provider: AIProviderKind,
        data: Data,
        httpStatus: Int
    ) throws -> ParsedAIReply {
        guard (200...299).contains(httpStatus) else {
            let rawSnippet = String(data: data.prefix(200), encoding: .utf8) ?? ""
            throw AIClientError.httpError(code: httpStatus, snippet: rawSnippet)
        }

        guard let root = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] else {
            throw AIClientError.malformedResponse
        }

        let rawText: String?
        switch provider {
        case .gemini:
            if let candidates = root["candidates"] as? [[String: Any]],
               let first = candidates.first,
               let content = first["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]] {
                let joined = parts
                    .filter { ($0["thought"] as? Bool) != true }
                    .compactMap { $0["text"] as? String }
                    .joined(separator: " ")
                rawText = joined
            } else {
                rawText = nil
            }

        case .openaiCompatible:
            if let choices = root["choices"] as? [[String: Any]],
               let first = choices.first,
               let message = first["message"] as? [String: Any],
               let content = message["content"] as? String {
                rawText = content
            } else {
                rawText = nil
            }

        case .offline:
            rawText = nil
        }

        guard let extracted = rawText?.trimmingCharacters(in: .whitespacesAndNewlines), !extracted.isEmpty else {
            throw AIClientError.emptyResponse
        }

        var reply = extractMoodTag(from: extracted)
        if provider == .gemini, let version = root["modelVersion"] as? String {
            let trimmed = version.trimmingCharacters(in: .whitespacesAndNewlines)
            reply.modelVersion = trimmed.isEmpty ? nil : trimmed
        }
        return reply
    }

    public static func extractMoodTag(from rawText: String) -> ParsedAIReply {
        let pattern = "\\[MOOD:([+-]?\\d+)\\]"
        var moodDelta = 0
        var cleaned = rawText

        if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
            let nsRange = NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)
            if let match = regex.firstMatch(in: cleaned, options: [], range: nsRange),
               let valueRange = Range(match.range(at: 1), in: cleaned),
               let parsedInt = Int(cleaned[valueRange]) {
                moodDelta = Swift.max(-10, Swift.min(10, parsedInt))
            }
            cleaned = regex.stringByReplacingMatches(in: cleaned, options: [], range: nsRange, withTemplate: "")
        }

        let finalText = cleaned
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return ParsedAIReply(
            text: finalText.isEmpty ? "Pik! *mruga pikselami*" : finalText,
            moodDelta: moodDelta
        )
    }

    public static func offlineReply(
        for userMessage: String,
        petState: PetState,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) -> String {
        let lower = userMessage.lowercased()

        if lower.contains("godzin") || lower.contains("czas") {
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "pl_PL")
            fmt.timeZone = calendar.timeZone
            fmt.dateFormat = "HH:mm"
            return "Jest już \(fmt.string(from: now))! Czas na przytulaska!"
        }
        if lower.contains("kostk") || lower.contains("losuj") || lower.contains("rzut") {
            let roll = Int.random(in: 1...6)
            return "Rzucam magiczną kostką! Wypadło \(roll)!"
        }
        if lower.contains("żart") || lower.contains("suchar") || lower.contains("bajk") {
            return "Dawno temu mały różowy chmurek zjadł truskawkę i zaczął kichać serduszkami! Apsik!"
        }
        if petState.isHibernating {
            return "Cichutko śpię, dotknij mnie delikatnie, to się obudzę!"
        }
        if petState.poopCount > 0 {
            return "Ojej, trzeba posprzątać i zrobić bąbelkową kąpiel!"
        }
        if petState.hunger < 30.0 {
            return "Burczy mi w brzuszku! Dasz mi pyszną babeczkę?"
        }
        if TamagoshiEngine.isNightWindow(at: now, calendar: calendar) {
            return "Późno już, ziewam! Połóżmy się razem spać, dobranoc!"
        }
        if petState.happiness >= 80.0 {
            return "Jestem super szczęśliwy! Wysyłam Ci dużo serduszek!"
        }
        return "Cześć! Lubię się z Tobą bawić i przytulać!"
    }

    public static func sendChat(
        config: AIConfig,
        petState: PetState,
        history: [ChatTurn],
        userMessage: String,
        now: Date = Date(),
        calendar: Calendar = Calendar.current,
        session: URLSession = TamagoshiAIClient.directWiFiSession
    ) async -> AIExchangeResult {
        let effectiveProvider = resolveEffectiveProvider(for: config)
        let cleanedKey = sanitizeAPIKey(config.trimmedAPIKey)
        if effectiveProvider == .offline || ((effectiveProvider == .gemini || !config.isLocalHTTP) && cleanedKey.isEmpty) {
            let text = offlineReply(for: userMessage, petState: petState, now: now, calendar: calendar)
            return AIExchangeResult(
                replyText: text,
                moodDelta: 1,
                isFromAI: false,
                status: .unconfigured
            )
        }

        var candidateModels: [String]
        if effectiveProvider == .gemini {
            candidateModels = [normalizeGeminiModelSlug(config.model)]
        } else if config.activePreset == .grok || cleanedKey.hasPrefix("xai-") {
            let defaults = ["grok-3-mini", "grok-3-fast", "grok-3", "grok-2-latest"]
            let primary = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
            var list: [String] = []
            if !primary.isEmpty && !primary.lowercased().contains("gemini") { list.append(primary) }
            for m in defaults where !list.contains(m) {
                list.append(m)
            }
            candidateModels = list
        } else {
            candidateModels = [config.model]
        }

        var lastError: AIClientError = .networkFailure("brak sieci")
        var idx = 0
        var didRunDiscovery = false
        while idx < candidateModels.count {
            let candidateModel = candidateModels[idx]
            idx += 1
            var attemptConfig = config
            attemptConfig.provider = effectiveProvider
            attemptConfig.model = candidateModel
            do {
                let request = try buildURLRequest(
                    config: attemptConfig,
                    petState: petState,
                    history: history,
                    userMessage: userMessage,
                    now: now,
                    calendar: calendar
                )
                let (data, httpResponse) = try await perform(request, session: session)
                let parsed = try parseAIResponse(
                    provider: effectiveProvider,
                    data: data,
                    httpStatus: httpResponse.statusCode
                )
                let label = effectiveProvider == .gemini ? "Gemini" : attemptConfig.activeProviderShortLabel
                return AIExchangeResult(
                    replyText: parsed.text,
                    moodDelta: parsed.moodDelta,
                    isFromAI: true,
                    status: .okOnline(providerLabel: label),
                    geminiModel: effectiveProvider == .gemini ? (parsed.modelVersion ?? candidateModel) : nil
                )
            } catch let err as AIClientError {
                lastError = err
                if case .httpError(let code, _) = err, code == 404 {
                    if idx == candidateModels.count && effectiveProvider == .gemini && !didRunDiscovery {
                        didRunDiscovery = true
                        let alternatives = await alternateGeminiModels(apiKey: cleanedKey, excluding: candidateModels, session: session)
                        candidateModels.append(contentsOf: alternatives)
                    }
                    continue
                }
                break
            } catch {
                lastError = .networkFailure(error.localizedDescription)
                break
            }
        }

        let text = offlineReply(for: userMessage, petState: petState, now: now, calendar: calendar)
        return AIExchangeResult(
            replyText: text,
            moodDelta: 0,
            isFromAI: false,
            status: .fallbackOffline(errorSummary: lastError.shortDescriptionPL)
        )
    }

    /// Builds a native Gemini multimodal audio request (`inline_data` with `audio/m4a`)
    /// so the Watch can listen in-place without opening the system dictation screen!
    public static func buildAudioURLRequest(
        config: AIConfig,
        petState: PetState,
        audioData: Data,
        mimeType: String = "audio/m4a",
        modelOverride: String? = nil,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) throws -> URLRequest {
        let rawKey = config.activePreset == .gemini ? config.trimmedAPIKey : config.trimmedGeminiKey
        let geminiKey = sanitizeAPIKey(rawKey)
        guard !geminiKey.isEmpty else {
            throw AIClientError.notConfigured
        }
        guard !audioData.isEmpty else {
            throw AIClientError.emptyResponse
        }

        let cleanModel = normalizeGeminiModelSlug(modelOverride ?? config.geminiModel)
        let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
        let urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent"
        guard let url = URL(string: urlString) else {
            throw AIClientError.invalidURL(urlString)
        }

        let systemPrompt = buildSystemPrompt(config: config, petState: petState, now: now, calendar: calendar)
        let promptInstruction = "Dziecko (6 lat) zadało Ci właśnie pytanie głosowe w załączonym nagraniu audio. Odpowiedz ZAWSZE po polsku, bardzo ciepło, bajkowo i krótko (maksymalnie 1-2 proste zdania) w swojej roli zwierzaka (\(config.petSpecies.displayNamePL) \(config.petSpecies.defaultNamePL)). Nie pisz wyrazów dźwiękonaśladowczych takich jak Mrrr, Miau, Hihi ani Zzz, bo syntezator je przeliteruje. Jeśli w nagraniu była cisza, powiedz miło że słabo słyszałeś i poproś żeby powiedzieć głośniej."

        let parts: [[String: Any]] = [
            ["text": promptInstruction],
            [
                "inline_data": [
                    "mime_type": mimeType,
                    "data": audioData.base64EncodedString()
                ]
            ]
        ]
        let userContent: [String: Any] = [
            "role": "user",
            "parts": parts
        ]
        let payload: [String: Any] = [
            "system_instruction": [
                "parts": [["text": systemPrompt]]
            ],
            "contents": [userContent],
            "generationConfig": geminiGenerationConfig(model: cleanModel)
        ]

        var req = URLRequest(url: url, timeoutInterval: requestTimeoutSeconds)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(geminiKey, forHTTPHeaderField: "x-goog-api-key")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
        return req
    }

    /// Sends recorded Watch microphone audio directly to Gemini over Wi-Fi and returns a spoken Polish answer.
    public static func sendAudioChat(
        config: AIConfig,
        petState: PetState,
        audioData: Data,
        mimeType: String = "audio/m4a",
        now: Date = Date(),
        calendar: Calendar = Calendar.current,
        session: URLSession = TamagoshiAIClient.directWiFiSession
    ) async -> AIExchangeResult {
        let rawKey = config.activePreset == .gemini ? config.trimmedAPIKey : config.trimmedGeminiKey
        let geminiKey = sanitizeAPIKey(rawKey)
        guard !geminiKey.isEmpty else {
            return AIExchangeResult(
                replyText: "Dodaj klucz Gemini na telefonie, a odpowiem na każde Twoje pytanie!",
                moodDelta: 0,
                isFromAI: false,
                status: .unconfigured
            )
        }

        let preferredModel = config.activePreset == .gemini ? config.model : config.geminiModel
        var candidates = [normalizeGeminiModelSlug(preferredModel)]
        var lastError: AIClientError = .networkFailure("brak sieci")
        var idx = 0
        var didDiscover = false

        while idx < candidates.count {
            let modelName = candidates[idx]
            idx += 1
            do {
                let req = try buildAudioURLRequest(
                    config: config,
                    petState: petState,
                    audioData: audioData,
                    mimeType: mimeType,
                    modelOverride: modelName,
                    now: now,
                    calendar: calendar
                )
                let (data, httpResponse) = try await perform(req, session: session)
                let parsed = try parseAIResponse(provider: .gemini, data: data, httpStatus: httpResponse.statusCode)
                return AIExchangeResult(
                    replyText: parsed.text,
                    moodDelta: parsed.moodDelta,
                    isFromAI: true,
                    status: .okOnline(providerLabel: "Gemini"),
                    geminiModel: parsed.modelVersion ?? modelName
                )
            } catch let err as AIClientError {
                lastError = err
                if case .httpError(let code, _) = err, code == 404 {
                    if idx == candidates.count && !didDiscover {
                        didDiscover = true
                        let alternatives = await alternateGeminiModels(apiKey: geminiKey, excluding: candidates, session: session)
                        candidates.append(contentsOf: alternatives)
                    }
                    continue
                }
                break
            } catch {
                lastError = .networkFailure(error.localizedDescription)
                break
            }
        }

        // Read aloud to a child, so no error codes here. The status keeps the reason for the settings page.
        return AIExchangeResult(
            replyText: "Ojej, nie udało mi się teraz odpowiedzieć. Zapytaj mnie jeszcze raz za chwilkę!",
            moodDelta: 0,
            isFromAI: false,
            status: .fallbackOffline(errorSummary: lastError.shortDescriptionPL)
        )
    }
}
