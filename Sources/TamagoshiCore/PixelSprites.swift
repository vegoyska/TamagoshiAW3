import Foundation

/// Compact 16x16 retro pixel-art sprite definitions & RGBA palette.
/// Rendered into a single CGImage via CoreGraphics for 60 FPS on Apple Watch Series 3.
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
        case "K": return RGBAColor(12, 22, 18, 255)    // Deep outline
        case "G": return RGBAColor(62, 238, 152, 255)  // Neon Tamagoshi mint
        case "C": return RGBAColor(64, 212, 255, 255)  // Cyber cyan accent
        case "E": return RGBAColor(255, 255, 255, 255) // Eye glint / white
        case "H": return RGBAColor(175, 255, 215, 255) // Highlight
        case "R": return RGBAColor(255, 96, 144, 255)  // Blush / heart / alert
        case "Y": return RGBAColor(255, 216, 74, 255)  // Crown / gold spark
        case "B": return RGBAColor(148, 94, 48, 255)   // Poop brown
        case "P": return RGBAColor(182, 130, 255, 255) // Hibernation ghost violet
        default:  return RGBAColor(0, 0, 0, 0)         // Transparent
        }
    }

    public static func spriteGrid(for stage: PetStage, mood: PetMood, frame: Int) -> [String] {
        let f = frame % 2
        if mood == .hibernating {
            return f == 0 ? ghostFrame0 : ghostFrame1
        }
        switch stage {
        case .egg:
            return f == 0 ? eggFrame0 : eggFrame1
        case .baby:
            return f == 0 ? babyFrame0 : babyFrame1
        case .teen:
            return f == 0 ? teenFrame0 : teenFrame1
        case .master:
            return f == 0 ? masterFrame0 : masterFrame1
        }
    }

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

    // MARK: - Egg (16x16)
    private static let eggFrame0: [String] = [
        "................",
        "......KKKK......",
        "....KKHHHHKK....",
        "...KHHGGGGHHK...",
        "..KHGGGGGGGGHK..",
        "..KGGGYGGYGGGK..",
        ".KGGGGGGGGGGGGK.",
        ".KGGYGGGGGGYGGK.",
        ".KGGGGGGGGGGGGK.",
        ".KGGGGYGGYGGGGK.",
        "..KGGGGGGGGGGK..",
        "..KGGGGGGGGGGK..",
        "...KKGGGGGGKK...",
        ".....KKKKKK.....",
        "................",
        "................"
    ]

    private static let eggFrame1: [String] = [
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKHHHHHHKK...",
        "..KHHGGGGGGHHK..",
        ".KGGGGYGGYGGGGK.",
        ".KGGGGGGGGGGGGK.",
        ".KGGYGGKKGGYGGK.",
        ".KGGGGK..KGGGGK.",
        ".KGGGGGGGGGGGGK.",
        "..KGGGGGGGGGGK..",
        "...KKGGGGGGKK...",
        ".....KKKKKK.....",
        "................",
        "................",
        "................"
    ]

    // MARK: - Baby (16x16)
    private static let babyFrame0: [String] = [
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKGGGGGGKK...",
        "..KGGHHHHHHGGK..",
        ".KGGGGGGGGGGGGK.",
        ".KGGKEKGGKEKGGK.",
        ".KGGKKKGGKKKGGK.",
        ".KGRGGGGGGGGRGK.",
        ".KGGGGKKKKGGGGK.",
        "..KGGGGGGGGGGK..",
        "...KGGKKKKGGK...",
        "...KKK....KKK...",
        "................",
        "................",
        "................"
    ]

    private static let babyFrame1: [String] = [
        "................",
        ".....KKKKKK.....",
        "...KKGGGGGGKK...",
        "..KGGHHHHHHGGK..",
        ".KGGGGGGGGGGGGK.",
        ".KGGKEKGGKEKGGK.",
        ".KGGKKKGGKKKGGK.",
        ".KGRGGGGGGGGRGK.",
        ".KGGGKRRRRKGGGK.",
        "..KGGGGGGGGGGK..",
        "..KKGGKKKKGGKK..",
        "....KK....KK....",
        "................",
        "................",
        "................",
        "................"
    ]

    // MARK: - Teen (16x16)
    private static let teenFrame0: [String] = [
        "....KK....KK....",
        "...KCK....KCK...",
        "....KKGGGGKK....",
        "..KKGGHHHHGGKK..",
        ".KGGGGGGGGGGGGK.",
        ".KGGKEKGGKEKGGK.",
        ".KGGKKKGGKKKGGK.",
        ".KGRGGGGGGGGRGK.",
        ".KGGGKCCCCKGGGK.",
        "..KGGGGGGGGGGK..",
        ".KCKGGGGGGGGKCK.",
        ".KK.KGGGGGGK.KK.",
        "....KGG..GGK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let teenFrame1: [String] = [
        "...KK......KK...",
        "..KCK......KCK..",
        "....KKGGGGKK....",
        "..KKGGHHHHGGKK..",
        ".KGGGGGGGGGGGGK.",
        ".KGGKEKGGKEKGGK.",
        ".KGGKKKGGKKKGGK.",
        ".KGRGGGGGGGGRGK.",
        ".KGGGGKKKKGGGGK.",
        ".KCKGGGGGGGGKCK.",
        "..K.KGGGGGGK.K..",
        "....KGGGGGGK....",
        "...KGG....GGK...",
        "...KKK....KKK...",
        "................",
        "................"
    ]

    // MARK: - Cyber-Master 32-bit (16x16)
    private static let masterFrame0: [String] = [
        "....Y..YY..Y....",
        "....YYYYYYYY....",
        "....KKKKKKKK....",
        "..KKCCHHHHCCKK..",
        ".KCCGGGGGGGGCCK.",
        ".KCGKEKGGKEKGCK.",
        ".KCGKKKGGKKKGCK.",
        ".KCRGGGGGGGGRCK.",
        ".KCGGKYYYYKGGCK.",
        "..KCCGGGGGGCCK..",
        ".KYKCCCCCCCCKYK.",
        ".KK.KCCCCCCK.KK.",
        "....KCC..CCK....",
        "....KKK..KKK....",
        "................",
        "................"
    ]

    private static let masterFrame1: [String] = [
        "...Y...YY...Y...",
        "....YYYYYYYY....",
        "....KKKKKKKK....",
        "..KKCCHHHHCCKK..",
        ".KCCGGGGGGGGCCK.",
        ".KCGKEKGGKEKGCK.",
        ".KCGKKKGGKKKGCK.",
        ".KCRGGGGGGGGRCK.",
        ".KCGGGKKKKGGGCK.",
        ".KYKCCCCCCCCKYK.",
        "..K.KCCCCCCK.K..",
        "....KCCCCCCK....",
        "...KCC....CCK...",
        "...KKK....KKK...",
        "................",
        "................"
    ]

    // MARK: - Hibernating Ghost (16x16)
    private static let ghostFrame0: [String] = [
        "................",
        ".....KKKKKK.....",
        "...KKPPPPPPKK...",
        "..KPPPEEEEPPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPPKKKPPKKKPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPKKKKPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPPKKPPKPPK.",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................"
    ]

    private static let ghostFrame1: [String] = [
        ".....KKKKKK.....",
        "...KKPPPPPPKK...",
        "..KPPPEEEEPPPK..",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPKPPKPKPPK.",
        ".KPPKKKPPKKKPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPKKKKPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPPPPPPPPPPPK.",
        ".KPPKPPKKPPKPPK.",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................",
        "................"
    ]
}
