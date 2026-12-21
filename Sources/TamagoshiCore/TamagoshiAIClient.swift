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
            let clean = snippet.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty {
                return "HTTP \(code)"
            }
            return "HTTP \(code): \(String(clean.prefix(90)))"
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

    public init(replyText: String, moodDelta: Int, isFromAI: Bool, status: AIServiceStatus) {
        self.replyText = replyText
        self.moodDelta = moodDelta
        self.isFromAI = isFromAI
        self.status = status
    }
}

public enum TamagoshiAIClient {
    public static let maxHistoryCount: Int = 10
    public static let maxOutputTokens: Int = 160
    public static let requestTimeoutSeconds: TimeInterval = 18.0

    /// Dedicated URLSession tuned for standalone Apple Watch Series 3 local Wi-Fi (2.4 GHz) without waiting for iPhone BT.
    public static let directWiFiSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = requestTimeoutSeconds
        cfg.timeoutIntervalForResource = 25.0
        cfg.waitsForConnectivity = false
        cfg.allowsExpensiveNetworkAccess = true
        cfg.allowsConstrainedNetworkAccess = true
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg)
    }()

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

    public static func buildURLRequest(
        config: AIConfig,
        petState: PetState,
        history: [ChatTurn],
        userMessage: String,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) throws -> URLRequest {
        guard config.isConfiguredForOnline else {
            throw AIClientError.notConfigured
        }

        let trimmedModel = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let systemPrompt = buildSystemPrompt(config: config, petState: petState, now: now, calendar: calendar)
        let recentTurns = Array(history.suffix(8))

        switch config.provider {
        case .offline:
            throw AIClientError.notConfigured

        case .gemini:
            var normalizedBase = config.trimmedBaseURL
            if !normalizedBase.lowercased().contains("googleapis.com") {
                normalizedBase = "https://generativelanguage.googleapis.com/v1beta"
            }
            if normalizedBase.hasSuffix("/models") {
                normalizedBase = String(normalizedBase.dropLast("/models".count))
            }
            var cleanModel = trimmedModel
            if cleanModel.hasPrefix("models/") {
                cleanModel = String(cleanModel.dropFirst("models/".count))
            }
            if cleanModel.isEmpty {
                cleanModel = "gemini-2.5-flash"
            }
            let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
            let urlString = "\(normalizedBase)/models/\(encodedModel):generateContent"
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

            let generationConfig: [String: Any] = [
                "maxOutputTokens": maxOutputTokens,
                "temperature": 0.85
            ]
            let payload: [String: Any] = [
                "system_instruction": [
                    "parts": [["text": systemPrompt]]
                ],
                "contents": contents,
                "generationConfig": generationConfig
            ]

            var req = URLRequest(url: url, timeoutInterval: requestTimeoutSeconds)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(config.trimmedAPIKey, forHTTPHeaderField: "x-goog-api-key")
            req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])
            return req

        case .openaiCompatible:
            let base = config.trimmedBaseURL
            let urlString = base.hasSuffix("/chat/completions") ? base : "\(base)/chat/completions"
            guard let url = URL(string: urlString) else {
                throw AIClientError.invalidURL(urlString)
            }

            var messages: [[String: String]] = [
                ["role": "system", "content": systemPrompt]
            ]
            for turn in recentTurns {
                let role = turn.role == "user" ? "user" : "assistant"
                messages.append(["role": role, "content": turn.text])
            }
            messages.append(["role": "user", "content": userMessage])

            let payload: [String: Any] = [
                "model": trimmedModel,
                "messages": messages,
                "max_tokens": maxOutputTokens,
                "temperature": 0.85
            ]

            var req = URLRequest(url: url, timeoutInterval: requestTimeoutSeconds)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if !config.trimmedAPIKey.isEmpty {
                req.setValue("Bearer \(config.trimmedAPIKey)", forHTTPHeaderField: "Authorization")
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
                let joined = parts.compactMap { $0["text"] as? String }.joined(separator: " ")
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

        return extractMoodTag(from: extracted)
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
        if !config.isConfiguredForOnline {
            let text = offlineReply(for: userMessage, petState: petState, now: now, calendar: calendar)
            return AIExchangeResult(
                replyText: text,
                moodDelta: 1,
                isFromAI: false,
                status: .unconfigured
            )
        }

        let candidateModels: [String]
        if config.provider == .gemini {
            let defaults = ["gemini-2.5-flash", "gemini-2.0-flash", "gemini-2.5-flash-lite"]
            let primary = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
            var list: [String] = []
            if !primary.isEmpty { list.append(primary) }
            for m in defaults where !list.contains(m) {
                list.append(m)
            }
            candidateModels = list
        } else {
            candidateModels = [config.model]
        }

        var lastError: AIClientError = .networkFailure("brak sieci")
        for candidateModel in candidateModels {
            var attemptConfig = config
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
                let (data, response) = try await session.data(for: request)
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw AIClientError.networkFailure("Brak odpowiedzi HTTP")
                }
                let parsed = try parseAIResponse(
                    provider: attemptConfig.provider,
                    data: data,
                    httpStatus: httpResponse.statusCode
                )
                let label = attemptConfig.activeProviderShortLabel
                return AIExchangeResult(
                    replyText: parsed.text,
                    moodDelta: parsed.moodDelta,
                    isFromAI: true,
                    status: .okOnline(providerLabel: label)
                )
            } catch let err as AIClientError {
                lastError = err
                // Retry next Gemini model only if HTTP 404 (model not found / deprecated)
                if case .httpError(let code, _) = err, code == 404, config.provider == .gemini {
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

    /// Builds a native Gemini multimodal audio request (`inline_data` with `audio/mp4`)
    /// so the Watch can listen in-place without opening the system dictation screen!
    public static func buildAudioURLRequest(
        config: AIConfig,
        petState: PetState,
        audioData: Data,
        mimeType: String = "audio/mp4",
        modelOverride: String? = nil,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) throws -> URLRequest {
        let geminiKey = config.trimmedGeminiKey.isEmpty ? config.trimmedAPIKey : config.trimmedGeminiKey
        guard !geminiKey.isEmpty else {
            throw AIClientError.notConfigured
        }
        guard !audioData.isEmpty else {
            throw AIClientError.emptyResponse
        }

        var cleanModel = (modelOverride ?? config.geminiModel).trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanModel.hasPrefix("models/") {
            cleanModel = String(cleanModel.dropFirst("models/".count))
        }
        if cleanModel.isEmpty {
            cleanModel = "gemini-2.5-flash"
        }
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
            "generationConfig": [
                "maxOutputTokens": maxOutputTokens,
                "temperature": 0.85
            ] as [String: Any]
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
        mimeType: String = "audio/mp4",
        now: Date = Date(),
        calendar: Calendar = Calendar.current,
        session: URLSession = TamagoshiAIClient.directWiFiSession
    ) async -> AIExchangeResult {
        let geminiKey = config.trimmedGeminiKey.isEmpty ? config.trimmedAPIKey : config.trimmedGeminiKey
        guard !geminiKey.isEmpty else {
            return AIExchangeResult(
                replyText: "Dodaj klucz Gemini na telefonie, a odpowiem na każde Twoje pytanie!",
                moodDelta: 0,
                isFromAI: false,
                status: .unconfigured
            )
        }

        let candidates = ["gemini-2.5-flash", "gemini-2.0-flash"]
        var lastError: AIClientError = .networkFailure("brak sieci")

        for modelName in candidates {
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
                let (data, response) = try await session.data(for: req)
                guard let httpResponse = response as? HTTPURLResponse else {
                    throw AIClientError.networkFailure("Brak odpowiedzi HTTP")
                }
                let parsed = try parseAIResponse(provider: .gemini, data: data, httpStatus: httpResponse.statusCode)
                return AIExchangeResult(
                    replyText: parsed.text,
                    moodDelta: parsed.moodDelta,
                    isFromAI: true,
                    status: .okOnline(providerLabel: "Gemini")
                )
            } catch let err as AIClientError {
                lastError = err
                if case .httpError(let code, _) = err, code == 404 {
                    continue
                }
                break
            } catch {
                lastError = .networkFailure(error.localizedDescription)
                break
            }
        }

        return AIExchangeResult(
            replyText: "Ojej, uciekło mi Wi-Fi! Ale i tak bardzo Cię lubię, spróbujmy jeszcze raz!",
            moodDelta: 0,
            isFromAI: false,
            status: .fallbackOffline(errorSummary: lastError.shortDescriptionPL)
        )
    }
}
