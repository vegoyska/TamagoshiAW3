import Foundation

public enum TamagoshiEngine {
    public static let maxSimulationSeconds: TimeInterval = 48.0 * 3600.0
    public static let petCooldownSeconds: TimeInterval = 15.0
    public static let poopIntervalSeconds: TimeInterval = 3.5 * 3600.0

    public static let babyXPThreshold: Int = 15
    public static let teenXPThreshold: Int = 80
    public static let masterXPThreshold: Int = 220

    public static func clamp(_ value: Double, min lower: Double = 0.0, max upper: Double = 100.0) -> Double {
        if value.isNaN || value.isInfinite {
            return lower
        }
        return Swift.min(upper, Swift.max(lower, value))
    }

    /// Natural night window: 22:30 - 07:00 local time (handles midnight wrap and DST transitions cleanly).
    public static func isNightWindow(at date: Date, calendar: Calendar = Calendar.current) -> Bool {
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let hour = comps.hour ?? 12
        let minute = comps.minute ?? 0
        if hour > 22 || (hour == 22 && minute >= 30) {
            return true
        }
        if hour < 7 {
            return true
        }
        return false
    }

    /// Advances simulation deterministically from `state.lastUpdatedAt` to `now`.
    /// Negative or zero clock deltas (e.g. NTP step backward) are safely clamped to 0 without corrupting state.
    public static func advanceTime(
        state: inout PetState,
        now: Date,
        calendar: Calendar = Calendar.current
    ) {
        let rawDelta = now.timeIntervalSince(state.lastUpdatedAt)
        if rawDelta <= 0 {
            return
        }

        let clampedDelta = Swift.min(rawDelta, maxSimulationSeconds)
        state.lastUpdatedAt = now

        if state.isHibernating {
            return
        }

        let hours = clampedDelta / 3600.0
        // Pet never falls asleep automatically on its own — sleep is strictly controlled
        // by double-tap or screen dim (scenePhase).
        let effectiveSleep = state.isSleeping

        if effectiveSleep {
            state.energy = clamp(state.energy + 60.0 * hours)
            state.hunger = clamp(state.hunger - 2.5 * hours)
            state.happiness = clamp(state.happiness - 1.5 * hours)
            state.hygiene = clamp(state.hygiene - 1.0 * hours)
        } else {
            let happinessDecayRate: Double = state.poopCount > 0 ? 8.0 : 4.5
            state.hunger = clamp(state.hunger - 6.0 * hours)
            state.happiness = clamp(state.happiness - happinessDecayRate * hours)
            state.energy = clamp(state.energy - 4.0 * hours)
            state.hygiene = clamp(state.hygiene - 5.0 * hours)

            if state.stage != .egg {
                let sincePoop = now.timeIntervalSince(state.lastPoopCheckAt)
                if sincePoop >= poopIntervalSeconds {
                    let newPoops = Int(Swift.min(sincePoop, maxSimulationSeconds) / poopIntervalSeconds)
                    if newPoops > 0 {
                        state.poopCount = Swift.min(4, state.poopCount + newPoops)
                        state.lastPoopCheckAt = now
                    }
                }
            }
        }

        if state.hunger <= 0.0 && state.energy <= 0.0 {
            state.isHibernating = true
            state.isSleeping = false
        }
    }

    public static func resumeAfterLaunch(state: inout PetState, now: Date = Date()) {
        advanceTime(state: &state, now: now)
        state.isSleeping = false
    }

    public static func prepareForMenuAction(_ action: WatchCarouselAction, state: inout PetState, now: Date = Date()) {
        advanceTime(state: &state, now: now)
        guard action != .settings else { return }
        if state.isHibernating {
            perform(.revive, state: &state, now: now)
        }
        state.isSleeping = false
    }

    @discardableResult
    public static func perform(
        _ action: PetAction,
        state: inout PetState,
        now: Date = Date(),
        calendar: Calendar = Calendar.current
    ) -> ActionOutcome {
        advanceTime(state: &state, now: now, calendar: calendar)

        if state.isHibernating && action != .revive {
            return ActionOutcome(
                didApply: false,
                evolvedTo: nil,
                reactionTextPL: "Zzzz... Hibernacja 32-bit! Użyj Reanimuj, żeby mnie obudzić.",
                hapticKind: "failure"
            )
        }

        let previousStage = state.stage
        var outcomeText = ""
        var haptic = "click"
        var applied = true

        switch action {
        case .feed:
            if state.stage == .egg {
                state.xp += 5
                outcomeText = "Jajeczko się kołysze i świeci!"
                haptic = "directionUp"
            } else if state.isSleeping {
                state.isSleeping = false
                state.happiness = clamp(state.happiness - 2.0)
                state.hunger = clamp(state.hunger + 15.0)
                outcomeText = "Ojej, obudziłem się! Ale pyszna babeczka!"
                haptic = "notification"
            } else if state.hunger > 95.0 {
                state.hygiene = clamp(state.hygiene - 6.0)
                outcomeText = "Brzuszek już pełny! Pobawmy się!"
                haptic = "click"
            } else {
                state.hunger = clamp(state.hunger + 28.0)
                state.hygiene = clamp(state.hygiene - 4.0)
                state.xp += 5
                outcomeText = "Ale pyszna babeczka, dziękuję!"
                haptic = "success"
            }

        case .play:
            if state.stage == .egg {
                state.xp += 6
                outcomeText = "Ktoś puka ze środka jajka!"
                haptic = "click"
            } else if state.isSleeping {
                applied = false
                outcomeText = "Jeszcze chwilkę śpię!"
                haptic = "failure"
            } else if state.energy < 15.0 {
                applied = false
                outcomeText = "Oczka mi się kleją, połóż mnie spać!"
                haptic = "failure"
            } else {
                state.happiness = clamp(state.happiness + 20.0)
                state.energy = clamp(state.energy - 12.0)
                state.hunger = clamp(state.hunger - 8.0)
                state.xp += 10
                outcomeText = "Jupi! Ale super zabawa z Tobą!"
                haptic = "success"
            }

        case .clean:
            if state.poopCount == 0 && state.hygiene >= 95.0 {
                outcomeText = "Bąbelki! Już pachnę jak truskawki!"
                haptic = "click"
            } else {
                state.poopCount = 0
                state.hygiene = 100.0
                state.happiness = clamp(state.happiness + 10.0)
                state.xp += 5
                state.lastPoopCheckAt = now
                outcomeText = "Plusk plusk! Ale czyściutko i pachnąco!"
                haptic = "success"
            }

        case .toggleSleep:
            if state.stage == .egg {
                applied = false
                outcomeText = "Jajeczko grzecznie śpi. Pogłaszcz je!"
                haptic = "click"
            } else {
                state.isSleeping.toggle()
                if state.isSleeping {
                    outcomeText = "Dobranoc, słodkich snów!"
                    haptic = "notification"
                } else {
                    outcomeText = "Dzień dobry! Jak fajnie Cię widzieć!"
                    haptic = "directionUp"
                }
            }

        case .pet:
            if let lastPet = state.lastPettedAt {
                let elapsed = now.timeIntervalSince(lastPet)
                if elapsed >= 0 && elapsed < petCooldownSeconds {
                    state.happiness = clamp(state.happiness + 2.0)
                    outcomeText = "Ale łaskoczesz!"
                    haptic = "click"
                    break
                }
            }
            state.lastPettedAt = now
            state.happiness = clamp(state.happiness + 8.0)
            state.xp += 3
            outcomeText = state.stage == .egg
                ? "Cieplutko! Jajeczko wysyła serduszko!"
                : "Ale milutko! Bardzo lubię głaskanie!"
            haptic = "success"

        case .hug:
            state.happiness = clamp(state.happiness + 14.0)
            state.xp += 4
            state.lastPettedAt = now
            outcomeText = state.stage == .egg
                ? "Ale ciepły przytulas! Jajko zaraz pęknie!"
                : "Wielki przytulas! Bardzo Cię lubię!"
            haptic = "notification"

        case .revive:
            state.isHibernating = false
            state.isSleeping = false
            state.hunger = 60.0
            state.energy = 60.0
            state.happiness = 60.0
            state.hygiene = 80.0
            state.poopCount = 0
            state.lastPoopCheckAt = now
            outcomeText = "Już się obudziłem! Tęskniłem za Tobą!"
            haptic = "notification"

        case .miniGameScore(let rawScore):
            let score = Swift.max(0, rawScore)
            let happyGain = Double(Swift.min(30, score * 2))
            let xpGain = Swift.min(40, score * 3)
            state.happiness = clamp(state.happiness + happyGain)
            state.energy = clamp(state.energy - 5.0)
            state.hunger = clamp(state.hunger - 5.0)
            state.xp += xpGain
            outcomeText = score > 0
                ? "Brawo! Złapałaś \(score) gwiazdek!"
                : "Fajna zabawa! Spróbujmy jeszcze raz!"
            haptic = score > 0 ? "success" : "click"
        }

        let evolvedTo = updateEvolution(state: &state, previous: previousStage, now: now)
        if let newStage = evolvedTo {
            outcomeText = "EWOLUCJA! Jestem teraz: \(newStage.displayNamePL)!"
            haptic = "notification"
        }

        return ActionOutcome(
            didApply: applied,
            evolvedTo: evolvedTo,
            reactionTextPL: outcomeText,
            hapticKind: haptic
        )
    }

    public static func applyMoodDelta(_ delta: Int, state: inout PetState) {
        let clampedDelta = Swift.max(-10, Swift.min(10, delta))
        state.happiness = clamp(state.happiness + Double(clampedDelta))
    }

    private static func updateEvolution(state: inout PetState, previous: PetStage, now: Date) -> PetStage? {
        let target: PetStage
        if state.xp >= masterXPThreshold {
            target = .master
        } else if state.xp >= teenXPThreshold {
            target = .teen
        } else if state.xp >= babyXPThreshold {
            target = .baby
        } else {
            target = .egg
        }

        // Older saves can have fewer XP than the threshold for their existing stage.
        guard let current = PetStage.allCases.firstIndex(of: previous),
              let next = PetStage.allCases.firstIndex(of: target), next > current else { return nil }

        if previous == .egg {
            state.lastPoopCheckAt = now
        }
        state.stage = target
        return target
    }
}

public enum PetPersistence {
    private static let stateKey = "tamagoshi.petState.v1"
    private static let configKey = "tamagoshi.aiConfig.v1"

    public static func saveState(_ state: PetState, defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: stateKey)
        }
    }

    public static func loadState(defaults: UserDefaults = .standard) -> PetState {
        guard let data = defaults.data(forKey: stateKey),
              let decoded = try? JSONDecoder().decode(PetState.self, from: data) else {
            return PetState()
        }
        return decoded
    }

    public static func saveConfig(_ config: AIConfig, defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(config) {
            defaults.set(data, forKey: configKey)
        }
    }

    public static func loadConfig(defaults: UserDefaults = .standard) -> AIConfig {
        guard let data = defaults.data(forKey: configKey),
              let decoded = try? JSONDecoder().decode(AIConfig.self, from: data) else {
            return AIConfig()
        }
        return decoded
    }
}
