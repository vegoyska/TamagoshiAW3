import SwiftUI

struct WatchMainView: View {
    @ObservedObject var viewModel: WatchGameViewModel
    @State private var crownValue: Double = 0.0

    private let animTimer = Timer.publish(every: 0.65, on: .main, in: .common).autoconnect()

    private var selectedAction: WatchCarouselAction {
        let count = WatchCarouselAction.allCases.count
        let idx = Int(crownValue.rounded()) % count
        let normalized = idx < 0 ? (idx + count) : idx
        return WatchCarouselAction(rawValue: normalized) ?? .feed
    }

    var body: some View {
        VStack(spacing: 3) {
            // Top compact HUD for 38mm / 42mm Series 3
            HStack(spacing: 4) {
                Text(viewModel.petState.stage.shortBadge)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(red: 0.24, green: 0.93, blue: 0.60))
                Spacer()
                MiniStatDot(icon: "🍖", value: viewModel.petState.hunger)
                MiniStatDot(icon: "😊", value: viewModel.petState.happiness)
                MiniStatDot(icon: "⚡", value: viewModel.petState.energy)
                MiniStatDot(icon: "🧼", value: viewModel.petState.hygiene)
            }
            .padding(.horizontal, 2)

            // Retro CRT Viewport
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(red: 0.05, green: 0.11, blue: 0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color(red: 0.24, green: 0.93, blue: 0.60).opacity(0.45), lineWidth: 1)
                    )

                VStack(spacing: 2) {
                    ZStack(alignment: .bottomTrailing) {
                        PixelSpriteView(
                            grid: PixelSprites.spriteGrid(
                                for: viewModel.petState.stage,
                                mood: viewModel.petState.currentMood,
                                frame: viewModel.spriteFrame
                            ),
                            size: 62
                        )
                        .onTapGesture {
                            viewModel.tapPet()
                        }

                        if viewModel.petState.poopCount > 0 {
                            HStack(spacing: 1) {
                                ForEach(0..<min(viewModel.petState.poopCount, 3), id: \.self) { _ in
                                    PixelSpriteView(grid: PixelSprites.poopSprite8x8, size: 14)
                                }
                            }
                        }
                    }

                    Text(viewModel.speechBubble)
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundColor(Color(red: 0.72, green: 0.98, blue: 0.84))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 4)
                }
                .padding(.vertical, 3)

                if viewModel.petState.isSleeping {
                    VStack {
                        HStack {
                            Spacer()
                            Text("Zzz")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(.cyan)
                                .padding(4)
                        }
                        Spacer()
                    }
                }
            }
            .frame(maxWidth: .infinity)

            // Digital Crown Action Carousel
            if viewModel.petState.isHibernating {
                Button(action: { viewModel.applyPetAction(.revive) }) {
                    Text("⚡ Reanimuj")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                }
                .tint(.purple)
            } else {
                HStack(spacing: 4) {
                    Button(action: { shiftAction(-1) }) {
                        Text("◀")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 24, height: 28)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .background(Color.gray.opacity(0.25))
                    .cornerRadius(6)

                    Button(action: { viewModel.triggerCarouselAction(selectedAction) }) {
                        HStack(spacing: 4) {
                            Text(selectedAction.icon)
                            Text(selectedAction.titlePL)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        .frame(maxWidth: .infinity, minHeight: 28)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .background(Color(red: 0.16, green: 0.56, blue: 0.36))
                    .foregroundColor(.white)
                    .cornerRadius(6)

                    Button(action: { shiftAction(1) }) {
                        Text("▶")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 24, height: 28)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .background(Color.gray.opacity(0.25))
                    .cornerRadius(6)
                }
            }
        }
        .padding(.horizontal, 2)
        .focusable(true)
        .digitalCrownRotation(
            $crownValue,
            from: 0.0,
            through: Double(WatchCarouselAction.allCases.count - 1),
            by: 1.0,
            sensitivity: .low,
            isContinuous: true,
            isHapticFeedbackEnabled: true
        )
        .onReceive(animTimer) { _ in
            viewModel.tickAnimationAndTime()
        }
        .sheet(isPresented: $viewModel.showChatSheet) {
            WatchChatView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showMiniGameSheet) {
            WatchMiniGameView(onFinish: { score in
                viewModel.finishMiniGame(score: score)
            })
        }
    }

    private func shiftAction(_ delta: Int) {
        let count = WatchCarouselAction.allCases.count
        let next = (selectedAction.rawValue + delta + count) % count
        crownValue = Double(next)
        viewModel.playHaptic("click")
    }
}

private struct MiniStatDot: View {
    let icon: String
    let value: Double

    private var barColor: Color {
        if value < 25.0 { return .red }
        if value < 55.0 { return .yellow }
        return .green
    }

    var body: some View {
        VStack(spacing: 1) {
            Text(icon)
                .font(.system(size: 8))
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.gray.opacity(0.35))
                    .frame(width: 16, height: 3)
                Rectangle()
                    .fill(barColor)
                    .frame(width: max(1, CGFloat(value / 100.0) * 16.0), height: 3)
            }
        }
    }
}
