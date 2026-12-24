import Foundation

// Pure layout, touch and motion rules of the watch screen. They hold no SwiftUI code,
// so `swift test` covers them without a watch simulator.

/// Places the header, the pet stage and the icon dock so that none of them leaves the screen.
public struct WatchStageLayout: Equatable {
    public static let headerHeight: Double = 10.0
    public static let dockHeight: Double = 38.0
    /// Free space around the dock, so its whole frame stays visible.
    public static let dockSideInset: Double = 8.0
    public static let dockBottomInset: Double = 6.0
    public static let dockSlotWidth: Double = 48.0

    public let width: Double
    public let height: Double

    public init(width: Double, height: Double) {
        self.width = max(1.0, width)
        self.height = max(1.0, height)
    }

    public var dockWidth: Double { return max(1.0, width - 2.0 * Self.dockSideInset) }
    /// Height that reacts to touch: the visible dock plus the free space under it.
    public var dockTouchHeight: Double { return Self.dockHeight + Self.dockBottomInset }
    public var stageHeight: Double { return max(1.0, height - Self.headerHeight - dockTouchHeight) }
    public var petSize: Double { return min(stageHeight, width * 0.62, 104.0) }

    /// The pet grows upwards from its feet, so it may use the header height but no more.
    public func fittedPetScale(_ requested: Double) -> Double {
        return min(requested, (stageHeight + Self.headerHeight) / petSize)
    }
}

public enum DockTouchResult: Equatable {
    case none
    case activate(index: Int)
    case scroll(toIndex: Int)
}

/// Decides whether one finger touch on the dock was a tap on an icon or a swipe through the icons.
/// One gesture gives one result, so a swipe can never start an action by accident.
public enum DockTouchResolver {
    public static let tapSlop: Double = 10.0

    public static func resolve(
        locationX: Double,
        translationX: Double,
        translationY: Double,
        dockWidth: Double,
        slotWidth: Double = WatchStageLayout.dockSlotWidth,
        selectedIndex: Int,
        count: Int
    ) -> DockTouchResult {
        guard count > 0, slotWidth > 0 else { return .none }
        let distance = (translationX * translationX + translationY * translationY).squareRoot()
        if distance <= tapSlop {
            let offset = Int(((locationX - dockWidth / 2.0) / slotWidth).rounded())
            let index = selectedIndex + offset
            return (0..<count).contains(index) ? .activate(index: index) : .none
        }
        guard abs(translationX) > abs(translationY) else { return .none }
        let direction = translationX < 0 ? 1 : -1
        let steps = max(1, Int((abs(translationX) / slotWidth).rounded()))
        return .scroll(toIndex: max(0, min(count - 1, selectedIndex + direction * steps)))
    }
}

public extension PetTouchZone {
    /// Body part under a point of the square pet image (0, 0 = top left).
    static func zone(atX x: Double, y: Double, petSize: Double) -> PetTouchZone {
        guard petSize > 0 else { return .tummy }
        let nx = x / petSize
        let ny = y / petSize
        if ny < 0.42 {
            return nx < 0.5 ? .leftEar : .rightEar
        }
        if ny < 0.70 {
            if nx < 0.26 { return .leftEar }
            return nx > 0.74 ? .rightEar : .nose
        }
        return .tummy
    }
}

/// Body transform of the pet. One value, so the whole body moves with a single animation.
public struct PetPose: Equatable {
    public var tilt: Double
    public var squashX: Double
    public var squashY: Double
    public var bounceY: Double

    public init(tilt: Double = 0.0, squashX: Double = 1.0, squashY: Double = 1.0, bounceY: Double = 0.0) {
        self.tilt = tilt
        self.squashX = squashX
        self.squashY = squashY
        self.bounceY = bounceY
    }

    public static let neutral = PetPose()

    /// Soft "mochi" stretch that follows the finger.
    public static func following(translationX: Double, translationY: Double) -> PetPose {
        let x = max(-26.0, min(26.0, translationX))
        let y = max(-22.0, min(22.0, translationY))
        return PetPose(
            tilt: x * 0.42,
            squashX: max(0.90, min(1.13, 1.0 + y / 190.0 + abs(x) / 420.0)),
            squashY: max(0.88, min(1.12, 1.0 - y / 170.0))
        )
    }
}

public struct PetPoseKeyframe: Equatable {
    public let time: Double
    public let pose: PetPose

    public init(_ time: Double, _ pose: PetPose) {
        self.time = time
        self.pose = pose
    }
}

/// Short body-language scripts. Springs join the keyframes, and every script ends in the neutral pose.
public enum PetMotion {
    case poke(PetTouchZone?)
    case reaction(PetVisualAnimation)
    case hop
    case curiousTilt(left: Bool)
    case settle

    public var keyframes: [PetPoseKeyframe] {
        switch self {
        case .poke(let zone):
            let lean: Double
            switch zone {
            case .some(.leftEar): lean = -5.0
            case .some(.rightEar): lean = 5.0
            default: lean = 0.0
            }
            return Self.script([
                (0.0, PetPose(tilt: lean, squashX: 1.09, squashY: 0.90)),
                (0.12, PetPose(tilt: lean * 0.4, squashX: 0.97, squashY: 1.04, bounceY: -2.0)),
                (0.28, .neutral)
            ])
        case .hop:
            return Self.script(Self.hopFrames(from: 0.0, height: 7.0) + [(0.62, .neutral)])
        case .curiousTilt(let left):
            let side = left ? -1.0 : 1.0
            return Self.script([
                (0.0, PetPose(tilt: 7.0 * side, squashY: 1.02)),
                (0.75, PetPose(tilt: 5.0 * side)),
                (1.25, .neutral)
            ])
        case .settle:
            return Self.script([
                (0.0, PetPose(squashX: 1.05, squashY: 0.95)),
                (0.14, PetPose(squashX: 0.98, squashY: 1.03, bounceY: -1.5)),
                (0.30, .neutral)
            ])
        case .reaction(let animation):
            return Self.reactionFrames(animation)
        }
    }

    private static func script(_ frames: [(Double, PetPose)]) -> [PetPoseKeyframe] {
        return frames.map { PetPoseKeyframe($0.0, $0.1) }
    }

    /// Crouch, jump, land: the crouch before the jump is what makes it look soft.
    private static func hopFrames(from start: Double, height: Double) -> [(Double, PetPose)] {
        return [
            (start, PetPose(squashX: 1.08, squashY: 0.90)),
            (start + 0.14, PetPose(squashX: 0.95, squashY: 1.07, bounceY: -height)),
            (start + 0.36, PetPose(squashX: 1.07, squashY: 0.93))
        ]
    }

    private static func sway(
        center: Double, amplitude: Double, beats: Int, interval: Double, pose: PetPose
    ) -> [(Double, PetPose)] {
        return (0..<beats).map { beat in
            var p = pose
            let fade = 1.0 - 0.6 * Double(beat) / Double(max(1, beats))
            p.tilt = center + (beat % 2 == 0 ? -1.0 : 1.0) * amplitude * fade
            p.bounceY += beat % 2 == 0 ? -2.0 : 0.0
            return (Double(beat) * interval, p)
        }
    }

    private static func reactionFrames(_ animation: PetVisualAnimation) -> [PetPoseKeyframe] {
        switch animation {
        case .scratchLeftEar:
            return script(sway(center: -8.0, amplitude: 4.0, beats: 9, interval: 0.14, pose: PetPose(squashX: 1.03, squashY: 0.97))
                + [(1.40, .neutral)])
        case .scratchRightEar:
            return script(sway(center: 8.0, amplitude: 4.0, beats: 9, interval: 0.14, pose: PetPose(squashX: 1.03, squashY: 0.97))
                + [(1.40, .neutral)])
        case .petting:
            return script(sway(center: 0.0, amplitude: 6.0, beats: 6, interval: 0.24, pose: PetPose(squashX: 1.03, squashY: 0.97))
                + [(1.55, .neutral)])
        case .hugging, .loving:
            // Squeeze tight, hold the cuddle while rocking, then let go.
            return script([
                (0.0, PetPose(squashX: 1.05, squashY: 0.94)),
                (0.18, PetPose(tilt: -4.0, squashX: 0.92, squashY: 1.06, bounceY: -4.0)),
                (0.62, PetPose(tilt: 4.0, squashX: 0.93, squashY: 1.05, bounceY: -3.0)),
                (1.06, PetPose(tilt: -3.0, squashX: 0.94, squashY: 1.04, bounceY: -3.0)),
                (1.50, PetPose(tilt: 2.0, squashX: 1.04, squashY: 0.96)),
                (1.80, .neutral)
            ])
        case .eating:
            return script([
                (0.0, PetPose(squashX: 0.96, squashY: 1.05, bounceY: -2.0)),
                (0.16, PetPose(squashX: 1.07, squashY: 0.93)),
                (0.34, PetPose(squashX: 0.98, squashY: 1.03)),
                (0.50, PetPose(squashX: 1.05, squashY: 0.95)),
                (0.68, .neutral)
            ])
        case .bathing:
            return script(sway(center: 0.0, amplitude: 5.0, beats: 10, interval: 0.16, pose: PetPose(squashX: 0.98, squashY: 1.02))
                + [(1.70, .neutral)])
        case .knocking:
            return script([
                (0.0, PetPose(squashX: 0.97, squashY: 1.04, bounceY: -3.0)),
                (0.22, PetPose(squashX: 1.05, squashY: 0.96, bounceY: 1.0)),
                (0.44, PetPose(squashX: 0.97, squashY: 1.04, bounceY: -3.0)),
                (0.66, PetPose(squashX: 1.05, squashY: 0.96, bounceY: 1.0)),
                (0.95, PetPose(tilt: 6.0)),
                (1.60, .neutral)
            ])
        case .sendingHearts:
            return script(hopFrames(from: 0.0, height: 8.0) + hopFrames(from: 0.56, height: 6.0) + [(1.18, .neutral)])
        case .sneezing:
            return script([
                (0.0, PetPose(tilt: -5.0, squashX: 0.95, squashY: 1.07, bounceY: -3.0)),
                (0.34, PetPose(tilt: 5.0, squashX: 1.12, squashY: 0.88)),
                (0.56, PetPose(tilt: -2.0, squashX: 0.98, squashY: 1.03)),
                (0.80, .neutral)
            ])
        case .dizzy:
            return script(sway(center: 0.0, amplitude: 11.0, beats: 9, interval: 0.24, pose: .neutral)
                + [(2.25, .neutral)])
        case .yawning:
            return script([
                (0.0, PetPose(squashX: 1.03, squashY: 0.97)),
                (0.30, PetPose(tilt: -3.0, squashX: 0.95, squashY: 1.08)),
                (1.10, PetPose(squashX: 1.05, squashY: 0.95)),
                (1.50, .neutral)
            ])
        case .idle, .blinking, .sleeping:
            return [PetPoseKeyframe(0.0, .neutral)]
        }
    }
}
