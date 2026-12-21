import Foundation
import AVFoundation

/// Synthesized cute animal & cartoon sound effects for Apple Watch Series 3 speaker.
public enum KawaiiSoundEffect: String {
    case kittyMeow
    case kittyPurr
    case bunnyChirp
    case turtleBoop
    case glassKnock
    case munch
    case bubbles
    case lullaby
    case wakeChime
}

/// Realistic synthesized animal/cartoon sound effects + natural warm Polish voice (Kicia Kocia style)
/// optimized for Apple Watch Series 3 speaker (watchOS 8.0, 32-bit armv7k safe).
public final class SpeechHelper: NSObject, AVAudioPlayerDelegate {
    public static let shared = SpeechHelper()

    private let synthesizer = AVSpeechSynthesizer()
    private var effectPlayer: AVAudioPlayer?
    private var voicePlayer: AVAudioPlayer?
    private var voiceCompletion: (() -> Void)?
    private var pendingSpeechWork: DispatchWorkItem?
    private var wavCache: [KawaiiSoundEffect: Data] = [:]
    private let cacheLock = NSLock()
    private let sampleRate: Double = 22050.0

    private override init() {
        super.init()
        configureAudioSession()
    }

    public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if player === voicePlayer {
            let cb = voiceCompletion
            voiceCompletion = nil
            DispatchQueue.main.async {
                cb?()
            }
        }
    }

    private func configureAudioSession() {
        #if os(iOS) || os(watchOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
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

    /// Plays a cute synthesized animal/cartoon sound effect immediately from Watch speaker.
    public func playEffect(_ effect: KawaiiSoundEffect, enabled: Bool) {
        guard enabled else { return }
        configureAudioSession()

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
                    player.volume = 1.0
                    player.prepareToPlay()
                    self.voiceCompletion = onComplete
                    self.voicePlayer = player
                    player.play()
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

    /// Speaks Polish text in a warm, natural, gentle storybook tone (avoiding harsh robotic high pitch).
    public func speak(_ text: String, enabled: Bool) {
        guard enabled else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        configureAudioSession()
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = bestPolishVoice()
        // Warm, sweet, natural child-friendly storybook voice (less metallic than >1.3 pitch!)
        utterance.pitchMultiplier = 1.15
        utterance.rate = 0.45
        utterance.volume = 1.0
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
        case .kittyMeow:  samples = synthKittyMeow()
        case .kittyPurr:  samples = synthKittyPurr()
        case .bunnyChirp: samples = synthBunnyChirp()
        case .turtleBoop: samples = synthTurtleBoop()
        case .glassKnock: samples = synthGlassKnock()
        case .munch:      samples = synthMunch()
        case .bubbles:    samples = synthBubbles()
        case .lullaby:    samples = synthLullaby()
        case .wakeChime:  samples = synthWakeChime()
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

    /// Cozy soft kitten purr ("Mrrr~") blended with a sweet twinkling love chime.
    private func synthKittyPurr() -> [Double] {
        let duration = 0.48
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let u = t / duration
            // Soft 26 Hz purr modulation over warm low-mid fundamental
            let purrMod = 0.55 + 0.45 * sin(2.0 * Double.pi * 26.0 * t)
            let purr = (0.55 * sin(2.0 * Double.pi * 165.0 * t) + 0.30 * sin(2.0 * Double.pi * 330.0 * t)) * purrMod
            // Sweet rising sparkle chime (E6 -> G#6)
            let chimeFreq = (u < 0.45) ? 1318.5 : 1661.2
            let chimeEnv = (u < 0.45) ? exp(-t * 9.0) : exp(-(t - 0.21) * 9.0)
            let chime = 0.26 * sin(2.0 * Double.pi * chimeFreq * t) * chimeEnv
            let env = smoothEnvelope(u: u, attack: 0.08, release: 0.22)
            out[i] = (purr * 0.58 + chime) * env * 0.82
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
        let taps = [0.02, 0.17]
        for tap in taps {
            for i in 0..<count {
                let dt = Double(i) / sampleRate - tap
                if dt < 0 || dt > 0.11 { continue }
                let decay = exp(-dt * 42.0)
                let body = 0.60 * sin(2.0 * Double.pi * 240.0 * dt)
                let click = 0.45 * sin(2.0 * Double.pi * 680.0 * dt) * exp(-dt * 75.0)
                let attack = min(1.0, dt / 0.003)
                out[i] += (body + click) * decay * attack * 0.85
            }
        }
        return out
    }

    /// Cute crispy nibbling ("chrup-chrup!") + happy chime.
    private func synthMunch() -> [Double] {
        let notes: [(Double, Double, Double)] = [
            (0.00, 0.08, 440.0),
            (0.09, 0.08, 587.3),
            (0.18, 0.08, 659.3),
            (0.27, 0.14, 880.0)
        ]
        return synthBellSequence(notes: notes, totalDuration: 0.42)
    }

    /// Playful rising liquid bath bubbles ("plum-plum-plum!").
    private func synthBubbles() -> [Double] {
        let duration = 0.40
        let count = Int(sampleRate * duration)
        var out = [Double](repeating: 0.0, count: count)
        let pops: [(Double, Double)] = [(0.01, 480.0), (0.12, 620.0), (0.23, 820.0)]
        for (start, fStart) in pops {
            var phase = 0.0
            for i in 0..<count {
                let dt = Double(i) / sampleRate - start
                if dt < 0 || dt > 0.11 { continue }
                let u = dt / 0.11
                let freq = fStart * (1.0 + 1.35 * u * u)
                phase += 2.0 * Double.pi * freq / sampleRate
                let env = smoothEnvelope(u: u, attack: 0.15, release: 0.35)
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
