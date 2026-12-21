import Foundation

public enum PetSpecies: String, Codable, CaseIterable, Identifiable, Equatable {
    case bunny
    case turtle
    case kitty

    public var id: String { return rawValue }

    public var displayNamePL: String {
        switch self {
        case .bunny: return "Króliczek"
        case .turtle: return "Żółwik"
        case .kitty: return "Kicia Kocia"
        }
    }

    public var defaultNamePL: String {
        switch self {
        case .bunny: return "Puszek"
        case .turtle: return "Tuptuś"
        case .kitty: return "Kicia"
        }
    }

    public var icon: String {
        switch self {
        case .bunny: return "🐰"
        case .turtle: return "🐢"
        case .kitty: return "🐱"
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
