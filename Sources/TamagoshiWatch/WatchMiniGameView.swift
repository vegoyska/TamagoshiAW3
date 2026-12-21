import SwiftUI
import WatchKit

/// Cute zero-text LANDSCAPE star & heart catcher mini-game matching the exact watch orientation!
/// Rotate Digital Crown to glide left/right across 5 wide lanes and catch falling hearts & stars!
struct WatchMiniGameView: View {
    let species: PetSpecies
    let orientationMode: WatchOrientationMode
    let onFinish: (Int) -> Void

    @State private var playerLane: Int = 2 // 0...4
    @State private var crownLane: Double = 2.0
    @State private var itemLane: Int = Int.random(in: 0...4)
    @State private var itemRow: Int = 0 // 0...3
    @State private var score: Int = 0
    @State private var ticksRemaining: Int = 45
    @State private var finished: Bool = false

    private let gameTimer = Timer.publish(every: 0.36, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            let contentW = orientationMode.isLandscape ? geo.size.height : geo.size.width
            let contentH = orientationMode.isLandscape ? geo.size.width : geo.size.height

            ZStack {
                Color.black
                    .edgesIgnoringSafeArea(.all)

                RadialGradient(
                    gradient: Gradient(stops: [
                        .init(color: Color(red: 0.28, green: 0.12, blue: 0.24), location: 0.0),
                        .init(color: Color(red: 0.12, green: 0.05, blue: 0.11), location: 0.65),
                        .init(color: Color.black, location: 0.96)
                    ]),
                    center: .center,
                    startRadius: 6,
                    endRadius: max(geo.size.width, geo.size.height) * 0.56
                )
                .edgesIgnoringSafeArea(.all)

                gameBoardBody
                    .frame(width: contentW, height: contentH)
                    .rotationEffect(.degrees(orientationMode.degrees))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .edgesIgnoringSafeArea(.all)
        .navigationBarHidden(true)
        .focusable(true)
        .digitalCrownRotation(
            $crownLane,
            from: 0.0,
            through: 4.0,
            by: 1.0,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: crownLane) { newVal in
            let clamped = max(0, min(4, Int(newVal.rounded())))
            playerLane = clamped
        }
        .onReceive(gameTimer) { _ in
            stepGame()
        }
    }

    @ViewBuilder
    private var gameBoardBody: some View {
        VStack(spacing: 4) {
            // Top score strip (zero text — just sparkling icons + number!)
            HStack {
                KawaiiIconView(.heart, size: 14)
                Spacer()
                HStack(spacing: 3) {
                    KawaiiIconView(.star, size: 14)
                    Text("\(score)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)

            if finished {
                Spacer()
                HStack(spacing: 6) {
                    KawaiiIconView(.star, size: 22)
                    Text("\(score)")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                    KawaiiIconView(.heart, size: 22)
                }
                Spacer()
                Button(action: { onFinish(score) }) {
                    HStack(spacing: 4) {
                        KawaiiIconView(.heart, size: 15)
                        Text("OK")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .tint(.pink)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            } else {
                VStack(spacing: 3) {
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<5, id: \.self) { lane in
                                cellSymbol(row: row, lane: lane)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(Color.white.opacity(0.06))
                                    .cornerRadius(6)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            }
        }
    }

    @ViewBuilder
    private func cellSymbol(row: Int, lane: Int) -> some View {
        if row == 3 && lane == playerLane {
            KawaiiBunnyView(species: species, stage: .baby, mood: .happy, animation: .idle, frame: score % 2, size: 22)
        } else if row == itemRow && lane == itemLane {
            KawaiiIconView(score % 2 == 0 ? .heart : .star, size: 15)
        } else {
            Circle()
                .fill(Color.pink.opacity(0.16))
                .frame(width: 3, height: 3)
        }
    }

    private func stepGame() {
        guard !finished else { return }
        ticksRemaining -= 1
        if ticksRemaining <= 0 {
            finished = true
            WKInterfaceDevice.current().play(.notification)
            return
        }

        itemRow += 1
        if itemRow >= 3 {
            if itemLane == playerLane {
                score += 1
                WKInterfaceDevice.current().play(.click)
            }
            itemRow = 0
            itemLane = Int.random(in: 0...4)
        }
    }
}
