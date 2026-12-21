import SwiftUI
import WatchKit

private enum ArcadeGameMode: Equatable {
    case balloonPop
    case memoryCards
}

private struct BalloonPopBurst: Identifiable, Equatable {
    let id: UUID = UUID()
    let x: CGFloat
    let y: CGFloat
    let isBonus: Bool
}

/// Zero-text LANDSCAPE 3D Arcade Hub for a 6-year-old on Apple Watch Series 3 (38 mm):
/// 1) DEFAULT: Smooth 25-FPS **3D Balloon Pop Frenzy** — glossy 3D balloons float up & burst into sparkles on tap!
/// 2) 1-tap switch in top-right corner to **Kawaii Memory Match (4x2)** whenever she wants a quiet puzzle!
struct WatchMiniGameView: View {
    let species: PetSpecies
    let orientationMode: WatchOrientationMode
    let ttsEnabled: Bool
    let onFinish: (Int) -> Void

    @State private var gameMode: ArcadeGameMode = .balloonPop

    // Balloon Pop Arcade state (smooth 25 FPS)
    @State private var balloonEngine = BalloonPopGameEngine(roundDuration: 24.0)
    @State private var popBursts: [BalloonPopBurst] = []
    @State private var didAnnounceBalloonWin: Bool = false

    // Memory Match state
    @State private var memoryEngine = MemoryGameEngine(pairCount: 4, shuffled: true)
    @State private var crownValue: Double = 0.0
    @State private var roundsWon: Int = 0
    @State private var roundToken: Int = 0
    @State private var celebrateFrame: Int = 0

    private let frameTimer = Timer.publish(every: 0.04, on: .main, in: .common).autoconnect()
    private let celebrateTimer = Timer.publish(every: 0.50, on: .main, in: .common).autoconnect()

    private var crownBounds: (from: Double, through: Double) {
        return WatchCrownMapper.crownRange(orientation: orientationMode, count: memoryEngine.cards.count)
    }

    private var focusedIndex: Int {
        return WatchCrownMapper.selectedIndex(
            crownValue: crownValue,
            orientation: orientationMode,
            count: memoryEngine.cards.count
        )
    }

    var body: some View {
        GeometryReader { geo in
            let contentW = orientationMode.isLandscape ? geo.size.height : geo.size.width
            let contentH = orientationMode.isLandscape ? geo.size.width : geo.size.height

            ZStack {
                Color.black
                    .edgesIgnoringSafeArea(.all)

                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(red: 0.32, green: 0.14, blue: 0.28), location: 0.0),
                        .init(color: Color(red: 0.14, green: 0.06, blue: 0.14), location: 0.66),
                        .init(color: Color.black, location: 0.96)
                    ]),
                    center: .center,
                    startRadius: 6,
                    endRadius: max(geo.size.width, geo.size.height) * 0.56
                )
                .edgesIgnoringSafeArea(.all)

                arcadeRootBody(width: contentW, height: contentH)
                    .frame(width: contentW, height: contentH)
                    .rotationEffect(.degrees(orientationMode.degrees))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .edgesIgnoringSafeArea(.all)
        .navigationBarHidden(true)
        .focusable(true)
        .digitalCrownRotation(
            $crownValue,
            from: crownBounds.from,
            through: crownBounds.through,
            by: 1.0,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            startFreshBalloonRound()
            crownValue = WatchCrownMapper.crownValue(forIndex: 0, orientation: orientationMode, count: memoryEngine.cards.count)
        }
        .onReceive(frameTimer) { _ in
            if gameMode == .balloonPop && !balloonEngine.isFinished {
                balloonEngine.step(dt: 0.04)
                if balloonEngine.isFinished && !didAnnounceBalloonWin {
                    didAnnounceBalloonWin = true
                    WKInterfaceDevice.current().play(.success)
                    SpeechHelper.shared.playEffectAndVoiceClip(
                        .cardMatch,
                        clipName: "voice_balloon_win",
                        fallbackText: "Ale super przebijałaś baloniki! Brawo!",
                        enabled: ttsEnabled,
                        delaySeconds: 0.44
                    )
                }
            }
        }
        .onReceive(celebrateTimer) { _ in
            celebrateFrame = (celebrateFrame + 1) % 2
        }
    }

    @ViewBuilder
    private func arcadeRootBody(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 3) {
            // Clean icon-only top bar: Exit (left), Progress/Score (center), Game Mode Switcher (right)!
            HStack(spacing: 6) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundColor(Color.white.opacity(0.60))
                    .onTapGesture {
                        let bestScore = gameMode == .balloonPop
                            ? max(1, balloonEngine.score / 2)
                            : max(memoryEngine.matchedPairs, roundsWon * 4 + memoryEngine.matchedPairs)
                        onFinish(bestScore)
                    }

                if gameMode == .balloonPop {
                    let frac = CGFloat(max(0.0, min(1.0, balloonEngine.timeRemaining / balloonEngine.roundDuration)))
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(width: 64, height: 6)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color(red: 1.0, green: 0.50, blue: 0.72),
                                        Color(red: 1.0, green: 0.84, blue: 0.42)
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, 64 * frac), height: 6)
                    }

                    HStack(spacing: 2) {
                        KawaiiIconView(.balloonPink, size: 13)
                        Text("\(balloonEngine.score)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.46))
                    }
                } else {
                    Spacer()
                    HStack(spacing: 3) {
                        ForEach(0..<memoryEngine.totalPairs, id: \.self) { idx in
                            let found = idx < memoryEngine.matchedPairs
                            KawaiiIconView(.star, size: found ? 13 : 10)
                                .opacity(found ? 1.0 : 0.25)
                        }
                    }
                }

                Spacer()

                // 1-tap toggle between Balloon Pop (🎈) and Memory Cards (🃏)!
                ZStack {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 26, height: 18)
                    KawaiiIconView(gameMode == .balloonPop ? .flower : .balloonPink, size: 13)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    WKInterfaceDevice.current().play(.click)
                    if gameMode == .balloonPop {
                        gameMode = .memoryCards
                    } else {
                        gameMode = .balloonPop
                        if balloonEngine.isFinished {
                            startFreshBalloonRound()
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)

            if gameMode == .balloonPop {
                if balloonEngine.isFinished {
                    winCelebrationView(
                        scoreValue: balloonEngine.score,
                        onReplay: { startFreshBalloonRound() },
                        onExit: { onFinish(max(3, balloonEngine.score / 2)) }
                    )
                } else {
                    balloonPopStage(width: width, height: height - 26)
                }
            } else {
                if memoryEngine.isWon {
                    winCelebrationView(
                        scoreValue: max(4, roundsWon * 4),
                        onReplay: { startNextMemoryRound() },
                        onExit: { onFinish(max(4, roundsWon * 4)) }
                    )
                } else {
                    VStack(spacing: 5) {
                        cardRow(indices: [0, 1, 2, 3])
                        cardRow(indices: [4, 5, 6, 7])
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 7)
                }
            }
        }
    }

    // MARK: - Smooth 25-FPS 3D Balloon Pop Stage
    @ViewBuilder
    private func balloonPopStage(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Cute cheering 3D pet watching in the bottom-left corner!
            KawaiiBunnyView(
                species: species,
                stage: .baby,
                mood: .ecstatic,
                animation: .petting,
                frame: celebrateFrame,
                size: 36
            )
            .position(x: 22, y: max(20, height - 18))
            .allowsHitTesting(false)

            // Flying 3D glossy balloons!
            ForEach(balloonEngine.balloons) { b in
                let bx = CGFloat(b.normX) * width
                let by = CGFloat(b.normY) * height
                let icon = balloonIcon(for: b.kind)
                let bSize: CGFloat = (b.kind == .starBonus) ? 33 : 29

                KawaiiIconView(icon, size: bSize)
                    .frame(width: 40, height: 42)
                    .contentShape(Rectangle())
                    .position(x: bx, y: by)
                    .onTapGesture {
                        popBalloon(b, atX: bx, atY: by)
                    }
            }

            // Colorful sparkle bursts when balloons pop!
            ForEach(popBursts) { burst in
                ZStack {
                    Circle()
                        .stroke(burst.isBonus ? Color.yellow : Color(red: 1.0, green: 0.66, blue: 0.86), lineWidth: 2.0)
                        .frame(width: 30, height: 30)
                    KawaiiIconView(.star, size: 12)
                        .offset(x: -10, y: -9)
                    KawaiiIconView(.miniHeart, size: 10)
                        .offset(x: 10, y: -7)
                    KawaiiIconView(.star, size: 10)
                        .offset(x: 2, y: 11)
                }
                .position(x: burst.x, y: burst.y)
                .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: max(40, height))
        .clipped()
    }

    private func startFreshBalloonRound() {
        didAnnounceBalloonWin = false
        balloonEngine = BalloonPopGameEngine(roundDuration: 24.0)
        // Spawn 3 starter balloons right away at staggered heights so screen is immediately lively!
        balloonEngine.spawnBalloon(normX: 0.30, kind: .pink)
        balloonEngine.step(dt: 0.45)
        balloonEngine.spawnBalloon(normX: 0.62, kind: .skyBlue)
        balloonEngine.step(dt: 0.35)
        balloonEngine.spawnBalloon(normX: 0.80, kind: .sunnyGold)
    }

    private func popBalloon(_ b: FloatingBalloon, atX x: CGFloat, atY y: CGFloat) {
        guard let kind = balloonEngine.popBalloon(id: b.id) else { return }
        let isBonus = (kind == .starBonus || kind == .heartBonus)
        WKInterfaceDevice.current().play(isBonus ? .success : .click)
        SpeechHelper.shared.playEffect(isBonus ? .cardMatch : .balloonPop, enabled: ttsEnabled)

        let burst = BalloonPopBurst(x: x, y: y, isBonus: isBonus)
        popBursts.append(burst)
        let burstID = burst.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            popBursts.removeAll { $0.id == burstID }
        }
    }

    private func balloonIcon(for kind: BalloonKind) -> KawaiiIconKind {
        switch kind {
        case .pink:       return .balloonPink
        case .skyBlue:    return .balloonBlue
        case .sunnyGold:  return .balloonGold
        case .mint:       return .balloonMint
        case .starBonus:  return .balloonGold
        case .heartBonus: return .balloonPink
        }
    }

    // MARK: - Memory Match Board
    @ViewBuilder
    private func cardRow(indices: [Int]) -> some View {
        HStack(spacing: 5) {
            ForEach(indices, id: \.self) { idx in
                if idx < memoryEngine.cards.count {
                    memoryCardTile(card: memoryEngine.cards[idx], index: idx)
                }
            }
        }
    }

    @ViewBuilder
    private func memoryCardTile(card: MemoryCard, index: Int) -> some View {
        let isShown = card.isFaceUp || card.isMatched
        let isFocused = (index == focusedIndex) && !isShown

        ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(
                    card.isMatched
                        ? Color(red: 0.42, green: 0.24, blue: 0.44).opacity(0.70)
                        : (isShown
                            ? Color(red: 0.36, green: 0.18, blue: 0.34)
                            : Color(red: 0.24, green: 0.11, blue: 0.24))
                )
            RoundedRectangle(cornerRadius: 9)
                .stroke(
                    card.isMatched
                        ? Color(red: 0.58, green: 0.96, blue: 0.78).opacity(0.90)
                        : (isShown
                            ? Color(red: 1.0, green: 0.72, blue: 0.86)
                            : (isFocused
                                ? Color(red: 1.0, green: 0.86, blue: 0.44)
                                : Color(red: 1.0, green: 0.58, blue: 0.76).opacity(0.38))),
                    lineWidth: (isFocused || card.isMatched) ? 2.0 : 1.2
                )

            if isShown {
                KawaiiIconView(iconKind(for: card.symbol), size: 22)
                    .scaleEffect(card.isMatched ? 1.06 : 1.0)
            } else {
                KawaiiIconView(.miniHeart, size: 11)
                    .opacity(isFocused ? 0.95 : 0.45)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .scaleEffect(isShown ? 1.02 : 0.96)
        .animation(.spring(response: 0.26, dampingFraction: 0.70), value: isShown)
        .contentShape(Rectangle())
        .onTapGesture {
            handleMemoryCardTap(at: index)
        }
    }

    @ViewBuilder
    private func winCelebrationView(
        scoreValue: Int,
        onReplay: @escaping () -> Void,
        onExit: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                KawaiiIconView(.star, size: 18)
                KawaiiBunnyView(
                    species: species,
                    stage: .baby,
                    mood: .ecstatic,
                    animation: .sendingHearts,
                    frame: celebrateFrame,
                    size: 52
                )
                HStack(spacing: 3) {
                    KawaiiIconView(.heart, size: 16)
                    Text("\(scoreValue)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.46))
                }
            }
            HStack(spacing: 16) {
                ZStack {
                    Capsule()
                        .fill(Color(red: 0.56, green: 0.88, blue: 0.74).opacity(0.38))
                        .frame(width: 54, height: 26)
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(red: 0.62, green: 0.98, blue: 0.80))
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    onReplay()
                }

                ZStack {
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.52, blue: 0.74).opacity(0.48))
                        .frame(width: 54, height: 26)
                    KawaiiIconView(.heart, size: 16)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    onExit()
                }
            }
        }
        .padding(.bottom, 7)
    }

    private func handleMemoryCardTap(at index: Int) {
        let result = memoryEngine.flipCard(at: index)
        switch result {
        case .ignored:
            return

        case .firstCardFlipped:
            WKInterfaceDevice.current().play(.click)
            SpeechHelper.shared.playEffect(.cardFlip, enabled: ttsEnabled)

        case .matched(let allCleared):
            WKInterfaceDevice.current().play(.success)
            if allCleared {
                roundsWon += 1
                SpeechHelper.shared.playEffectAndVoiceClip(
                    .cardMatch,
                    clipName: "voice_memory_win",
                    fallbackText: "Brawo! Znalazłaś wszystkie pary!",
                    enabled: ttsEnabled,
                    delaySeconds: 0.46
                )
            } else {
                SpeechHelper.shared.playEffect(.cardMatch, enabled: ttsEnabled)
            }

        case .mismatched(let firstIdx, let secondIdx):
            WKInterfaceDevice.current().play(.click)
            SpeechHelper.shared.playEffect(.cardFlip, enabled: ttsEnabled)
            let token = roundToken
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.78) {
                guard token == roundToken else { return }
                SpeechHelper.shared.playEffect(.cardMismatch, enabled: ttsEnabled)
                memoryEngine.resolveMismatch(firstIndex: firstIdx, secondIndex: secondIdx)
            }
        }
    }

    private func startNextMemoryRound() {
        WKInterfaceDevice.current().play(.directionUp)
        roundToken += 1
        memoryEngine = MemoryGameEngine(pairCount: 4, shuffled: true)
        crownValue = WatchCrownMapper.crownValue(forIndex: 0, orientation: orientationMode, count: memoryEngine.cards.count)
    }

    private func iconKind(for symbol: MemorySymbol) -> KawaiiIconKind {
        switch symbol {
        case .heart:     return .heart
        case .apple:     return .apple
        case .star:      return .star
        case .flower:    return .flower
        case .butterfly: return .butterfly
        case .cupcake:   return .cupcake
        }
    }
}
