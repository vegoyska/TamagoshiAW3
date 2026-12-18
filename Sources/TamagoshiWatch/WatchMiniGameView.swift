import SwiftUI
import WatchKit

/// Ultra-lightweight 3-lane "Złap Bajty" Digital Crown mini-game tuned for Apple Watch Series 3.
struct WatchMiniGameView: View {
    let onFinish: (Int) -> Void

    @State private var playerLane: Int = 1 // 0, 1, 2
    @State private var crownLane: Double = 1.0
    @State private var byteLane: Int = Int.random(in: 0...2)
    @State private var byteRow: Int = 0 // 0...4
    @State private var score: Int = 0
    @State private var ticksRemaining: Int = 45 // ~16 seconds
    @State private var finished: Bool = false

    private let gameTimer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text("ZŁAP BAJTY")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
                Spacer()
                Text("★ \(score)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.yellow)
            }

            if finished {
                Spacer()
                Text("KONIEC GRY!")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(.green)
                Text("Wynik: \(score) bajtów")
                    .font(.system(size: 12, design: .monospaced))
                Spacer()
                Button("Odbierz XP") {
                    onFinish(score)
                }
                .tint(.green)
            } else {
                VStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { row in
                        HStack(spacing: 8) {
                            ForEach(0..<3, id: \.self) { lane in
                                cellSymbol(row: row, lane: lane)
                                    .frame(maxWidth: .infinity, minHeight: 16)
                                    .background(Color(red: 0.06, green: 0.12, blue: 0.09))
                                    .cornerRadius(4)
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button("◀") { movePlayer(-1) }
                        .font(.system(size: 12, weight: .bold))
                    Button("▶") { movePlayer(1) }
                        .font(.system(size: 12, weight: .bold))
                }
            }
        }
        .padding(.horizontal, 4)
        .focusable(true)
        .digitalCrownRotation(
            $crownLane,
            from: 0.0,
            through: 2.0,
            by: 1.0,
            sensitivity: .low,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
        .onChange(of: crownLane) { newVal in
            let clamped = max(0, min(2, Int(newVal.rounded())))
            playerLane = clamped
        }
        .onReceive(gameTimer) { _ in
            stepGame()
        }
    }

    @ViewBuilder
    private func cellSymbol(row: Int, lane: Int) -> some View {
        if row == 4 && lane == playerLane {
            Text("👾")
                .font(.system(size: 13))
        } else if row == byteRow && lane == byteLane {
            Text("💎")
                .font(.system(size: 12))
        } else {
            Text("·")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.gray.opacity(0.4))
        }
    }

    private func movePlayer(_ delta: Int) {
        let next = max(0, min(2, playerLane + delta))
        playerLane = next
        crownLane = Double(next)
    }

    private func stepGame() {
        guard !finished else { return }
        ticksRemaining -= 1
        if ticksRemaining <= 0 {
            finished = true
            WKInterfaceDevice.current().play(.notification)
            return
        }

        byteRow += 1
        if byteRow >= 4 {
            if byteLane == playerLane {
                score += 1
                WKInterfaceDevice.current().play(.click)
            }
            byteRow = 0
            byteLane = Int.random(in: 0...2)
        }
    }
}
