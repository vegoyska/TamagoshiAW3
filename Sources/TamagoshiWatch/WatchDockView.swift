import SwiftUI

/// Bottom icon wheel. The chosen icon is always in the middle, the crown or a swipe turns the wheel,
/// and one tap on any visible icon starts it.
struct WatchDockView: View {
    let layout: WatchStageLayout
    /// Fractional position of the wheel, straight from the Digital Crown.
    let position: Double
    let selected: WatchCarouselAction
    let isAwake: Bool
    let onScroll: (WatchCarouselAction) -> Void
    let onActivate: (WatchCarouselAction) -> Void
    let onTouch: () -> Void

    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.32, dampingFraction: 0.78)))
    private var dragX: CGFloat = 0.0
    @State private var pressed: WatchCarouselAction? = nil

    private var actions: [WatchCarouselAction] { return WatchCarouselAction.allCases }
    private var dockWidth: CGFloat { return CGFloat(layout.dockWidth) }
    private var slot: CGFloat { return CGFloat(WatchStageLayout.dockSlotWidth) }

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color(red: 0.20, green: 0.09, blue: 0.18))
            Circle()
                .fill(Color.pink.opacity(0.35))
                .overlay(Circle().stroke(Color.yellow, lineWidth: 2))
                .frame(width: 32, height: 32)
            ForEach(actions) { item in
                icon(for: item)
            }
        }
        .frame(width: dockWidth, height: CGFloat(WatchStageLayout.dockHeight))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color(red: 1.0, green: 0.62, blue: 0.80).opacity(0.75), lineWidth: 1.5)
        )
        .opacity(isAwake ? 1.0 : 0.72)
        .animation(.easeInOut(duration: 0.4), value: isAwake)
        // The free space under the dock belongs to it too: small fingers often land low.
        .padding(.bottom, CGFloat(WatchStageLayout.dockBottomInset))
        .contentShape(Rectangle())
        .gesture(touch)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func icon(for item: WatchCarouselAction) -> some View {
        let x = (CGFloat(item.rawValue) - CGFloat(position)) * slot + dragX
        let isVisible = abs(x) < dockWidth / 2.0 + slot / 2.0
        KawaiiIconView(item.iconKind, size: 22)
            .scaleEffect(pressed == item ? 1.25 : (item == selected ? 1.05 : 0.86))
            .opacity(item == selected ? 1.0 : 0.85)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: pressed)
            .frame(width: slot, height: CGFloat(WatchStageLayout.dockHeight))
            .offset(x: x)
            .accessibilityElement()
            .accessibilityLabel(Text(item.titlePL))
            .accessibilityIdentifier("dock.\(item.rawValue)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onActivate(item) }
            .accessibilityHidden(!isVisible)
    }

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($dragX) { value, state, _ in
                // Resist at both ends, so the wheel feels like it has a last icon.
                let atEdge = (selected == actions.first && value.translation.width > 0)
                    || (selected == actions.last && value.translation.width < 0)
                state = abs(value.translation.width) > CGFloat(DockTouchResolver.tapSlop)
                    ? value.translation.width * (atEdge ? 0.25 : 1.0)
                    : 0.0
            }
            .onChanged { value in
                let hit = action(for: resolve(value))
                if pressed != hit {
                    pressed = hit
                }
            }
            .onEnded { value in
                pressed = nil
                onTouch()
                switch resolve(value) {
                case .none:
                    break
                case .activate(let index):
                    if let item = WatchCarouselAction(rawValue: index) { onActivate(item) }
                case .scroll(let index):
                    if let item = WatchCarouselAction(rawValue: index) { onScroll(item) }
                }
            }
    }

    private func resolve(_ value: DragGesture.Value) -> DockTouchResult {
        return DockTouchResolver.resolve(
            locationX: Double(value.startLocation.x),
            translationX: Double(value.translation.width),
            translationY: Double(value.translation.height),
            dockWidth: layout.dockWidth,
            selectedIndex: selected.rawValue,
            count: actions.count
        )
    }

    private func action(for result: DockTouchResult) -> WatchCarouselAction? {
        if case .activate(let index) = result {
            return WatchCarouselAction(rawValue: index)
        }
        return nil
    }

}

extension WatchCarouselAction {
    var iconKind: KawaiiIconKind {
        switch self {
        case .pet: return .heart
        case .feed: return .apple
        case .miniGame: return .die
        case .story: return .book
        case .chat: return .mic
        case .clean: return .bubble
        case .settings: return .gear
        }
    }
}
