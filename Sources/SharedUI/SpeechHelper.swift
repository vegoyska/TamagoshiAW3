import Foundation
import AVFoundation

/// Synthesized realistic animal & cartoon emotion sound effects for Apple Watch Series 3 speaker.
public enum KawaiiSoundEffect: String, CaseIterable {
    case kittyMeow
    case kittyPurr
    case bunnyChirp
    case turtleBoop
    case glassKnock
    case munch
    case bubbles
    case lullaby
    case wakeChime
    case sneeze
    case giggle
    case earBliss
    case cardFlip
    case cardMatch
    case cardMismatch
    case balloonPop
    case traceeChirp
}

/// Realistic synthesized animal/cartoon sound effects + natural warm Polish voice (Kicia Kocia style)
/// optimized for Apple Watch Series 3 speaker (watchOS 8.0, 32-bit armv7k safe).
public final class SpeechHelper: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate {
    public static let shared = SpeechHelper()

    /// Live callbacks for Muse-style amplitude-driven lip-sync & iridescent speaking aura!
    public var onMouthOpenChanged: ((Bool) -> Void)?
    public var onSpeakingActiveChanged: ((Bool) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var effectPlayer: AVAudioPlayer?
    private var voicePlayer: AVAudioPlayer?
    private var voiceCompletion: (() -> Void)?
    private var pendingSpeechWork: DispatchWorkItem?
    private var lipSyncTimer: Timer?
    private var lipToggleFallback: Bool = false
    private var isSessionConfigured: Bool = false
    private var wavCache: [KawaiiSoundEffect: Data] = [:]
    private let cacheLock = NSLock()
    private let sampleRate: Double = 22050.0

    private override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
    }

    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if player === voicePlayer {
            stopLipSync()
            let cb = voiceCompletion
            voiceCompletion = nil
            DispatchQueue.main.async {
                cb?()
            }
        }
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        startLipSync(usePlayerMeters: false)
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        stopLipSync()
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        stopLipSync()
    }

    private func startLipSync(usePlayerMeters: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.lipSyncTimer?.invalidate()
            self.onSpeakingActiveChanged?(true)
            self.lipSyncTimer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { [weak self] t in
                guard let self = self else {
                    t.invalidate()
                    return
                }
                if usePlayerMeters, let vp = self.voicePlayer, vp.isPlaying {
                    vp.updateMeters()
                    let pwr = vp.averagePower(forChannel: 0)
                    self.onMouthOpenChanged?(pwr > -25.0)
                } else if self.synthesizer.isSpeaking {
                    self.lipToggleFallback.toggle()
                    self.onMouthOpenChanged?(self.lipToggleFallback)
                } else {
                    self.stopLipSync()
                }
            }
        }
    }

    private func stopLipSync() {
        DispatchQueue.main.async { [weak self] in
            self?.lipSyncTimer?.invalidate()
            self?.lipSyncTimer = nil
            self?.onMouthOpenChanged?(false)
            self?.onSpeakingActiveChanged?(false)
        }
    }

    private func configureAudioSession() {
        #if os(iOS) || os(watchOS)
        let session = AVAudioSession.sharedInstance()
        // Activating the session blocks the main thread, so do it once and not on every tap.
        // While the microphone is open, .playAndRecord can play sounds as well.
        if isSessionConfigured && (session.category == .playback || session.category == .playAndRecord) {
            return
        }
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            isSessionConfigured = true
        } catch {
            // Non-fatal on simulator or restricted audio states
        }
        #endif
    }

    /// Selects the highest-quality natural Polish voice installed on the device.
    private func bestPolishVoice() -> AVSpeechSynthesisVoice? {
        let polishVoices = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased().hasPrefix("pl")
        }
        if let enhanced = polishVoices.first(where: { $0.quality == .enhanced }) {
            return enhanced
        }
        return polishVoices.first ?? AVSpeechSynthesisVoice(language: "pl-PL") ?? AVSpeechSynthesisVoice(language: "en-US")
    }

    /// Maps emotion sound effects to real recorded acoustic MP3 assets bundled in Resources/watchOS/Sounds!
    private func bundledRealSFXName(for effect: KawaiiSoundEffect) -> String? {
        switch effect {
        case .sneeze:
            return "sfx_real_sneeze"
        case .giggle:
            return "sfx_real_giggle"
        case .kittyPurr, .earBliss:
            return "sfx_real_purr"
        case .kittyMeow:
            return "sfx_real_meow"
        default:
            return nil
        }
    }

    /// Plays a real recorded acoustic emotion sound (or synthesized musical/UI effect) immediately from Watch speaker.
    public func playEffect(_ effect: KawaiiSoundEffect, enabled: Bool) {
        guard enabled else { return }
        configureAudioSession()

        if let mp3Name = bundledRealSFXName(for: effect),
           let url = Bundle.main.url(forResource: mp3Name, withExtension: "mp3") {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.volume = 0.92
                    player.prepareToPlay()
                    player.play()
                    self.effectPlayer = player
                } catch {
                    self.playSynthesizedFallback(effect)
                }
            }
            return
        }

        playSynthesizedFallback(effect)
    }

    /// Builds the synthesized sounds in the background, so the first tap does not wait for them.
    public func prewarmEffects() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            for effect in KawaiiSoundEffect.allCases where self?.bundledRealSFXName(for: effect) == nil {
                _ = self?.cachedWAV(for: effect)
            }
        }
    }

    private func playSynthesizedFallback(_ effect: KawaiiSoundEffect) {
        let wavData = cachedWAV(for: effect)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            do {
                let player = try AVAudioPlayer(data: wavData)
                player.volume = 0.85
                player.prepareToPlay()
                player.play()
                self.effectPlayer = player
            } catch {
                // Ignore audio player error on unsupported audio routes
            }
        }
    }

    /// Plays a bundled studio fairytale Polish MP3 voice clip (clean, warm, zero robotics!),
    /// optionally calling `onComplete` right when the clip finishes playing.
    public func playVoiceClip(
        _ clipName: String,
        fallbackText: String,
        enabled: Bool,
        onComplete: (() -> Void)? = nil
    ) {
        guard enabled else {
            onComplete?()
            return
        }
        // A delayed line from the previous reaction must not cut this clip off.
        pendingSpeechWork?.cancel()
        configureAudioSession()

        if let url = Bundle.main.url(forResource: clipName, withExtension: "mp3") {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if self.synthesizer.isSpeaking {
                    self.synthesizer.stopSpeaking(at: .immediate)
                }
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.delegate = self
                    player.isMeteringEnabled = true
                    player.volume = 1.0
                    player.prepareToPlay()
                    self.voiceCompletion = onComplete
                    self.voicePlayer = player
                    player.play()
                    self.startLipSync(usePlayerMeters: true)
                } catch {
                    self.voiceCompletion = nil
                    self.speak(fallbackText, enabled: true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { onComplete?() }
                }
            }
        } else {
            speak(fallbackText, enabled: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { onComplete?() }
        }
    }

    /// Plays a cute animal/cartoon sound effect first, then a crystal-clear studio fairytale voice clip!
    public func playEffectAndVoiceClip(
        _ effect: KawaiiSoundEffect,
        clipName: String,
        fallbackText: String,
        enabled: Bool,
        delaySeconds: Double = 0.36
    ) {
        guard enabled else { return }
        pendingSpeechWork?.cancel()
        playEffect(effect, enabled: true)

        let work = DispatchWorkItem { [weak self] in
            self?.playVoiceClip(clipName, fallbackText: fallbackText, enabled: true)
        }
        pendingSpeechWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds, execute: work)
    }

    /// Plays a realistic animal sound effect first, then speaks a warm natural Polish phrase.
    public func playEffectAndSpeak(_ effect: KawaiiSoundEffect, text: String, enabled: Bool, delaySeconds: Double = 0.36) {
        guard enabled else { return }
        pendingSpeechWork?.cancel()
        playEffect(effect, enabled: true)

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let work = DispatchWorkItem { [weak self] in
            self?.speak(trimmed, enabled: true)
        }
        pendingSpeechWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delaySeconds, execute: work)
    }

    /// Delegates to TamagoshiAIClient.sanitizeForPolishTTS so live AI replies never spell out "Mrrr"/"Zzz"/"Hihi".
    public static func sanitizeForPolishTTS(_ text: String) -> String {
        return TamagoshiAIClient.sanitizeForPolishTTS(text)
    }

    /// Speaks Polish text in a warm, natural, gentle storybook tone (avoiding harsh robotic high pitch).
    public func speak(_ text: String, enabled: Bool) {
        guard enabled else { return }
        let trimmed = Self.sanitizeForPolishTTS(text)
        guard !trimmed.isEmpty else { return }

        configureAudioSession()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        pendingSpeechWork?.cancel()
        voicePlayer?.stop()
        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = bestPolishVoice()
        // Gentle, warm, soothing Polish storybook tone (no piercing high pitch!)
        utterance.pitchMultiplier = 1.05
        utterance.rate = 0.44
        utterance.volume = 0.95
        utterance.preUtteranceDelay = 0.03
        synthesizer.speak(utterance)
    }

    public func stop() {
        pendingSpeechWork?.cancel()
        pendingSpeechWork = nil
        voiceCompletion = nil
        effectPlayer?.stop()
        voicePlayer?.stop()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        stopLipSync()
    }

    // MARK: - Realistic In-Memory 16-bit PCM WAV Synthesizer (Pure Swift, Zero Dependencies)

    private func cachedWAV(for effect: KawaiiSoundEffect) -> Data {
        cacheLock.lock()
        if let existing = wavCache[effect] {
            cacheLock.unlock()
            return existing
        }
        cacheLock.unlock()

        let samples: [Double]
        switch effect {
        case .kittyMeow:    samples = synthKittyMeow()
        case .kittyPurr:    samples = synthKittyPurr()
        case .bunnyChirp:   samples = synthBunnyChirp()
        case .turtleBoop:   samples = synthTurtleBoop()
        case .glassKnock:   samples = synthGlassKnock()
        case .munch:        samples = synthMunch()
        case .bubbles:      samples = synthBubbles()
        case .lullaby:      samples = synthLullaby()
        case .wakeChime:    samples = synthWakeChime()
        case .sneeze:       samples = synthSneeze()
        case .giggle:       samples = synthGiggle()
        case .earBliss:     samples = synthEarBliss()
        case .cardFlip:     samples = synthCardFlip()
        case .cardMatch:    samples = synthCardMatch()
        case .cardMismatch: samples = synthCardMismatch()
        case .balloonPop:   samples = synthBalloonPop()
        case .traceeChirp:  samples = synthTraceeChirp()
        }

        let wav = encodeWAV(samples: samples, sampleRate: Int(sampleRate))
        cacheLock.lock()
        wavCache[effect] = wav
        cacheLock.unlock()
        return wav
    }

    /// Realistic sweet little kitten "Miau~!" using a glottal pulse source + 2-formant vocal tract resonator
    /// transitioning smoothly through kitten vowels (m -> i -> a -> u) with soft natural vibrato.
    private func synthKittyMeow() -> [Double] {
        let duration = 0.48
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var phase = 0.0
        var f1y1 = 0.0, f1y2 = 0.0
        var f2y1 = 0.0, f2y2 = 0.0
        var noiseSeed: UInt32 = 1234567

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let u = t / duration

            // Sweet kitten pitch arch: 540 Hz -> 860 Hz -> gentle fall 480 Hz
            let baseFreq: Double
            if u < 0.30 {
                let k = u / 0.30
                baseFreq = 540.0 + 320.0 * sin(k * Double.pi * 0.5)
            } else {
                let k = (u - 0.30) / 0.70
                baseFreq = 860.0 - 380.0 * pow(k, 1.35)
            }
            let vibrato = 1.0 + 0.015 * sin(2.0 * Double.pi * 6.5 * t)
            let freq = baseFreq * vibrato
            phase += freq / sampleRate
            if phase >= 1.0 { phase -= 1.0 }

            // Soft glottal pulse (rich warm vocal spectrum without harsh buzz)
            let p2 = 2.0 * Double.pi * phase
            let glottal = 0.55 * sin(p2) + 0.32 * sin(2.0 * p2) + 0.18 * sin(3.0 * p2)
                + 0.10 * sin(4.0 * p2) + 0.06 * sin(5.0 * p2)

            // Gentle breathy "m" onset noise
            noiseSeed = noiseSeed &* 1664525 &+ 1013904223
            let breath = (Double(Int32(bitPattern: noiseSeed)) / 2147483648.0) * 0.05 * exp(-t * 18.0)
            let exc = glottal + breath

            // Moving vocal-tract formants: "mi" -> "aa" -> "uu"
            let f1: Double
            let f2: Double
            if u < 0.40 {
                let k = u / 0.40
                f1 = 440.0 + 460.0 * k
                f2 = 2250.0 - 700.0 * k
            } else {
                let k = (u - 0.40) / 0.60
                f1 = 900.0 - 420.0 * k
                f2 = 1550.0 - 650.0 * k
            }

            // 2nd-order resonant formant filters
            let r1 = exp(-Double.pi * 110.0 / sampleRate)
            let c1 = 2.0 * r1 * cos(2.0 * Double.pi * f1 / sampleRate)
            let y1 = (1.0 - r1) * exc + c1 * f1y1 - (r1 * r1) * f1y2
            f1y2 = f1y1; f1y1 = y1

            let r2 = exp(-Double.pi * 160.0 / sampleRate)
            let c2 = 2.0 * r2 * cos(2.0 * Double.pi * f2 / sampleRate)
            let y2 = (1.0 - r2) * exc + c2 * f2y1 - (r2 * r2) * f2y2
            f2y2 = f2y1; f2y1 = y2

            let env = smoothEnvelope(u: u, attack: 0.12, release: 0.28)
            out[i] = (y1 * 1.65 + y2 * 1.10 + glottal * 0.18) * env * 0.72
        }
        return out
    }

    /// Authentic cozy soft cat purring (26 Hz respiratory motor over warm low-passed rumble — zero electronic beep!).
    private func synthKittyPurr() -> [Double] {
        let duration = 0.78
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var seed: UInt32 = 777123
        var lp1 = 0.0
        var lp2 = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let u = t / duration
            let breathEnv = 0.65 + 0.35 * sin(2.0 * Double.pi * 1.45 * t)
            let rawMod = 0.5 + 0.5 * sin(2.0 * Double.pi * 26.5 * t)
            let purrMod = 0.42 + 0.58 * pow(rawMod, 1.6)
            seed = seed &* 1664525 &+ 1013904223
            let wn = Double(Int32(bitPattern: seed)) / 2147483648.0
            lp1 = 0.90 * lp1 + 0.10 * wn
            lp2 = 0.88 * lp2 + 0.12 * lp1
            let throat = 0.42 * sin(2.0 * Double.pi * 135.0 * t)
                + 0.34 * sin(2.0 * Double.pi * 270.0 * t)
                + 0.18 * sin(2.0 * Double.pi * 405.0 * t)
                + 0.55 * lp2 * 3.2
            let env = smoothEnvelope(u: u, attack: 0.10, release: 0.18)
            out[i] = throat * purrMod * breathEnv * env * 0.72
        }
        return out
    }

    /// Cheerful cute double bunny giggle/chirp + pastel sparkle.
    private func synthBunnyChirp() -> [Double] {
        let duration = 0.36
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let isFirst = (t < 0.15)
            let localT = isFirst ? t : (t - 0.17)
            if localT < 0 || localT > 0.14 { continue }
            let u = localT / 0.14
            let f0 = isFirst ? 720.0 : 880.0
            let f1 = isFirst ? 1140.0 : 1380.0
            let freq = f0 + (f1 - f0) * sin(u * Double.pi * 0.65)
            phase += 2.0 * Double.pi * freq / sampleRate
            let env = smoothEnvelope(u: u, attack: 0.12, release: 0.25)
            let wave = 0.72 * sin(phase) + 0.24 * sin(2.0 * phase)
            out[i] = wave * env * 0.72
        }
        return out
    }

    /// Cozy marimba / water-droplet ascending boop for Turtle (Tuptuś).
    private func synthTurtleBoop() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.12, 523.25), // C5
            (0.10, 0.12, 659.25), // E5
            (0.20, 0.16, 783.99)  // G5
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.38)
    }

    /// Crisp hollow double "puk-puk!" knock on watch glass.
    private func synthGlassKnock() -> [Double] {
        let duration = 0.34
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        let taps = [0.018, 0.181]
        for tap in taps {
            for i in 0..<count {
                let dt = Double(i) / sampleRate - tap
                if dt < 0 || dt > 0.11 { continue }
                let decay = exp(-dt * 42.0)
                let impact = 0.45 * sin(2.0 * Double.pi * 310.0 * dt) * exp(-dt * 62.0)
                let ring = 0.32 * sin(2.0 * Double.pi * 1460.0 * dt)
                let body = impact + ring + 0.14 * sin(2.0 * Double.pi * 2380.0 * dt)
                let click = 0.45 * sin(2.0 * Double.pi * 680.0 * dt) * exp(-dt * 75.0)
                let attack = min(1.0, dt / 0.003)
                out[i] += (body + click) * decay * attack * 0.85
            }
        }
        return out
    }

    /// Real crispy juicy nibbling / spoon crunch-crunch + cute pop (for interactive spoon feeding!).
    private func synthMunch() -> [Double] {
        let duration = 0.44
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var seed: UInt32 = 9876543
        let bites = [0.018, 0.047, 0.193, 0.254]
        for b in bites {
            var bp1 = 0.0
            var bp2 = 0.0
            for i in 0..<count {
                let dt = Double(i) / sampleRate - b
                if dt < 0 || dt > 0.10 { continue }
                seed = seed &* 1664525 &+ 1013904223
                let wn = Double(Int32(bitPattern: seed)) / 2147483648.0
                let grain = 0.40 + 0.60 * abs(wn)
                let env = min(1.0, dt / 0.004) * exp(-dt * 32.0) * grain
                let freq = 1900.0 - 700.0 * (dt / 0.10)
                let r = exp(-Double.pi * 750.0 / sampleRate)
                let c = 2.0 * r * cos(2.0 * Double.pi * freq / sampleRate)
                let y = (1.0 - r) * wn + c * bp1 - (r * r) * bp2
                bp2 = bp1; bp1 = y
                let pop = 0.12 * sin(2.0 * Double.pi * (340.0 + 260.0 * dt / 0.10) * dt) * exp(-dt * 38.0)
                out[i] += (y * 2.2 * env + pop) * 0.78
            }
        }
        return out
    }

    /// Adorable realistic little creature sneeze (soft breathy inhale -> tiny pause -> airy sneeze burst + cute squeak!).
    private func synthSneeze() -> [Double] {
        let duration = 0.68
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var seed: UInt32 = 424242
        var lp1 = 0.0
        var bp1 = 0.0
        var bp2 = 0.0
        var squeakPhase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            seed = seed &* 1664525 &+ 1013904223
            let wn = Double(Int32(bitPattern: seed)) / 2147483648.0
            if t < 0.22 {
                // Soft rising breathy inhale
                let u = t / 0.22
                let env = pow(sin(u * Double.pi), 1.2) * 0.28
                let freq = 1300.0 + 900.0 * u
                let r = exp(-Double.pi * 450.0 / sampleRate)
                let c = 2.0 * r * cos(2.0 * Double.pi * freq / sampleRate)
                let y = (1.0 - r) * wn + c * bp1 - (r * r) * bp2
                bp2 = bp1; bp1 = y
                out[i] = y * env * 2.2
            } else if t < 0.27 {
                // Tiny comedic anticipation pause
                bp1 *= 0.9
                bp2 *= 0.9
                out[i] = 0.0
            } else {
                // Explosive cute sneeze burst + tiny adorable squeak
                let dt = t - 0.27
                let u = dt / (duration - 0.27)
                let attack = min(1.0, dt / 0.008)
                let decay = exp(-dt * 9.5)
                let freq = 3000.0 - 1400.0 * min(1.0, dt / 0.25)
                let r = exp(-Double.pi * 900.0 / sampleRate)
                let c = 2.0 * r * cos(2.0 * Double.pi * freq / sampleRate)
                let y = (1.0 - r) * wn + c * bp1 - (r * r) * bp2
                bp2 = bp1; bp1 = y
                let sqEnv = exp(-dt * 22.0) * attack
                let sqFreq = 1080.0 - 480.0 * min(1.0, dt / 0.14)
                squeakPhase += 2.0 * Double.pi * sqFreq / sampleRate
                let squeak = (0.65 * sin(squeakPhase) + 0.25 * sin(2.0 * squeakPhase)) * sqEnv * 0.42
                let plosive = wn * exp(-dt * 55.0) * 0.45
                lp1 = 0.72 * lp1 + 0.28 * (y * 2.4 + plosive)
                out[i] = (lp1 * attack * decay * 0.85 + squeak) * (1.0 - 0.2 * u)
            }
        }
        return out
    }

    /// Playful 4-bounce airy happy giggle (authentic emotion sound, NEVER spoken "Hihi"!).
    private func synthGiggle() -> [Double] {
        let duration = 0.54
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var seed: UInt32 = 999321
        let bounces: [(Double, Double, Double, Double)] = [
            (0.00, 0.11, 660.0, 920.0),
            (0.12, 0.11, 740.0, 1020.0),
            (0.24, 0.11, 800.0, 1080.0),
            (0.36, 0.14, 720.0, 960.0)
        ]
        for (start, bdur, f0, f1) in bounces {
            var phase = 0.0
            for i in 0..<count {
                let dt = Double(i) / sampleRate - start
                if dt < 0 || dt > bdur { continue }
                let u = dt / bdur
                let freq = f0 + (f1 - f0) * sin(u * Double.pi * 0.75)
                phase += 2.0 * Double.pi * freq / sampleRate
                let env = pow(sin(u * Double.pi), 1.15)
                seed = seed &* 1664525 &+ 1013904223
                let breath = (Double(Int32(bitPattern: seed)) / 2147483648.0) * 0.08 * exp(-dt * 24.0)
                let tone = 0.65 * sin(phase) + 0.25 * sin(2.0 * phase) + 0.10 * sin(3.0 * phase)
                out[i] += (tone + breath) * env * 0.62
            }
        }
        return out
    }

    /// Soft happy purr-coo for left/right ear scratching bliss.
    private func synthEarBliss() -> [Double] {
        let purr = synthKittyPurr()
        let count = purr.count
        var out = purr
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            if t > 0.18 && t < 0.56 {
                let u = (t - 0.18) / 0.38
                let freq = 480.0 + 220.0 * sin(u * Double.pi * 0.7)
                phase += 2.0 * Double.pi * freq / sampleRate
                let env = sin(u * Double.pi) * 0.28
                out[i] += (0.75 * sin(phase) + 0.25 * sin(2.0 * phase)) * env
            }
        }
        return out
    }

    /// Crisp soft pop when flipping a Memory card.
    private func synthCardFlip() -> [Double] {
        let duration = 0.11
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let u = t / duration
            let freq = 420.0 + 420.0 * u
            phase += 2.0 * Double.pi * freq / sampleRate
            let env = min(1.0, t / 0.006) * exp(-t * 28.0)
            out[i] = sin(phase) * env * 0.65
        }
        return out
    }

    /// Sparkling 3-note celesta chord when 2 Memory cards match!
    private func synthCardMatch() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.14, 659.25), // E5
            (0.09, 0.14, 783.99), // G5
            (0.18, 0.24, 1046.5)  // C6
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.44)
    }

    /// Gentle soft wooden boop when 2 Memory cards don't match yet.
    private func synthCardMismatch() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.13, 392.00), // G4
            (0.11, 0.16, 329.63)  // E4
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.30)
    }

    /// Crisp joyful balloon/bubble-wrap POP sound when tapping floating background hearts!
    private func synthBalloonPop() -> [Double] {
        let duration = 0.22
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        var seed: UInt32 = 314159
        var bp1 = 0.0
        var bp2 = 0.0
        var phase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            seed = seed &* 1664525 &+ 1013904223
            let wn = Double(Int32(bitPattern: seed)) / 2147483648.0
            // 1) Crisp 12ms rubber-snap burst (1600 Hz -> 500 Hz)
            let snapEnv = min(1.0, t / 0.0015) * exp(-t * 95.0)
            let freq = 1600.0 - 1100.0 * min(1.0, t / 0.03)
            let r = exp(-Double.pi * 600.0 / sampleRate)
            let c = 2.0 * r * cos(2.0 * Double.pi * freq / sampleRate)
            let y = (1.0 - r) * wn + c * bp1 - (r * r) * bp2
            bp2 = bp1; bp1 = y
            // 2) Hollow cute balloon-pop pitch drop (420 Hz -> 140 Hz)
            let popFreq = 420.0 * exp(-t * 28.0) + 120.0
            phase += 2.0 * Double.pi * popFreq / sampleRate
            let thump = sin(phase) * exp(-t * 42.0) * 0.65
            // 3) Tiny fairy sparkle ping right after pop
            let dt = t - 0.035
            let sparkle = (dt > 0) ? (sin(2.0 * Double.pi * 1396.9 * dt) * exp(-dt * 26.0) * 0.24) : 0.0
            out[i] = (y * 2.6 * snapEnv + thump + sparkle) * 0.85
        }
        return out
    }

    /// Adorable friendly sci-fi spider-bot whistle-chirp for Trace-E (Spidey and His Amazing Friends style!).
    private func synthTraceeChirp() -> [Double] {
        let duration = 0.42
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        let chirps: [(Double, Double, Double, Double)] = [
            (0.00, 0.11, 780.0, 1240.0),
            (0.12, 0.09, 1040.0, 860.0),
            (0.23, 0.15, 920.0, 1560.0)
        ]
        for (start, dur, f0, f1) in chirps {
            var phase = 0.0
            for i in 0..<count {
                let dt = Double(i) / sampleRate - start
                if dt < 0 || dt > dur { continue }
                let u = dt / dur
                let freq = f0 + (f1 - f0) * sin(u * Double.pi * 0.5)
                phase += 2.0 * Double.pi * freq / sampleRate
                let env = smoothEnvelope(u: u, attack: 0.12, release: 0.25)
                let wave = 0.78 * sin(phase) + 0.18 * sin(2.0 * phase)
                out[i] += wave * env * 0.68
            }
        }
        return out
    }

    /// Playful rising liquid bath bubbles ("plum-plum-plum!").
    private func synthBubbles() -> [Double] {
        let duration = 0.40
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        let pops: [(Double, Double)] = [(0.012, 670.0), (0.055, 1120.0), (0.181, 510.0), (0.233, 850.0), (0.272, 1280.0)]
        for (start, fStart) in pops {
            var phase = 0.0
            for i in 0..<count {
                let dt = Double(i) / sampleRate - start
                if dt < 0 || dt > 0.11 { continue }
                let u = dt / 0.11
                let freq = fStart * (1.0 + 0.28 * u)
                phase += 2.0 * Double.pi * freq / sampleRate
                let env = min(1.0, dt / 0.002) * exp(-dt * fStart * 0.075)
                out[i] += sin(phase) * env * 0.68
            }
        }
        return out
    }

    /// Soft music-box lullaby when double-tapped to sleep.
    private func synthLullaby() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.18, 783.99), // G5
            (0.15, 0.18, 659.25), // E5
            (0.30, 0.28, 523.25)  // C5
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.60)
    }

    /// Bright rising morning bell when woken by double-tap.
    private func synthWakeChime() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.12, 523.25), // C5
            (0.10, 0.12, 659.25), // E5
            (0.20, 0.12, 783.99), // G5
            (0.30, 0.22, 1046.5)  // C6
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.54)
    }

    private func synthBellSequence(notes: [(Double, Double, Double)], totalDuration: Double) -> [Double] {
        let count = Int(sampleRate * totalDuration)
        var out = [Double](repeating: 0.0, count: count)
        for (start, dur, freq) in notes {
            for i in 0..<count {
                let dt = Double(i) / sampleRate - start
                if dt < 0 || dt > dur { continue }
                let u = dt / dur
                let attack = min(1.0, dt / 0.008)
                let decay = exp(-dt * 12.0) * (1.0 - 0.5 * u)
                let tone = 0.72 * sin(2.0 * Double.pi * freq * dt)
                    + 0.20 * sin(2.0 * Double.pi * freq * 2.0 * dt)
                    + 0.08 * sin(2.0 * Double.pi * freq * 3.0 * dt)
                out[i] += tone * attack * decay * 0.70
            }
        }
        return out
    }

    private func smoothEnvelope(u: Double, attack: Double, release: Double) -> Double {
        if u < attack {
            return sin((u / attack) * Double.pi * 0.5)
        }
        if u > (1.0 - release) {
            let r = (1.0 - u) / release
            return sin(max(0.0, r) * Double.pi * 0.5)
        }
        return 1.0
    }

    private func encodeWAV(samples: [Double], sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let dataSize = UInt32(samples.count * 2)
        let chunkSize = UInt32(36) + dataSize
        let byteRate = UInt32(sampleRate * Int(numChannels) * Int(bitsPerSample / 8))
        let blockAlign = numChannels * (bitsPerSample / 8)

        var data = Data(capacity: 44 + samples.count * 2)
        func appendLE<T: FixedWidthInteger>(_ val: T) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLE(chunkSize)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLE(UInt32(16))
        appendLE(UInt16(1)) // PCM
        appendLE(numChannels)
        appendLE(UInt32(sampleRate))
        appendLE(byteRate)
        appendLE(blockAlign)
        appendLE(bitsPerSample)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLE(dataSize)

        for s in samples {
            let clamped = max(-0.98, min(0.98, s))
            let intVal = Int16(clamped * 32767.0)
            appendLE(intVal)
        }
        return data
    }
}
