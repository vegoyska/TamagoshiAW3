import SwiftUI
import WatchKit

/// Cute zero-text star & heart catcher mini-game controlled smoothly with Digital Crown!
struct WatchMiniGameView: View {
    let species: PetSpecies
    let onFinish: (Int) -> Void

    @State private var playerLane: Int = 1 // 0, 1, 2
    @State private var crownLane: Double = 1.0
    @State private var itemLane: Int = Int.random(in: 0...2)
    @State private var itemRow: Int = 0 // 0...4
    @State private var score: Int = 0
    @State private var ticksRemaining: Int = 45
    @State private var finished: Bool = false

    private let gameTimer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color(red: 0.09, green: 0.05, blue: 0.14)
                .edgesIgnoringSafeArea(.all)

            VStack(spacing: 4) {
                HStack {
                    Text("💖")
                        .font(.system(size: 13))
                    Spacer()
                    Text("⭐ \(score)")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                }
                .padding(.horizontal, 6)

                if finished {
                    Spacer()
                    Text("🎉 ⭐ \(score) 🎉")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(.yellow)
                    Spacer()
                    Button(action: { onFinish(score) }) {
                        Text("💖 OK")
                            .font(.system(size: 14, weight: .bold))
                            .frame(maxWidth: .infinity)
                    }
                    .tint(.pink)
                } else {
                    VStack(spacing: 3) {
                        ForEach(0..<5, id: \.self) { row in
                            HStack(spacing: 8) {
                                ForEach(0..<3, id: \.self) { lane in
                                    cellSymbol(row: row, lane: lane)
                                        .frame(maxWidth: .infinity, minHeight: 18)
                                        .background(Color(red: 0.16, green: 0.09, blue: 0.24))
                                        .cornerRadius(6)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
            .padding(.vertical, 4)
        }
        .edgesIgnoringSafeArea(.all)
        .navigationBarHidden(true)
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
            Text(species.icon)
                .font(.system(size: 15))
        } else if row == itemRow && lane == itemLane {
            Text(score % 2 == 0 ? "💖" : "⭐")
                .font(.system(size: 13))
        } else {
            Text("·")
                .font(.system(size: 10))
                .foregroundColor(.pink.opacity(0.25))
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
        if itemRow >= 4 {
            if itemLane == playerLane {
                score += 1
                WKInterfaceDevice.current().play(.click)
            }
            itemRow = 0
            itemLane = Int.random(in: 0...2)
        }
    }
}
