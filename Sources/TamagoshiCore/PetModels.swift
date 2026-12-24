import Foundation

public enum PetSpecies: String, Codable, CaseIterable, Identifiable, Equatable {
    case bunny
    case turtle
    case kitty
    case tracee

    public var id: String { return rawValue }

    public var displayNamePL: String {
        switch self {
        case .bunny: return "Króliczek"
        case .turtle: return "Żółwik"
        case .kitty: return "Kicia Kocia"
        case .tracee: return "Trace-E"
        }
    }

    public var defaultNamePL: String {
        switch self {
        case .bunny: return "Puszek"
        case .turtle: return "Tuptuś"
        case .kitty: return "Kicia"
        case .tracee: return "Trace-E"
        }
    }

    public var icon: String {
        switch self {
        case .bunny: return "🐰"
        case .turtle: return "🐢"
        case .kitty: return "🐱"
        case .tracee: return "🕷️"
        }
    }
}

/// Small treats, drawn with the icons of the same name.
public enum PetTreat: String, CaseIterable, Equatable {
    case apple
    case cupcake
    case flower
    case star
}

public extension PetSpecies {
    /// Every pet has its own favourite, served on the last spoonful of a meal.
    var favoriteTreat: PetTreat {
        switch self {
        case .bunny: return .apple
        case .turtle: return .flower
        case .kitty: return .cupcake
        case .tracee: return .star
        }
    }
}

public enum PetStage: String, Codable, CaseIterable, Equatable {
    case egg
    case baby
    case teen
    case master

    public var displayNamePL: String {
        switch self {
        case .egg: return "Magiczne Jajko"
        case .baby: return "Słodki Maluszek"
        case .teen: return "Kotko-Króliczek"
        case .master: return "Magiczny Książę"
        }
    }

    public var shortBadge: String {
        switch self {
        case .egg: return "JAJKO"
        case .baby: return "MALUCH"
        case .teen: return "KRÓLIK"
        case .master: return "GWIAZDA"
        }
    }
}

public enum PetTouchZone: String, Codable, CaseIterable, Equatable {
    case leftEar
    case rightEar
    case nose
    case tummy
}

public enum PetVisualAnimation: String, Equatable {
    case idle
    case blinking
    case petting
    case hugging
    case eating
    case bathing
    case knocking
    case sendingHearts
    case sleeping
    case scratchLeftEar
    case scratchRightEar
    case sneezing
    case dizzy
    case loving
    case yawning
}

public enum PetMood: String, Codable, Equatable {
    case ecstatic
    case happy
    case neutral
    case grumpy
    case sleepy
    case dirty
    case hibernating

    public var labelPL: String {
        switch self {
        case .ecstatic: return "Zachwycony"
        case .happy: return "Zadowolony"
        case .neutral: return "Spokojny"
        case .grumpy: return "Marudny"
        case .sleepy: return "Śpiący"
        case .dirty: return "Brudny"
        case .hibernating: return "Hibernacja"
        }
    }
}

public enum PetAction: Equatable {
    case feed
    case play
    case clean
    case toggleSleep
    case pet
    case hug
    case revive
    case miniGameScore(Int)
}

public struct ActionOutcome: Equatable {
    public let didApply: Bool
    public let evolvedTo: PetStage?
    public let reactionTextPL: String
    public let hapticKind: String

    public init(didApply: Bool, evolvedTo: PetStage?, reactionTextPL: String, hapticKind: String) {
        self.didApply = didApply
        self.evolvedTo = evolvedTo
        self.reactionTextPL = reactionTextPL
        self.hapticKind = hapticKind
    }
}

public struct PetState: Codable, Equatable {
    public var name: String
    public var stage: PetStage
    public var hunger: Double
    public var happiness: Double
    public var energy: Double
    public var hygiene: Double
    public var poopCount: Int
    public var xp: Int
    public var isSleeping: Bool
    public var isHibernating: Bool
    public var createdAt: Date
    public var lastUpdatedAt: Date
    public var lastPettedAt: Date?
    public var lastPoopCheckAt: Date

    public init(
        name: String = "Puszek",
        stage: PetStage = .baby,
        hunger: Double = 80.0,
        happiness: Double = 80.0,
        energy: Double = 85.0,
        hygiene: Double = 90.0,
        poopCount: Int = 0,
        xp: Int = 0,
        isSleeping: Bool = false,
        isHibernating: Bool = false,
        createdAt: Date = Date(),
        lastUpdatedAt: Date = Date(),
        lastPettedAt: Date? = nil,
        lastPoopCheckAt: Date = Date()
    ) {
        self.name = name
        self.stage = stage
        self.hunger = hunger
        self.happiness = happiness
        self.energy = energy
        self.hygiene = hygiene
        self.poopCount = poopCount
        self.xp = xp
        self.isSleeping = isSleeping
        self.isHibernating = isHibernating
        self.createdAt = createdAt
        self.lastUpdatedAt = lastUpdatedAt
        self.lastPettedAt = lastPettedAt
        self.lastPoopCheckAt = lastPoopCheckAt
    }

    public var currentMood: PetMood {
        if isHibernating {
            return .hibernating
        }
        if isSleeping {
            return .sleepy
        }
        if poopCount >= 2 || hygiene < 30.0 {
            return .dirty
        }
        if hunger < 25.0 || happiness < 30.0 || energy < 20.0 {
            return .grumpy
        }
        if happiness >= 85.0 && hunger >= 65.0 && energy >= 60.0 {
            return .ecstatic
        }
        if happiness >= 60.0 {
            return .happy
        }
        return .neutral
    }

    public func ageHours(at now: Date) -> Double {
        return max(0.0, now.timeIntervalSince(createdAt) / 3600.0)
    }
}

/// Maps physical Digital Crown rotation to intuitive screen-aligned left/right indices.
/// On `.landscapeLeft` (-90 deg, Crown at bottom-right for right-thumb scrolling),
/// rolling thumb RIGHT decreases raw watchOS crownValue (0 -> -6), so we invert the sign
/// so rolling thumb RIGHT moves the highlight RIGHT and rolling LEFT moves LEFT!
public enum WatchCrownMapper {
    public static func crownRange(orientation: WatchOrientationMode, count: Int) -> (from: Double, through: Double) {
        let maxIdx = Double(max(0, count - 1))
        if orientation == .landscapeLeft {
            return (from: -maxIdx, through: 0.0)
        }
        return (from: 0.0, through: maxIdx)
    }

    public static func selectedIndex(crownValue: Double, orientation: WatchOrientationMode, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let signed = (orientation == .landscapeLeft) ? -crownValue : crownValue
        let raw = Int(signed.rounded())
        return max(0, min(count - 1, raw))
    }

    public static func crownValue(forIndex index: Int, orientation: WatchOrientationMode, count: Int) -> Double {
        guard count > 0 else { return 0.0 }
        let clamped = max(0, min(count - 1, index))
        return (orientation == .landscapeLeft) ? -Double(clamped) : Double(clamped)
    }
}

public enum MemorySymbol: String, CaseIterable, Equatable {
    case heart
    case apple
    case star
    case flower
    case butterfly
    case cupcake
}

public enum BalloonKind: String, CaseIterable, Equatable {
    case pink
    case skyBlue
    case sunnyGold
    case mint
    case starBonus
    case heartBonus

    public var points: Int {
        switch self {
        case .starBonus: return 3
        case .heartBonus: return 2
        default: return 1
        }
    }
}

public struct FloatingBalloon: Identifiable, Equatable {
    public let id: Int
    public let kind: BalloonKind
    /// Normalized horizontal center (0.14 ... 0.86 of landscape width)
    public var normX: Double
    /// Normalized vertical center (1.12 at bottom spawn -> -0.18 off top)
    public var normY: Double
    /// Upward speed in normalized height per second
    public let speedY: Double
    public let swayPhase: Double
    public var isPopped: Bool = false

    public init(id: Int, kind: BalloonKind, normX: Double, normY: Double = 1.12, speedY: Double, swayPhase: Double) {
        self.id = id
        self.kind = kind
        self.normX = normX
        self.normY = normY
        self.speedY = speedY
        self.swayPhase = swayPhase
    }
}

/// Pure testable 30-FPS arcade engine for the 3D Balloon Pop mini-game!
public struct BalloonPopGameEngine: Equatable {
    public private(set) var balloons: [FloatingBalloon] = []
    public private(set) var score: Int = 0
    public private(set) var poppedCount: Int = 0
    public private(set) var timeRemaining: Double
    public let roundDuration: Double
    private var nextBalloonID: Int = 1
    private var spawnAccumulator: Double = 0.0
    private var elapsed: Double = 0.0

    public init(roundDuration: Double = 24.0) {
        self.roundDuration = roundDuration
        self.timeRemaining = roundDuration
    }

    public var isFinished: Bool {
        return timeRemaining <= 0.0
    }

    public mutating func spawnBalloon(normX: Double? = nil, kind: BalloonKind? = nil) {
        guard !isFinished else { return }
        let x = normX ?? Double.random(in: 0.16...0.86)
        let chosenKind: BalloonKind
        if let k = kind {
            chosenKind = k
        } else {
            let roll = Int.random(in: 0..<12)
            if roll == 0 {
                chosenKind = .starBonus
            } else if roll <= 2 {
                chosenKind = .heartBonus
            } else {
                let basics: [BalloonKind] = [.pink, .skyBlue, .sunnyGold, .mint]
                chosenKind = basics[roll % basics.count]
            }
        }
        // Speed gently ramps up slightly over the round, staying easy for a 6-year-old
        let progress = min(1.0, elapsed / max(1.0, roundDuration))
        let baseSpeed = 0.28 + 0.12 * progress + Double.random(in: -0.04...0.05)
        let balloon = FloatingBalloon(
            id: nextBalloonID,
            kind: chosenKind,
            normX: max(0.14, min(0.88, x)),
            normY: 1.12,
            speedY: baseSpeed,
            swayPhase: Double.random(in: 0...(2.0 * Double.pi))
        )
        nextBalloonID += 1
        balloons.append(balloon)
    }

    public mutating func step(dt: Double) {
        guard !isFinished, dt > 0 else { return }
        elapsed += dt
        timeRemaining = max(0.0, timeRemaining - dt)
        spawnAccumulator += dt

        // Spawn a new balloon every ~0.62s (up to 6 active balloons on screen at once)
        if spawnAccumulator >= 0.62 {
            spawnAccumulator = 0.0
            if balloons.filter({ !$0.isPopped }).count < 6 {
                spawnBalloon()
            }
        }

        for i in balloons.indices {
            balloons[i].normY -= balloons[i].speedY * dt
            let sway = sin(elapsed * 2.6 + balloons[i].swayPhase) * 0.08 * dt
            balloons[i].normX = max(0.12, min(0.88, balloons[i].normX + sway))
        }

        balloons.removeAll { $0.normY < -0.20 || $0.isPopped }
    }

    @discardableResult
    public mutating func popBalloon(id: Int) -> BalloonKind? {
        guard !isFinished,
              let idx = balloons.firstIndex(where: { $0.id == id && !$0.isPopped }) else {
            return nil
        }
        let kind = balloons[idx].kind
        balloons[idx].isPopped = true
        score += kind.points
        poppedCount += 1
        balloons.remove(at: idx)
        return kind
    }
}

public enum ScreenTapIntent: Equatable {
    case confirmMenuOrTouchPet
    case toggleSleep       // 3x tap
    case startAIVoiceAgent // 4x+ tap
}

/// Pure deterministic classifier separating normal 1-2x taps (menu confirm / petting / feeding)
/// from 3x tap (Sleep / Wake) and 4x+ tap (Hands-free AI Voice Assistant).
public enum MultiTapResolver {
    public static func resolve(tapCount: Int) -> ScreenTapIntent {
        if tapCount >= 4 {
            return .startAIVoiceAgent
        }
        if tapCount == 3 {
            return .toggleSleep
        }
        return .confirmMenuOrTouchPet
    }
}

public struct MemoryCard: Identifiable, Equatable {
    public let id: Int
    public let symbol: MemorySymbol
    public var isFaceUp: Bool
    public var isMatched: Bool

    public init(id: Int, symbol: MemorySymbol, isFaceUp: Bool = false, isMatched: Bool = false) {
        self.id = id
        self.symbol = symbol
        self.isFaceUp = isFaceUp
        self.isMatched = isMatched
    }
}

public enum MemoryFlipResult: Equatable {
    case ignored
    case firstCardFlipped
    case matched(allCleared: Bool)
    case mismatched(firstIndex: Int, secondIndex: Int)
}

/// Pure testable state machine for the 4x2 Kawaii Memory Match game.
public struct MemoryGameEngine: Equatable {
    public private(set) var cards: [MemoryCard]
    public private(set) var firstSelectedIndex: Int?
    public private(set) var isLockedForMismatch: Bool = false
    public private(set) var movesCount: Int = 0
    public private(set) var matchedPairs: Int = 0
    public let totalPairs: Int

    public init(pairCount: Int = 4, shuffled: Bool = true) {
        let clampedPairs = max(2, min(MemorySymbol.allCases.count, pairCount))
        self.totalPairs = clampedPairs
        let chosen = shuffled
            ? Array(MemorySymbol.allCases.shuffled().prefix(clampedPairs))
            : Array(MemorySymbol.allCases.prefix(clampedPairs))
        var symbols = chosen + chosen
        if shuffled {
            symbols.shuffle()
        }
        self.cards = symbols.enumerated().map { idx, sym in
            MemoryCard(id: idx, symbol: sym)
        }
    }

    public var isWon: Bool {
        return matchedPairs >= totalPairs
    }

    public mutating func flipCard(at index: Int) -> MemoryFlipResult {
        guard !isLockedForMismatch,
              index >= 0, index < cards.count,
              !cards[index].isFaceUp,
              !cards[index].isMatched else {
            return .ignored
        }

        cards[index].isFaceUp = true

        guard let first = firstSelectedIndex else {
            firstSelectedIndex = index
            return .firstCardFlipped
        }

        movesCount += 1
        firstSelectedIndex = nil

        if cards[first].symbol == cards[index].symbol {
            cards[first].isMatched = true
            cards[index].isMatched = true
            matchedPairs += 1
            return .matched(allCleared: isWon)
        } else {
            isLockedForMismatch = true
            return .mismatched(firstIndex: first, secondIndex: index)
        }
    }

    public mutating func resolveMismatch(firstIndex: Int, secondIndex: Int) {
        if firstIndex >= 0, firstIndex < cards.count, !cards[firstIndex].isMatched {
            cards[firstIndex].isFaceUp = false
        }
        if secondIndex >= 0, secondIndex < cards.count, !cards[secondIndex].isMatched {
            cards[secondIndex].isFaceUp = false
        }
        isLockedForMismatch = false
    }
}

public enum WatchMotionEvent: Equatable {
    case shake
    case upsideDown
    case gentleRock
}

/// Pure orientation-aware motion gesture detector for Apple Watch Series 3 (CoreMotion).
/// Detects playful Shake, Upside-Down flip, and Gentle Rocking-to-Sleep with strict cooldowns.
public struct WatchMotionClassifier {
    private var lastShakeAt: Date = .distantPast
    private var lastUpsideDownAt: Date = .distantPast
    private var lastRockAt: Date = .distantPast
    private var shakePeakTimestamps: [Date] = []
    private var upsideDownSince: Date? = nil
    private var lastRockSign: Int = 0
    private var rockSwingTimestamps: [Date] = []

    public init() {}

    /// Computes horizontal tilt (-1.0 ... +1.0) and vertical down-axis gravity (+1.0 upright, -1.0 upside-down)
    /// aligned with the active software screen rotation.
    public static func screenAlignedGravity(
        gx: Double,
        gy: Double,
        orientation: WatchOrientationMode
    ) -> (horizontal: Double, upright: Double) {
        switch orientation {
        case .landscapeLeft:
            // Native +X points DOWN on screen, native +Y points RIGHT on screen
            return (horizontal: gy, upright: gx)
        case .landscapeRight:
            // Native -X points DOWN on screen, native -Y points RIGHT on screen
            return (horizontal: -gy, upright: -gx)
        case .portrait:
            // Native -Y points DOWN on screen, native +X points RIGHT on screen
            return (horizontal: gx, upright: -gy)
        }
    }

    public mutating func processSample(
        gx: Double,
        gy: Double,
        ax: Double,
        ay: Double,
        az: Double,
        orientation: WatchOrientationMode,
        now: Date = Date()
    ) -> WatchMotionEvent? {
        let accelMag = sqrt(ax * ax + ay * ay + az * az)
        let aligned = Self.screenAlignedGravity(gx: gx, gy: gy, orientation: orientation)

        // 1) Shake detection: >= 2 sharp acceleration peaks (>= 1.65 G) within 0.85s
        if accelMag >= 1.65 {
            shakePeakTimestamps.append(now)
            shakePeakTimestamps = shakePeakTimestamps.filter { now.timeIntervalSince($0) <= 0.85 }
            if shakePeakTimestamps.count >= 2 && now.timeIntervalSince(lastShakeAt) >= 5.5 {
                shakePeakTimestamps.removeAll()
                rockSwingTimestamps.removeAll()
                lastShakeAt = now
                return .shake
            }
        }

        // 2) Upside-Down detection: held inverted (upright <= -0.68) for >= 0.9s
        if aligned.upright <= -0.68 {
            if upsideDownSince == nil {
                upsideDownSince = now
            } else if let start = upsideDownSince,
                      now.timeIntervalSince(start) >= 0.9,
                      now.timeIntervalSince(lastUpsideDownAt) >= 7.0 {
                upsideDownSince = nil
                lastUpsideDownAt = now
                return .upsideDown
            }
        } else {
            upsideDownSince = nil
        }

        // 3) Gentle cradle rocking: 3 smooth alternating left/right tilts (|horizontal| >= 0.35, low G) within 3.5s
        if accelMag < 1.15 && aligned.upright > 0.25 {
            let sign: Int
            if aligned.horizontal >= 0.35 {
                sign = 1
            } else if aligned.horizontal <= -0.35 {
                sign = -1
            } else {
                sign = 0
            }
            if sign != 0 && sign != lastRockSign {
                lastRockSign = sign
                rockSwingTimestamps.append(now)
                rockSwingTimestamps = rockSwingTimestamps.filter { now.timeIntervalSince($0) <= 3.5 }
                if rockSwingTimestamps.count >= 4 && now.timeIntervalSince(lastRockAt) >= 8.0 {
                    rockSwingTimestamps.removeAll()
                    lastRockAt = now
                    return .gentleRock
                }
            }
        }

        return nil
    }
}

public enum WatchCarouselAction: Int, CaseIterable, Identifiable {
    case pet = 0
    case feed = 1
    case miniGame = 2
    case story = 3
    case chat = 4
    case clean = 5
    case settings = 6

    public var id: Int { return rawValue }

    public var icon: String {
        switch self {
        case .pet: return "💖"
        case .feed: return "🍎"
        case .miniGame: return "🎲"
        case .story: return "📖"
        case .chat: return "🎙️"
        case .clean: return "🫧"
        case .settings: return "⚙️"
        }
    }

    public var titlePL: String {
        switch self {
        case .pet: return "Głaszcz"
        case .feed: return "Karm"
        case .miniGame: return "Gra"
        case .story: return "Bajka"
        case .chat: return "Zapytaj"
        case .clean: return "Kąpiel"
        case .settings: return "Ustawienia"
        }
    }

    @MainActor
    public func activate(on target: WatchMenuTarget) {
        switch self {
        case .pet: target.tapPet()
        case .feed: target.startSpoonFeeding()
        case .miniGame: target.openMiniGame()
        case .story: target.tellFairytaleStory()
        case .chat: target.startInPlaceVoiceQuestion()
        case .clean: target.cleanPoopAndBubbleWash()
        case .settings: target.openSettings()
        }
    }
}

@MainActor
public protocol WatchMenuTarget: AnyObject {
    func tapPet()
    func startSpoonFeeding()
    func openMiniGame()
    func tellFairytaleStory()
    func startInPlaceVoiceQuestion()
    func cleanPoopAndBubbleWash()
    func openSettings()
}
