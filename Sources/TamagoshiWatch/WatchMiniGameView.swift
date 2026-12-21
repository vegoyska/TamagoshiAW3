import SwiftUI
import WatchKit

/// Zero-text LANDSCAPE Kawaii Memory Match Game (4x2 = 8 pastel cards = 4 matching pairs)!
/// Designed for a 6-year-old on Apple Watch Series 3 (38 mm):
/// - Tap any face-down pastel card to flip it (or roll Digital Crown left/right + tap!).
/// - Match all 4 cute pairs (hearts, apples, stars, flowers, butterflies, cupcakes) for a joyful celebration!
struct WatchMiniGameView: View {
    let species: PetSpecies
    let orientationMode: WatchOrientationMode
    let ttsEnabled: Bool
    let onFinish: (Int) -> Void

    @State private var engine = MemoryGameEngine(pairCount: 4, shuffled: true)
    @State private var crownValue: Double = 0.0
    @State private var roundsWon: Int = 0
    @State private var roundToken: Int = 0
    @State private var celebrateFrame: Int = 0

    private let celebrateTimer = Timer.publish(every: 0.55, on: .main, in: .common).autoconnect()

    private var crownBounds: (from: Double, through: Double) {
        return WatchCrownMapper.crownRange(orientation: orientationMode, count: engine.cards.count)
    }

    private var focusedIndex: Int {
        return WatchCrownMapper.selectedIndex(
            crownValue: crownValue,
            orientation: orientationMode,
            count: engine.cards.count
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
                        .init(color: Color(red: 0.30, green: 0.13, blue: 0.26), location: 0.0),
                        .init(color: Color(red: 0.14, green: 0.06, blue: 0.13), location: 0.64),
                        .init(color: Color.black, location: 0.96)
                    ]),
                    center: .center,
                    startRadius: 6,
                    endRadius: max(geo.size.width, geo.size.height) * 0.56
                )
                .edgesIgnoringSafeArea(.all)

                gameBoardBody(width: contentW, height: contentH)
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
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onAppear {
            crownValue = WatchCrownMapper.crownValue(forIndex: 0, orientation: orientationMode, count: engine.cards.count)
        }
        .onReceive(celebrateTimer) { _ in
            if engine.isWon {
                celebrateFrame = (celebrateFrame + 1) % 2
            }
        }
    }

    @ViewBuilder
    private func gameBoardBody(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 4) {
            // Top bar: Exit icon (left) + 4 glowing star-match progress dots (right)
            HStack {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Color.white.opacity(0.55))
                    .onTapGesture {
                        let totalScore = max(engine.matchedPairs, roundsWon * 4 + engine.matchedPairs)
                        onFinish(totalScore)
                    }
                Spacer()
                HStack(spacing: 4) {
                    ForEach(0..<engine.totalPairs, id: \.self) { idx in
                        let found = idx < engine.matchedPairs
                        KawaiiIconView(.star, size: found ? 13 : 10)
                            .opacity(found ? 1.0 : 0.25)
                            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: found)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 5)

            if engine.isWon {
                winCelebrationView
            } else {
                // 4 columns x 2 rows = 8 big pastel Memory cards (ideal for 6-year-old fingers!)
                VStack(spacing: 5) {
                    cardRow(indices: [0, 1, 2, 3])
                    cardRow(indices: [4, 5, 6, 7])
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
    }

    @ViewBuilder
    private func cardRow(indices: [Int]) -> some View {
        HStack(spacing: 5) {
            ForEach(indices, id: \.self) { idx in
                if idx < engine.cards.count {
                    memoryCardTile(card: engine.cards[idx], index: idx)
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
            handleCardTap(at: index)
        }
    }

    @ViewBuilder
    private var winCelebrationView: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                KawaiiIconView(.star, size: 18)
                KawaiiBunnyView(
                    species: species,
                    stage: .baby,
                    mood: .ecstatic,
                    animation: .sendingHearts,
                    frame: celebrateFrame,
                    size: 54
                )
                KawaiiIconView(.heart, size: 18)
            }
            HStack(spacing: 16) {
                // Play another shuffled Memory round (icon-only!)
                ZStack {
                    Capsule()
                        .fill(Color(red: 0.56, green: 0.88, blue: 0.74).opacity(0.35))
                        .frame(width: 52, height: 26)
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(red: 0.62, green: 0.98, blue: 0.80))
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    startNextRound()
                }

                // Finish and return to pet room (icon-only!)
                ZStack {
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.52, blue: 0.74).opacity(0.45))
                        .frame(width: 52, height: 26)
                    KawaiiIconView(.heart, size: 16)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    onFinish(max(4, roundsWon * 4))
                }
            }
        }
        .padding(.bottom, 8)
    }

    private func handleCardTap(at index: Int) {
        let result = engine.flipCard(at: index)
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
                engine.resolveMismatch(firstIndex: firstIdx, secondIndex: secondIdx)
            }
        }
    }

    private func startNextRound() {
        WKInterfaceDevice.current().play(.directionUp)
        roundToken += 1
        engine = MemoryGameEngine(pairCount: 4, shuffled: true)
        crownValue = WatchCrownMapper.crownValue(forIndex: 0, orientation: orientationMode, count: engine.cards.count)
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
