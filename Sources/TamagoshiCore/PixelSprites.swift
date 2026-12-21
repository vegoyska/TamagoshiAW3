import Foundation

/// Cute kawaii 16x16 retro pixel-art sprites & pastel palette designed for a 6-year-old.
/// Rendered into a single CGImage via CoreGraphics for smooth 60 FPS on Apple Watch Series 3.
public enum PixelSprites {
    public struct RGBAColor: Equatable {
        public let r: UInt8
        public let g: UInt8
        public let b: UInt8
        public let a: UInt8

        public init(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 255) {
            self.r = r
            self.g = g
            self.b = b
            self.a = a
        }
    }

    public static func paletteColor(for char: Character) -> RGBAColor {
        switch char {
        case "K": return RGBAColor(58, 34, 68, 255)    // Soft plum outline (warmer than harsh black)
        case "P": return RGBAColor(255, 178, 214, 255) // Kawaii pastel pink body
        case "W": return RGBAColor(255, 244, 248, 255) // Creamy pearl belly / highlight
        case "L": return RGBAColor(214, 176, 255, 255) // Pastel lavender accent
        case "M": return RGBAColor(156, 242, 224, 255) // Soft mint ribbon / ear inner
        case "E": return RGBAColor(255, 255, 255, 255) // Big sparkly eye shine
        case "D": return RGBAColor(42, 24, 52, 255)    // Dark pupil
        case "R": return RGBAColor(255, 108, 158, 255) // Rosy blush & hearts
        case "H": return RGBAColor(255, 68, 128, 255)  // Bright heart red-pink
        case "Y": return RGBAColor(255, 222, 98, 255)  // Golden star / crown
        case "C": return RGBAColor(132, 224, 255, 255) // Bubble / sky blue
        case "B": return RGBAColor(168, 118, 82, 255)  // Cute cartoon poop brown
        default:  return RGBAColor(0, 0, 0, 0)         // Transparent
        }
    }

    public static func spriteGrid(
        for stage: PetStage,
        mood: PetMood,
        animation: PetVisualAnimation,
        frame: Int
    ) -> [String] {
        let f = frame % 2

        if mood == .hibernating {
            return f == 0 ? sleepyCloud0 : sleepyCloud1
        }
        if stage == .egg {
            return animation == .petting || animation == .hugging
                ? eggHappy
                : (f == 0 ? eggFrame0 : eggFrame1)
        }

        switch animation {
        case .petting, .hugging, .sendingHearts:
            switch stage {
            case .egg: return eggHappy
            case .baby: return f == 0 ? babyHappy0 : babyHappy1
            case .teen: return f == 0 ? teenHappy0 : teenHappy1
            case .master: return f == 0 ? masterHappy0 : masterHappy1
            }
        case .eating:
            return f == 0 ? cuteEating0 : cuteEating1
        case .bathing:
            return f == 0 ? babyHappy0 : babyHappy1
        case .knocking:
            return f == 0 ? cuteKnock0 : cuteKnock1
        case .sleeping:
            return f == 0 ? cuteSleep0 : cuteSleep1
        case .blinking:
            switch stage {
            case .egg: return eggFrame0
            case .baby: return babyBlink
            case .teen: return teenBlink
            case .master: return masterBlink
            }
        case .idle:
            if mood == .sleepy {
                return f == 0 ? cuteSleep0 : cuteSleep1
            }
            switch stage {
            case .egg: return f == 0 ? eggFrame0 : eggFrame1
            case .baby: return f == 0 ? babyFrame0 : babyFrame1
            case .teen: return f == 0 ? teenFrame0 : teenFrame1
            case .master: return f == 0 ? masterFrame0 : masterFrame1
            }
        }
    }

    // Legacy 3-argument helper for iPhone preview / tests
    public static func spriteGrid(for stage: PetStage, mood: PetMood, frame: Int) -> [String] {
        return spriteGrid(for: stage, mood: mood, animation: mood == .sleepy ? .sleeping : .idle, frame: frame)
    }

    // MARK: - 8x8 Cute Props
    public static let heartSprite8x8: [String] = [
        "........",
        ".HH..HH.",
        "HEHHHRHH",
        "HHHHHHHH",
        ".HHHHHH.",
        "..HHHH..",
        "...HH...",
        "........"
    ]

    public static let sparkleSprite8x8: [String] = [
        "...Y....",
        "...Y....",
        "..YYY...",
        "YYYYYYY.",
        "..YYY...",
        "...Y....",
        "...Y....",
        "........"
    ]

    public static let cupcakeSprite8x8: [String] = [
        "...HH...",
        "..PPPP..",
        ".PPWWPP.",
        "PPPPPPPP",
        ".YYYYYY.",
        ".YKYKYK.",
        "..KKKK..",
        "........"
    ]

    public static let bubbleSprite8x8: [String] = [
        "..CCCC..",
        ".CEWWCC.",
        "CE....CC",
        "C......C",
        "C......C",
        "CC....CC",
        ".CCCCCC.",
        "..CCCC.."
    ]

    public static let poopSprite8x8: [String] = [
        "...BB...",
        "..BBBB..",
        "..BBBB..",
        ".BBBBBB.",
        ".BBEBBB.",
        "BBBBBBBB",
        "BBBBBBBB",
        ".KKKKKK."
    ]

    // MARK: - Pastel Heart Egg (16x16)
    private static let eggFrame0: [String] = [
        "................",
        "......KKKK......",
        "....KKWWWWKK....",
        "...KWWPPPPWWK...",
        "..KWPPPPPPPPWK..",
        "..KPPPHPPPHPPK..",
        ".KPPPHHHPHHHPPK.",
        ".KPPPPHHHHHPPPK.",
        ".KPPPPPHHHPPPPK.",
        ".KPPPPPPHPPPPPK.",
        "..KPPPPPPPPPPK..",
        "..KPPYPPPPYPPK..",
        "...KKPPPPPPKK...",
        ".....KKKKKK.....",
        "................",
        "................"
    ]

    private static let eggFrame1: [String] = [
        "................",
        ".....KKKKKK.....",
        "...KKWWWWWWKK...",
        "..KWWPPPPPPWWK..",
        ".KWPPPPPPPPPPWK.",
        ".KPPPPHPPPHPPPK.",
        ".KPPPHHHPHHHPPK.",
        ".KPPPPHHHHHPPPK.",
        ".KPPPPPHHHPPPPK.",
        "..KPPPPPHPPPPK..",
        "..KPPYPPPPYPPK..",
        "...KKPPPPPPKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................"
    ]

    private static let eggHappy: [String] = [
        "...H........H...",
        "..HHH.KKKK.HHH..",
        "...HKKWWWWKKH...",
        "...KWWPPPPWWK...",
        "..KWPPPPPPPPWK..",
        "..KPPPHPPPHPPK..",
        ".KPPPHHHPHHHPPK.",
        ".KPPPPHHHHHPPPK.",
        ".KPPPPPHHHPPPPK.",
        "..KPPPPPHPPPPK..",
        "...KKPPPPPPKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Kawaii Baby Puff (16x16)
    private static let babyFrame0: [String] = [
        "................",
        "...KK......KK...",
        "..KPPK....KPPK..",
        "..KPMKKKKKKMPK..",
        "..KPPWWWWWWPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPEEKPPPEEKPK.",
        ".KPPDDKPPPDDKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPPKKPPPPPK.",
        "..KPPWWWWWWPPK..",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        "....KK....KK....",
        "................",
        "................"
    ]

    private static let babyFrame1: [String] = [
        "...KK......KK...",
        "..KPPK....KPPK..",
        "..KPMKKKKKKMPK..",
        "..KPPWWWWWWPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPEEKPPPEEKPK.",
        ".KPPDDKPPPDDKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWWWWWPPK..",
        "..KKPWWWWWWPKK..",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let babyBlink: [String] = [
        "................",
        "...KK......KK...",
        "..KPPK....KPPK..",
        "..KPMKKKKKKMPK..",
        "..KPPWWWWWWPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKKKPPPKKKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPPKKPPPPPK.",
        "..KPPWWWWWWPPK..",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        "....KK....KK....",
        "................",
        "................"
    ]

    private static let babyHappy0: [String] = [
        "..HH........HH..",
        ".HHHH......HHHH.",
        "..HHK.KKKK.KHH..",
        "..KPMKWWWWKMPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPK..KPPK..KPK.",
        ".KPRRPPPPPPRRPK.",
        ".KPPPPKHHKPPPPK.",
        ".KPKPWWWWWWPKPK.",
        "..KK.KPPPPK.KK..",
        ".....KK..KK.....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let babyHappy1: [String] = [
        "....H......H....",
        "...KK.Y..Y.KK...",
        "..KPPK....KPPK..",
        "..KPMKKKKKKMPK..",
        ".KPPPPWWWWPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPK..KPPK..KPK.",
        ".KPRRPPPPPPRRPK.",
        ".KPPPKHHHHKPPPK.",
        "..KPPWWWWWWPPK..",
        ".KPK.KPPPPK.KPK.",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Kawaii Teen Bunny-Cat with Bow (16x16)
    private static let teenFrame0: [String] = [
        "...KK..HH..KK...",
        "..KLPKHHHHKPLK..",
        "..KLMK.HH.KMLK..",
        "..KLLKKKKKKLLK..",
        ".KLLLLWWWWLLLLK.",
        ".KLLEEKLLLEEKLLK",
        ".KLLDDKLLLDDKLLK",
        ".KLRLLLLLLLLRLK.",
        ".KLLLLPKKPLLLLK.",
        "..KLLWWWWWWLLK..",
        ".KPKLLWWWWLLKPK.",
        ".KK.KLLLLLLK.KK.",
        "....KLL..LLK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let teenFrame1: [String] = [
        "..KK...HH...KK..",
        ".KLPK.HHHH.KPLK.",
        "..KLMK.HH.KMLK..",
        "..KLLKKKKKKLLK..",
        ".KLLLLWWWWLLLLK.",
        ".KLLEEKLLLEEKLLK",
        ".KLLDDKLLLDDKLLK",
        ".KLRLLLLLLLLRLK.",
        ".KLLLLKHHKLLLLK.",
        ".KPKLLWWWWLLKPK.",
        "..K.KLLLLLLK.K..",
        "....KLLLLLLK....",
        "...KLL....LLK...",
        "...KKK....KKK...",
        "................",
        "................"
    ]

    private static let teenBlink: [String] = [
        "...KK..HH..KK...",
        "..KLPKHHHHKPLK..",
        "..KLMK.HH.KMLK..",
        "..KLLKKKKKKLLK..",
        ".KLLLLWWWWLLLLK.",
        ".KLLLLLLLLLLLLK.",
        ".KLLKKKLLLKKKLLK",
        ".KLRLLLLLLLLRLK.",
        ".KLLLLPKKPLLLLK.",
        "..KLLWWWWWWLLK..",
        ".KPKLLWWWWLLKPK.",
        ".KK.KLLLLLLK.KK.",
        "....KLL..LLK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let teenHappy0: [String] = [
        ".HHKK..HH..KKHH.",
        "..KLPKHHHHKPLK..",
        "..KLMK.HH.KMLK..",
        "..KLLKKKKKKLLK..",
        ".KLLLLWWWWLLLLK.",
        ".KLLKLKLLKLKLLK.",
        ".KLK..KLLK..KLK.",
        ".KLRRLLLLLLRRLK.",
        ".KLLLLKHHKLLLLK.",
        ".KPKLLWWWWLLKPK.",
        ".KK.KLLLLLLK.KK.",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let teenHappy1: [String] = [
        "...KK.YHHY.KK...",
        "..KLPKHHHHKPLK..",
        "..KLMK.HH.KMLK..",
        "..KLLKKKKKKLLK..",
        ".KLLLLWWWWLLLLK.",
        ".KLLKLKLLKLKLLK.",
        ".KLK..KLLK..KLK.",
        ".KLRRLLLLLLRRLK.",
        ".KLLLKHHHHKLLLK.",
        "..KLLLWWWWLLLK..",
        ".KPK.KLLLLK.KPK.",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Kawaii Master Unicorn-Princess (16x16)
    private static let masterFrame0: [String] = [
        "....Y..YY..Y....",
        "....YYYYYYYY....",
        "..KKK.KKKK.KKK..",
        ".KPMKKWWWWKKMPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPEEKPPPEEKPK.",
        ".KPPDDKPPPDDKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWHHWWPPK..",
        ".KYKPPWWWWPPKYK.",
        ".KK.KPPPPPPK.KK.",
        "....KPP..PPK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let masterFrame1: [String] = [
        "...Y...YY...Y...",
        "....YYYYYYYY....",
        "..KKK.KKKK.KKK..",
        ".KPMKKWWWWKKMPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPEEKPPPEEKPK.",
        ".KPPDDKPPPDDKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPKHHHHKPPPK.",
        ".KYKPPWWHWPPKYK.",
        "..K.KPPPPPPK.K..",
        "....KPPPPPPK....",
        "...KPP....PPK...",
        "...KKK....KKK...",
        "................",
        "................"
    ]

    private static let masterBlink: [String] = [
        "....Y..YY..Y....",
        "....YYYYYYYY....",
        "..KKK.KKKK.KKK..",
        ".KPMKKWWWWKKMPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKKKPPPKKKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWHHWWPPK..",
        ".KYKPPWWWWPPKYK.",
        ".KK.KPPPPPPK.KK.",
        "....KPP..PPK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let masterHappy0: [String] = [
        ".HH.Y..YY..Y.HH.",
        "....YYYYYYYY....",
        "..KKK.KKKK.KKK..",
        ".KPMKKWWWWKKMPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPK..KPPK..KPK.",
        ".KPRRPPPPPPRRPK.",
        ".KPPPKHHHHKPPPK.",
        ".KYKPPWWHWPPKYK.",
        ".KK.KPPPPPPK.KK.",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let masterHappy1: [String] = [
        "...HY..YY..YH...",
        "....YYYYYYYY....",
        "..KKK.KKKK.KKK..",
        ".KPMKKWWWWKKMPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPK..KPPK..KPK.",
        ".KPRRPPPPPPRRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWHHWWPPK..",
        ".KYK.KPPPPK.KYK.",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Cute Eating (Am-Am!)
    private static let cuteEating0: [String] = [
        "......HH........",
        ".....PPPP.......",
        "...KKYYYYKK.....",
        "..KPPWWWWPPK....",
        ".KPPPPPPPPPPK...",
        ".KPPEEKPPEEKPK..",
        ".KPPDDKPPDDKPK..",
        ".KPRPPPPPPPRPK..",
        ".KPPPKHHHHKPPK..",
        ".KPPPKHHHHKPPK..",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        "....KK....KK....",
        "................",
        "................",
        "................"
    ]

    private static let cuteEating1: [String] = [
        "................",
        "...KK......KK...",
        "..KPPK....KPPK..",
        "..KPMKKKKKKMPK..",
        ".KPPPPWWWWPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPK..KPPK..KPK.",
        ".KPRRPPPPPPRRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Cute Knocking on Glass ("Puk, puk!")
    private static let cuteKnock0: [String] = [
        "..Y..........Y..",
        "...KK......KK...",
        "..KPPK....KPPK..",
        ".KPPPMKKKKMPPPK.",
        ".KPPWWWWWWWWPPK.",
        "KPPPEEKPPPEEKPPK",
        "KPPPDDKPPPDDKPPK",
        "KPPRPPPPPPPPRPPK",
        "KPPPPPKHHKPPPPPK",
        ".KPPWWWWWWWWPPK.",
        "KWWKPPWWWWPPKWWK",
        "KWWKPPPPPPPPKWWK",
        ".KK.KKPPPPKK.KK.",
        ".....KK..KK.....",
        "................",
        "................"
    ]

    private static let cuteKnock1: [String] = [
        ".....HH..HH.....",
        "...KK.HHHH.KK...",
        "..KPPK.HH.KPPK..",
        ".KPPPMKKKKMPPPK.",
        ".KPPWWWWWWWWPPK.",
        "KPPPEEKPPPEEKPPK",
        "KPPPDDKPPPDDKPPK",
        "KPPRRPPPPPPRRPPK",
        "KPPPPKHHHHKPPPPK",
        "KWWKPPWWWWPPKWWK",
        "KWWKPPWWWWPPKWWK",
        ".KK.KPPPPPPK.KK.",
        "....KK....KK....",
        "................",
        "................",
        "................"
    ]

    // MARK: - Cute Sleeping
    private static let cuteSleep0: [String] = [
        "...........CC...",
        "............C...",
        ".....KKKKKKCC...",
        "...KKPPPPPPKK...",
        "..KPPWWWWWWPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPKKKPPPKKKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPPKKPPPPPK.",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let cuteSleep1: [String] = [
        "..........CCC...",
        "...........C....",
        ".........CCC....",
        "....KKKKKKKK....",
        "..KKPPPPPPPPKK..",
        ".KPPWWWWWWWWPPK.",
        ".KPPKKKPPPKKKPK.",
        ".KPRPPPPPPPPRPK.",
        ".KPPPPKHHKPPPPK.",
        "..KPPWWWWWWPPK..",
        "...KKPPPPPPKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Sleepy Cloud (Hibernation — gentle & non-scary for a 6-year-old)
    private static let sleepyCloud0: [String] = [
        "................",
        ".....KKKKKK.....",
        "...KKLLLLLLKK...",
        "..KLLWWWWWWLLK..",
        ".KLLLLLLLLLLLLK.",
        ".KLLKKKLLLKKKLLK",
        ".KLRLLLLLLLLRLK.",
        ".KLLLLPKKPLLLLK.",
        "..KLLWWWWWWLLK..",
        "...KKLLLLLLKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let sleepyCloud1: [String] = [
        ".....KKKKKK.....",
        "...KKLLLLLLKK...",
        "..KLLWWWWWWLLK..",
        ".KLLLLLLLLLLLLK.",
        ".KLLKKKLLLKKKLLK",
        ".KLRLLLLLLLLRLK.",
        ".KLLLLPKKPLLLLK.",
        "..KLLWWWWWWLLK..",
        "...KKLLLLLLKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................"
    ]
}
