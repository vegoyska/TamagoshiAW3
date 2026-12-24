import XCTest
@testable import TamagoshiCore

final class TamagoshiCoreTests: XCTestCase {
    private func warsawCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return cal
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        let cal = warsawCalendar()
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return cal.date(from: comps)!
    }

    func testNightWindowMidnightAndDSTWarsaw() {
        let cal = warsawCalendar()
        // Regular midnight wrap
        XCTAssertFalse(TamagoshiEngine.isNightWindow(at: makeDate(year: 2026, month: 6, day: 15, hour: 22, minute: 29), calendar: cal))
        XCTAssertTrue(TamagoshiEngine.isNightWindow(at: makeDate(year: 2026, month: 6, day: 15, hour: 22, minute: 30), calendar: cal))
        XCTAssertTrue(TamagoshiEngine.isNightWindow(at: makeDate(year: 2026, month: 6, day: 16, hour: 1, minute: 15), calendar: cal))
        XCTAssertTrue(TamagoshiEngine.isNightWindow(at: makeDate(year: 2026, month: 6, day: 16, hour: 6, minute: 59), calendar: cal))
        XCTAssertFalse(TamagoshiEngine.isNightWindow(at: makeDate(year: 2026, month: 6, day: 16, hour: 7, minute: 0), calendar: cal))

        // Spring DST 23h night (2026-03-29 Europe/Warsaw jumps 02:00 -> 03:00)
        let beforeSpring = makeDate(year: 2026, month: 3, day: 28, hour: 23, minute: 30)
        let afterSpring = makeDate(year: 2026, month: 3, day: 29, hour: 3, minute: 30)
        XCTAssertEqual(afterSpring.timeIntervalSince(beforeSpring), 3.0 * 3600.0, accuracy: 1.0)
        XCTAssertTrue(TamagoshiEngine.isNightWindow(at: afterSpring, calendar: cal))

        // Autumn DST 25h night (2026-10-25 Europe/Warsaw repeats 02:00..03:00)
        let beforeAutumn = makeDate(year: 2026, month: 10, day: 24, hour: 23, minute: 30)
        let afterAutumn = makeDate(year: 2026, month: 10, day: 25, hour: 4, minute: 30)
        XCTAssertEqual(afterAutumn.timeIntervalSince(beforeAutumn), 6.0 * 3600.0, accuracy: 1.0)
        XCTAssertTrue(TamagoshiEngine.isNightWindow(at: afterAutumn, calendar: cal))
    }

    func testNegativeClockDeltaDoesNotCorruptState() {
        let t1 = makeDate(year: 2026, month: 12, day: 18, hour: 14, minute: 0)
        let t0 = t1.addingTimeInterval(-3600)
        var state = PetState(stage: .baby, hunger: 75, happiness: 80, energy: 70, hygiene: 90, createdAt: t1, lastUpdatedAt: t1, lastPoopCheckAt: t1)
        TamagoshiEngine.advanceTime(state: &state, now: t0, calendar: warsawCalendar())
        XCTAssertEqual(state.hunger, 75)
        XCTAssertEqual(state.energy, 70)
        XCTAssertEqual(state.lastUpdatedAt, t1)
    }

    func testEvolutionAndPetCooldownHysteresis() {
        let t0 = makeDate(year: 2026, month: 12, day: 18, hour: 12, minute: 0)
        var state = PetState(stage: .egg, xp: 10, createdAt: t0, lastUpdatedAt: t0, lastPoopCheckAt: t0)
        let outcome = TamagoshiEngine.perform(.feed, state: &state, now: t0, calendar: warsawCalendar())
        XCTAssertEqual(outcome.evolvedTo, .baby)
        XCTAssertEqual(state.stage, .baby)

        let xpBefore = state.xp
        _ = TamagoshiEngine.perform(.pet, state: &state, now: t0.addingTimeInterval(1), calendar: warsawCalendar())
        XCTAssertEqual(state.xp, xpBefore + 3)

        // Second pet within 15s cooldown gives 0 XP
        _ = TamagoshiEngine.perform(.pet, state: &state, now: t0.addingTimeInterval(5), calendar: warsawCalendar())
        XCTAssertEqual(state.xp, xpBefore + 3)

        // After 16s cooldown gives +3 XP again
        _ = TamagoshiEngine.perform(.pet, state: &state, now: t0.addingTimeInterval(17), calendar: warsawCalendar())
        XCTAssertEqual(state.xp, xpBefore + 6)
    }

    func testLongOfflineEntersHibernationAndRevivesCleanly() {
        let t0 = makeDate(year: 2026, month: 12, day: 1, hour: 12, minute: 0)
        let tLater = t0.addingTimeInterval(72 * 3600)
        var state = PetState(stage: .teen, hunger: 50, happiness: 50, energy: 50, hygiene: 50, createdAt: t0, lastUpdatedAt: t0, lastPoopCheckAt: t0)
        TamagoshiEngine.advanceTime(state: &state, now: tLater, calendar: warsawCalendar())
        XCTAssertTrue(state.isHibernating)
        XCTAssertEqual(state.hunger, 0)
        XCTAssertEqual(state.energy, 0)

        let feedAttempt = TamagoshiEngine.perform(.feed, state: &state, now: tLater, calendar: warsawCalendar())
        XCTAssertFalse(feedAttempt.didApply)

        let revive = TamagoshiEngine.perform(.revive, state: &state, now: tLater, calendar: warsawCalendar())
        XCTAssertTrue(revive.didApply)
        XCTAssertFalse(state.isHibernating)
        XCTAssertEqual(state.hunger, 60)
        XCTAssertEqual(state.energy, 60)
        XCTAssertEqual(state.happiness, 60)
        XCTAssertEqual(state.hygiene, 80)
    }

    func testGeminiRequestUsesHeaderNotQueryKeyAndParsesMoodTag() throws {
        let config = AIConfig(provider: .gemini, apiKey: "TEST_SECRET_KEY", model: "gemini-2.5-flash")
        let req = try TamagoshiAIClient.buildURLRequest(
            config: config,
            petState: PetState(),
            history: [],
            userMessage: "Cześć Piksel!"
        )
        XCTAssertEqual(req.value(forHTTPHeaderField: "x-goog-api-key"), "TEST_SECRET_KEY")
        XCTAssertFalse(req.url?.absoluteString.contains("TEST_SECRET_KEY") ?? true)

        let json = """
        {"candidates":[{"content":{"parts":[{"text":"Hej! Jestem gotowy na akcję! [MOOD:+7]"}]}}]}
        """.data(using: .utf8)!
        let parsed = try TamagoshiAIClient.parseAIResponse(provider: .gemini, data: json, httpStatus: 200)
        XCTAssertEqual(parsed.text, "Hej! Jestem gotowy na akcję!")
        XCTAssertEqual(parsed.moodDelta, 7)
    }

    func testNon200ThrowsTypedHTTPError() {
        let errBody = "{\"error\":\"rate limit\"}".data(using: .utf8)!
        XCTAssertThrowsError(try TamagoshiAIClient.parseAIResponse(provider: .openaiCompatible, data: errBody, httpStatus: 429)) { error in
            guard case AIClientError.httpError(let code, _) = error else {
                XCTFail("Expected httpError, got \(error)")
                return
            }
            XCTAssertEqual(code, 429)
        }
    }

    func testSeparateGeminiAndGrokKeysAndDirectWiFiDefaults() throws {
        var config = AIConfig(
            geminiAPIKey: "GEM_KEY_123",
            grokAPIKey: "XAI_KEY_456"
        )
        XCTAssertEqual(config.networkMode, .directWiFi)
        XCTAssertEqual(config.orientationMode, .landscapeLeft)
        XCTAssertEqual(config.petSpecies, .bunny)
        XCTAssertEqual(config.trimmedAPIKey, "GEM_KEY_123")

        // Switch to Grok without losing Gemini key
        config.applyPreset(.grok)
        XCTAssertEqual(config.provider, .openaiCompatible)
        XCTAssertEqual(config.baseURL, "https://api.x.ai/v1")
        XCTAssertEqual(config.trimmedAPIKey, "XAI_KEY_456")
        XCTAssertEqual(config.trimmedGeminiKey, "GEM_KEY_123")

        let grokReq = try TamagoshiAIClient.buildURLRequest(
            config: config,
            petState: PetState(),
            history: [],
            userMessage: "Hej Grok!"
        )
        XCTAssertEqual(grokReq.value(forHTTPHeaderField: "Authorization"), "Bearer XAI_KEY_456")

        // Round-trip Codable persistence preserves both keys, species, and modes
        config.petSpecies = .kitty
        let encoded = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AIConfig.self, from: encoded)
        XCTAssertEqual(decoded.trimmedGeminiKey, "GEM_KEY_123")
        XCTAssertEqual(decoded.trimmedGrokKey, "XAI_KEY_456")
        XCTAssertEqual(decoded.networkMode, .directWiFi)
        XCTAssertEqual(decoded.orientationMode, .landscapeLeft)
        XCTAssertEqual(decoded.petSpecies, .kitty)
        XCTAssertFalse(decoded.crownAutoConfirm)

        // Gemini URL & provider normalizer prevents HTTP 404 even when provider/baseURL/model/key are corrupted!
        let brokenGemini = AIConfig(
            activePreset: .gemini,
            provider: .openaiCompatible,
            geminiAPIKey: "  Bearer \"AIza_GEM_KEY_123\" \n",
            baseURL: "https://generativelanguage.googleapis.com/v1beta/openai",
            model: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
        )
        let fixedReq = try TamagoshiAIClient.buildURLRequest(
            config: brokenGemini,
            petState: PetState(),
            history: [],
            userMessage: "Test"
        )
        XCTAssertEqual(
            fixedReq.url?.absoluteString,
            "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
        )
        XCTAssertEqual(fixedReq.value(forHTTPHeaderField: "x-goog-api-key"), "AIza_GEM_KEY_123")
    }

    func testGeminiAudioURLRequestEncodesInlineAudioWithHeaderKey() throws {
        let cfg = AIConfig(geminiAPIKey: "AUDIO_TEST_KEY")
        let dummyAudio = Data([0x00, 0x01, 0x02, 0x03, 0x04])
        let req = try TamagoshiAIClient.buildAudioURLRequest(
            config: cfg,
            petState: PetState(),
            audioData: dummyAudio
        )
        XCTAssertEqual(req.value(forHTTPHeaderField: "x-goog-api-key"), "AUDIO_TEST_KEY")
        XCTAssertFalse(req.url?.absoluteString.contains("AUDIO_TEST_KEY") ?? true)
        let bodyData = try XCTUnwrap(req.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        let contents = try XCTUnwrap(json["contents"] as? [[String: Any]])
        let parts = try XCTUnwrap(contents.first?["parts"] as? [[String: Any]])
        let inlineData = try XCTUnwrap(parts.last?["inline_data"] as? [String: Any])
        XCTAssertEqual(inlineData["mime_type"] as? String, "audio/m4a")
        XCTAssertEqual(inlineData["data"] as? String, dummyAudio.base64EncodedString())
        let body = String(data: bodyData, encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("audio/m4a"))
        XCTAssertTrue(body.contains(dummyAudio.base64EncodedString()))
    }

    func testPolishTTSSanitizerStripsOnomatopoeiaWithoutCorruptingRealWords() {
        XCTAssertEqual(
            TamagoshiAIClient.sanitizeForPolishTTS("Mrrr... Ale milutko!"),
            "Ale milutko!"
        )
        XCTAssertEqual(
            TamagoshiAIClient.sanitizeForPolishTTS("Miau! Hihi, Zzz... Cześć!"),
            "Cześć!"
        )
        XCTAssertEqual(
            TamagoshiAIClient.sanitizeForPolishTTS("Kotek mruczy, a brzuszek jest pełny!"),
            "Kotek mruczy, a brzuszek jest pełny!"
        )
        XCTAssertEqual(
            TamagoshiAIClient.sanitizeForPolishTTS("Mniam mniam! Pyszna babeczka!"),
            "Pyszna babeczka!"
        )
    }

    func testCrownMapperLeftRightDirectionAndClamping() {
        let leftRange = WatchCrownMapper.crownRange(orientation: .landscapeLeft, count: 7)
        XCTAssertEqual(leftRange.from, -6.0)
        XCTAssertEqual(leftRange.through, 0.0)
        // Rolling thumb RIGHT on bottom-right crown decreases raw crownValue -> moves index RIGHT (0 -> 1 -> 6)
        XCTAssertEqual(WatchCrownMapper.selectedIndex(crownValue: 0.0, orientation: .landscapeLeft, count: 7), 0)
        XCTAssertEqual(WatchCrownMapper.selectedIndex(crownValue: -1.0, orientation: .landscapeLeft, count: 7), 1)
        XCTAssertEqual(WatchCrownMapper.selectedIndex(crownValue: -6.0, orientation: .landscapeLeft, count: 7), 6)
        // Out-of-bounds clamping
        XCTAssertEqual(WatchCrownMapper.selectedIndex(crownValue: 4.0, orientation: .landscapeLeft, count: 7), 0)
        XCTAssertEqual(WatchCrownMapper.selectedIndex(crownValue: -99.0, orientation: .landscapeLeft, count: 7), 6)
        // Inverse round-trip
        XCTAssertEqual(WatchCrownMapper.crownValue(forIndex: 3, orientation: .landscapeLeft, count: 7), -3.0)
        XCTAssertEqual(WatchCrownMapper.crownValue(forIndex: 3, orientation: .landscapeRight, count: 7), 3.0)
    }

    func testMemoryGameEnginePairsMatchMismatchLockAndWin() {
        var game = MemoryGameEngine(pairCount: 4, shuffled: false)
        XCTAssertEqual(game.cards.count, 8)
        XCTAssertFalse(game.isWon)

        // Every symbol appears exactly twice
        var counts: [MemorySymbol: Int] = [:]
        for card in game.cards {
            counts[card.symbol, default: 0] += 1
        }
        XCTAssertEqual(counts.count, 4)
        for (_, cnt) in counts {
            XCTAssertEqual(cnt, 2)
        }

        // Unshuffled layout is [s0, s1, s2, s3, s0, s1, s2, s3]
        XCTAssertEqual(game.flipCard(at: 0), .firstCardFlipped)
        // Re-tapping the same card must be ignored (no self-match!)
        XCTAssertEqual(game.flipCard(at: 0), .ignored)
        // Mismatch locks input until resolved
        XCTAssertEqual(game.flipCard(at: 1), .mismatched(firstIndex: 0, secondIndex: 1))
        XCTAssertTrue(game.isLockedForMismatch)
        XCTAssertEqual(game.flipCard(at: 2), .ignored)

        game.resolveMismatch(firstIndex: 0, secondIndex: 1)
        XCTAssertFalse(game.isLockedForMismatch)
        XCTAssertFalse(game.cards[0].isFaceUp)
        XCTAssertFalse(game.cards[1].isFaceUp)

        // Match all 4 pairs cleanly
        for p in 0..<4 {
            XCTAssertEqual(game.flipCard(at: p), .firstCardFlipped)
            XCTAssertEqual(game.flipCard(at: p + 4), .matched(allCleared: p == 3))
        }
        XCTAssertTrue(game.isWon)
        XCTAssertEqual(game.matchedPairs, 4)
        // Further taps after win are ignored
        XCTAssertEqual(game.flipCard(at: 0), .ignored)
    }

    func testWatchMotionClassifierShakeUpsideDownAndGentleRock() {
        var clf = WatchMotionClassifier()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        // 1) Shake: two peaks >= 1.65 G within 0.85s trigger .shake, then cooldown blocks immediate repeat
        XCTAssertNil(clf.processSample(gx: 0.9, gy: 0.0, ax: 1.9, ay: 0.0, az: 0.0, orientation: .landscapeLeft, now: t0))
        XCTAssertEqual(
            clf.processSample(gx: 0.9, gy: 0.0, ax: -1.9, ay: 0.0, az: 0.0, orientation: .landscapeLeft, now: t0.addingTimeInterval(0.25)),
            .shake
        )
        XCTAssertNil(clf.processSample(gx: 0.9, gy: 0.0, ax: 2.0, ay: 0.0, az: 0.0, orientation: .landscapeLeft, now: t0.addingTimeInterval(0.6)))
        XCTAssertNil(clf.processSample(gx: 0.9, gy: 0.0, ax: -2.0, ay: 0.0, az: 0.0, orientation: .landscapeLeft, now: t0.addingTimeInterval(0.8)))

        // 2) Upside-Down in .landscapeLeft means gravity gx <= -0.68 held for >= 0.9s
        let tUp = t0.addingTimeInterval(10.0)
        XCTAssertNil(clf.processSample(gx: -0.85, gy: 0.0, ax: 0, ay: 0, az: 0, orientation: .landscapeLeft, now: tUp))
        XCTAssertEqual(
            clf.processSample(gx: -0.85, gy: 0.0, ax: 0, ay: 0, az: 0, orientation: .landscapeLeft, now: tUp.addingTimeInterval(1.0)),
            .upsideDown
        )

        // 3) Gentle cradle rocking: 4 smooth alternating left/right tilts (|gy| >= 0.35 in landscapeLeft) with low G
        let tRock = t0.addingTimeInterval(25.0)
        XCTAssertNil(clf.processSample(gx: 0.85, gy: 0.50, ax: 0.1, ay: 0.1, az: 0.0, orientation: .landscapeLeft, now: tRock))
        XCTAssertNil(clf.processSample(gx: 0.85, gy: -0.50, ax: 0.1, ay: 0.1, az: 0.0, orientation: .landscapeLeft, now: tRock.addingTimeInterval(0.6)))
        XCTAssertNil(clf.processSample(gx: 0.85, gy: 0.50, ax: 0.1, ay: 0.1, az: 0.0, orientation: .landscapeLeft, now: tRock.addingTimeInterval(1.2)))
        XCTAssertEqual(
            clf.processSample(gx: 0.85, gy: -0.50, ax: 0.1, ay: 0.1, az: 0.0, orientation: .landscapeLeft, now: tRock.addingTimeInterval(1.8)),
            .gentleRock
        )
    }

    func testMultiTapResolverSeparates1x2x3xSleepAnd4xAIAgent() {
        XCTAssertEqual(MultiTapResolver.resolve(tapCount: 1), .confirmMenuOrTouchPet)
        XCTAssertEqual(MultiTapResolver.resolve(tapCount: 2), .confirmMenuOrTouchPet)
        XCTAssertEqual(MultiTapResolver.resolve(tapCount: 3), .toggleSleep)
        XCTAssertEqual(MultiTapResolver.resolve(tapCount: 4), .startAIVoiceAgent)
        XCTAssertEqual(MultiTapResolver.resolve(tapCount: 5), .startAIVoiceAgent)
    }

    func testBalloonPopGameEngineSpawnsFliesScoresAndFinishes() {
        var balloonGame = BalloonPopGameEngine(roundDuration: 10.0)
        balloonGame.spawnBalloon(normX: 0.4, kind: .pink)
        balloonGame.spawnBalloon(normX: 0.7, kind: .starBonus)
        XCTAssertEqual(balloonGame.balloons.count, 2)

        let startY = balloonGame.balloons[0].normY
        balloonGame.step(dt: 0.5)
        XCTAssertLessThan(balloonGame.balloons[0].normY, startY)

        let firstID = balloonGame.balloons[0].id
        let secondID = balloonGame.balloons[1].id
        XCTAssertEqual(balloonGame.popBalloon(id: firstID), .pink)
        XCTAssertEqual(balloonGame.popBalloon(id: secondID), .starBonus)
        XCTAssertEqual(balloonGame.score, 4)
        XCTAssertEqual(balloonGame.poppedCount, 2)

        // Stepping past roundDuration finishes cleanly and blocks late pops
        balloonGame.spawnBalloon(normX: 0.5, kind: .mint)
        let lateID = balloonGame.balloons[0].id
        balloonGame.step(dt: 12.0)
        XCTAssertTrue(balloonGame.isFinished)
        XCTAssertNil(balloonGame.popBalloon(id: lateID))
    }
}


private final class GeminiModelStub: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        let status: Int
        let body: String
        switch url.path {
        case "/v1beta/models":
            status = 200
            body = #"{"models":[{"name":"models/gemini-flash-9","supportedGenerationMethods":["generateContent"]},{"name":"models/gemini-flash-8","supportedGenerationMethods":["generateContent"]}]}"#
        case "/v1beta/models/gemini-2.5-flash:generateContent":
            // Like a model that refuses the thinking setting.
            let refused = Self.body(of: request).contains("thinkingConfig")
            status = refused ? 400 : 200
            body = refused ? "{}" : #"{"candidates":[{"content":{"parts":[{"text":"Hmm","thought":true},{"text":"Hau! [MOOD:+2]"}]}}]}"#
        case "/v1beta/models/gemini-flash-8:generateContent":
            status = 200
            body = #"{"modelVersion":"gemini-revision-42","candidates":[{"content":{"parts":[{"text":"Tak!"}]}}]}"#
        default:
            status = 404
            body = "{}"
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private static func body(of request: URLRequest) -> String {
        guard let stream = request.httpBodyStream else { return String(decoding: request.httpBody ?? Data(), as: UTF8.self) }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { return String(decoding: data, as: UTF8.self) }
            data.append(contentsOf: buffer[0..<count])
        }
    }
}

final class GeminiRecoveryTests: XCTestCase {
    func testTextAndVoiceRecoverWhenFirstListedModelAlsoReturns404() async {
        let settings = URLSessionConfiguration.ephemeral
        settings.protocolClasses = [GeminiModelStub.self]
        let session = URLSession(configuration: settings)
        defer { session.invalidateAndCancel() }
        let config = AIConfig(provider: .gemini, apiKey: "test", model: "gemini-retired")
        let text = await TamagoshiAIClient.sendChat(config: config, petState: PetState(), history: [], userMessage: "Hej", session: session)
        let voice = await TamagoshiAIClient.sendAudioChat(config: config, petState: PetState(), audioData: Data([1]), session: session)
        XCTAssertTrue(text.isFromAI)
        XCTAssertTrue(voice.isFromAI)
        XCTAssertEqual(text.geminiModel, "gemini-revision-42")
        XCTAssertEqual(voice.geminiModel, "gemini-revision-42")
    }

    func testTextAndVoiceAskAgainWhenModelRefusesThinkingSetting() async {
        let settings = URLSessionConfiguration.ephemeral
        settings.protocolClasses = [GeminiModelStub.self]
        let session = URLSession(configuration: settings)
        defer { session.invalidateAndCancel() }
        let config = AIConfig(provider: .gemini, apiKey: "test", model: "gemini-2.5-flash")
        let text = await TamagoshiAIClient.sendChat(config: config, petState: PetState(), history: [], userMessage: "Hej", session: session)
        let voice = await TamagoshiAIClient.sendAudioChat(config: config, petState: PetState(), audioData: Data([1]), session: session)
        for reply in [text, voice] {
            XCTAssertTrue(reply.isFromAI)
            XCTAssertEqual(reply.replyText, "Hau!", "hidden thoughts are not read aloud")
            XCTAssertEqual(reply.moodDelta, 2)
        }
    }

    func testThinkingIsKeptLowForEachGeminiFamily() throws {
        func thinking(_ model: String, audio: Bool) throws -> [String: Any]? {
            let config = AIConfig(provider: .gemini, apiKey: "test", model: model)
            let request = audio
                ? try TamagoshiAIClient.buildAudioURLRequest(config: config, petState: PetState(), audioData: Data([1]), modelOverride: model)
                : try TamagoshiAIClient.buildURLRequest(config: config, petState: PetState(), history: [], userMessage: "Hej")
            let root = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
            let generation = try XCTUnwrap(root["generationConfig"] as? [String: Any])
            XCTAssertEqual(generation["maxOutputTokens"] as? Int, TamagoshiAIClient.geminiMaxOutputTokens)
            return generation["thinkingConfig"] as? [String: Any]
        }
        for audio in [false, true] {
            XCTAssertEqual(try thinking("gemini-2.5-flash", audio: audio)?["thinkingBudget"] as? Int, 0)
            XCTAssertEqual(try thinking("gemini-2.5-flash-lite", audio: audio)?["thinkingBudget"] as? Int, 0)
            XCTAssertEqual(try thinking("gemini-2.5-pro", audio: audio)?["thinkingBudget"] as? Int, 128)
            XCTAssertEqual(try thinking("gemini-3.6-flash", audio: audio)?["thinkingLevel"] as? String, "low")
            XCTAssertNil(try thinking("gemini-flash-latest", audio: audio))
        }
    }
}

@MainActor
private final class RecordingMenuTarget: WatchMenuTarget {
    var events: [WatchCarouselAction] = []
    func tapPet() { events.append(.pet) }
    func startSpoonFeeding() { events.append(.feed) }
    func openMiniGame() { events.append(.miniGame) }
    func tellFairytaleStory() { events.append(.story) }
    func startInPlaceVoiceQuestion() { events.append(.chat) }
    func cleanPoopAndBubbleWash() { events.append(.clean) }
    func openSettings() { events.append(.settings) }
}

final class MenuAndLifeTests: XCTestCase {
    @MainActor
    func testEveryIconDispatchesExactlyOnceInEachOrientation() async {
        let icons: [WatchCarouselAction] = [.pet, .feed, .miniGame, .story, .chat, .clean, .settings]
        XCTAssertEqual(icons, WatchCarouselAction.allCases)
        for orientation in WatchOrientationMode.allCases {
            let target = RecordingMenuTarget()
            for (index, _) in icons.enumerated() {
                let rotation = WatchCrownMapper.crownValue(forIndex: index, orientation: orientation, count: icons.count)
                let selected = WatchCrownMapper.selectedIndex(crownValue: rotation, orientation: orientation, count: icons.count)
                icons[selected].activate(on: target)
            }
            XCTAssertEqual(target.events, icons)
        }
    }

    func testRestIsCreditedOnceBeforeWakeAndGameScore() {
        let start = Date()
        let wake = start.addingTimeInterval(15 * 60)
        var pet = PetState(stage: .baby, energy: 0, isSleeping: true, lastUpdatedAt: start)
        TamagoshiEngine.resumeAfterLaunch(state: &pet, now: wake)
        XCTAssertEqual(pet.energy, 15, accuracy: 0.001)
        XCTAssertFalse(pet.isSleeping)
        TamagoshiEngine.prepareForMenuAction(.miniGame, state: &pet, now: wake)
        XCTAssertEqual(pet.energy, 15, accuracy: 0.001)
        let result = TamagoshiEngine.perform(.miniGameScore(2), state: &pet, now: wake)
        XCTAssertTrue(result.didApply)
        XCTAssertEqual(pet.energy, 10)
        XCTAssertEqual(pet.xp, 6)
        XCTAssertEqual(pet.stage, .baby)
    }

    func testEveryIconWhileSleepingOrHibernatingAcrossLifeStages() {
        let now = Date()
        for stage in PetStage.allCases {
            for icon in WatchCarouselAction.allCases {
                for hibernating in [false, true] {
                    var pet = PetState(stage: stage, energy: 0, isSleeping: !hibernating,
                                       isHibernating: hibernating, lastUpdatedAt: now)
                    TamagoshiEngine.prepareForMenuAction(icon, state: &pet, now: now)
                    XCTAssertEqual(pet.isHibernating, icon == .settings && hibernating)
                    XCTAssertEqual(pet.isSleeping, icon == .settings && !hibernating)
                    XCTAssertEqual(pet.stage, stage)
                    XCTAssertEqual(pet.energy, hibernating && icon != .settings ? 60 : 0)
                }
            }
        }
    }

    func testRepeatedSleepAndWakeCannotGenerateInstantEnergy() {
        let now = Date()
        var pet = PetState(stage: .baby, energy: 8, lastUpdatedAt: now)
        for _ in 0..<4 {
            _ = TamagoshiEngine.perform(.toggleSleep, state: &pet, now: now)
        }
        XCTAssertFalse(pet.isSleeping)
        XCTAssertEqual(pet.energy, 8)
        _ = TamagoshiEngine.perform(.toggleSleep, state: &pet, now: now)
        TamagoshiEngine.resumeAfterLaunch(state: &pet, now: now.addingTimeInterval(8 * 3600))
        XCTAssertEqual(pet.energy, 100)
    }
}
