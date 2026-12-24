import Foundation

/// High-detail 25x25 Kawaii Bunny pixel-art sprites & pastel icon set
/// modeled directly after the pastel pink/plum Tamagotchi visualization.
/// Rendered into a single CGImage via CoreGraphics for crisp 60 FPS on Apple Watch Series 3.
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
        case "K": return RGBAColor(74, 30, 56, 255)    // Rich dark berry-plum outline
        case "W": return RGBAColor(255, 240, 246, 255) // Creamy blush-white fur
        case "S": return RGBAColor(250, 194, 218, 255) // Soft baby-pink fur shading
        case "P": return RGBAColor(255, 146, 188, 255) // Pastel rose-pink (inner ears, icons)
        case "R": return RGBAColor(255, 108, 158, 255) // Vibrant rosy cheeks / bow / heart
        case "H": return RGBAColor(255, 134, 178, 255) // Candy pastel heart pink
        case "L": return RGBAColor(255, 214, 232, 255) // Specular pink highlight
        case "D": return RGBAColor(42, 18, 36, 255)    // Glossy deep plum-black eye
        case "E": return RGBAColor(255, 255, 255, 255) // Crisp white eye sparkle
        case "Y": return RGBAColor(255, 224, 126, 255) // Soft pastel gold crown / star
        case "G": return RGBAColor(150, 230, 176, 255) // Cute mint apple leaf
        case "C": return RGBAColor(160, 232, 255, 255) // Pastel sky bubble
        case "M": return RGBAColor(214, 182, 255, 255) // Soft lavender accent
        case "B": return RGBAColor(172, 122, 92, 255)  // Cute cartoon poop brown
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
            return f == 0 ? bunnySleep0 : bunnySleep1
        }
        if stage == .egg {
            return animation == .petting || animation == .hugging
                ? eggHappy
                : (f == 0 ? eggFrame0 : eggFrame1)
        }

        switch animation {
        case .petting, .sendingHearts, .scratchLeftEar, .scratchRightEar:
            return f == 0 ? bunnyHappy0 : bunnyHappy1
        case .sneezing, .dizzy:
            return f == 0 ? bunnyBlink : bunnyKnock0
        case .hugging, .loving:
            return f == 0 ? bunnyHug0 : bunnyHug1
        case .eating:
            return f == 0 ? bunnyEat0 : bunnyEat1
        case .bathing:
            return f == 0 ? bunnyHappy0 : bunnyHappy1
        case .knocking:
            return f == 0 ? bunnyKnock0 : bunnyKnock1
        case .sleeping:
            return f == 0 ? bunnySleep0 : bunnySleep1
        case .blinking, .yawning:
            return bunnyBlink
        case .idle:
            if mood == .sleepy {
                return f == 0 ? bunnySleep0 : bunnySleep1
            }
            switch stage {
            case .egg:
                return f == 0 ? eggFrame0 : eggFrame1
            case .baby:
                return f == 0 ? bunnyIdle0 : bunnyIdle1
            case .teen:
                return f == 0 ? bunnyRibbon0 : bunnyRibbon1
            case .master:
                return f == 0 ? bunnyCrown0 : bunnyCrown1
            }
        }
    }

    // Legacy 3-argument helper for iPhone preview / tests
    public static func spriteGrid(for stage: PetStage, mood: PetMood, frame: Int) -> [String] {
        return spriteGrid(for: stage, mood: mood, animation: mood == .sleepy ? .sleeping : .idle, frame: frame)
    }

    // MARK: - 8x8 & 5x5 Floating Pastel Props (matching visualization)
    public static let heartSprite8x8: [String] = [
        "........",
        ".HH..HH.",
        "HLHHHHHH",
        "HHLHHHHH",
        ".HHHHHH.",
        "..HHHH..",
        "...HH...",
        "........"
    ]

    public static let miniHeartSprite5x5: [String] = [
        ".H.H.",
        "HLHHH",
        "HHHHH",
        ".HHH.",
        "..H.."
    ]

    public static let sparkleSprite8x8: [String] = [
        "...L....",
        "...L....",
        "..LLL...",
        "LLLELLL.",
        "..LLL...",
        "...L....",
        "...L....",
        "........"
    ]

    public static let cupcakeSprite8x8: [String] = [
        "...GG...",
        "..KGGK..",
        ".KPLLPK.",
        "KPLPPPPK",
        "KPPPPPPK",
        ".KPRRPK.",
        "..KKKK..",
        "........"
    ]

    public static let bubbleSprite8x8: [String] = [
        "..CCCC..",
        ".CEELCC.",
        "CE....CC",
        "C......C",
        "C......C",
        "CC....CC",
        ".CCCCCC.",
        "..CCCC.."
    ]

    public static let poopSprite8x8: [String] = [
        "...KK...",
        "..KBBK..",
        ".KBBBBK.",
        "KBBWBBBK",
        "KBBBBBBK",
        "KBBBBBBK",
        ".KKKKKK.",
        "........"
    ]

    // MARK: - 10x10 Bottom Bar Pastel Pixel Icons (matching visualization!)
    public static let iconHeart10x10: [String] = [
        "..........",
        ".HHH..HHH.",
        "HLLHHHHHHH",
        "HLHHHHHHHH",
        "HHHHHHHHHH",
        ".HHHHHHHH.",
        "..HHHHHH..",
        "...HHHH...",
        "....HH....",
        ".........."
    ]

    public static let iconApple10x10: [String] = [
        ".....GG...",
        "....GG....",
        "..PP..PP..",
        ".PLPPPPPP.",
        "PLPPPPPPPP",
        "PPPPPPPPPP",
        "PPPPPPPPPP",
        ".PPPPPPPP.",
        "..PP..PP..",
        ".........."
    ]

    public static let iconStar10x10: [String] = [
        "....HH....",
        "....HH....",
        "...HLLH...",
        "HHHLLLLHHH",
        ".HHHHHHHH.",
        "..HHHHHH..",
        "..HHHHHH..",
        ".HHH..HHH.",
        ".HH....HH.",
        ".........."
    ]

    public static let iconMic10x10: [String] = [
        "...HHHH...",
        "..HLLLLH..",
        "..HLHHHL..",
        "..HHHHHH..",
        "..HHHHHH..",
        ".H.HHHH.H.",
        ".H..HH..H.",
        "..HHHHHH..",
        "....HH....",
        "..HHHHHH.."
    ]

    public static let iconBubble10x10: [String] = [
        "...HHHH...",
        ".HHLLLLHH.",
        ".HL....HH.",
        "HH......HH",
        "HH......HH",
        "HH....L.HH",
        ".HH....HH.",
        ".HHHHHHHH.",
        "...HHHH...",
        ".........."
    ]

    public static let iconGear10x10: [String] = [
        "....HH....",
        ".H..HH..H.",
        ".HHHHHHHH.",
        "..HH..HH..",
        "HHH....HHH",
        "HHH....HHH",
        "..HH..HH..",
        ".HHHHHHHH.",
        ".H..HH..H.",
        "....HH...."
    ]

    // MARK: - 25x25 EXACT Kawaii Pixel Bunny (center col = 12, perfect symmetry!)
    private static let bunnyIdle0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWPPK.....KPPWK.....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        ".....KWWSSWWWWWSSWWK.....",
        "....KWKWWWWWWWWWWWKWK....",
        "....KWWKWWWSWWSWWKWWKK...",
        ".....KKWWWWWWWWWWWKKWWK..",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        "........................."
    ]

    private static let bunnyIdle1: [String] = [
        ".........................",
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        "....KWWKSSWWWWWSSKWWK....",
        "....KWWKWWWWWWWWWKWWK....",
        ".....KKWWWWWWWWWWWKKWK...",
        "......KWWWSWWWSWWWKWWWK..",
        "......KSSSSSSSSSSSKKKK...",
        "......KSSKK...KKSSK......",
        ".......KK.......KK.......",
        "........................."
    ]

    private static let bunnyBlink: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWPPK.....KPPWK.....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWWWWWWWWWWWWWWWK...",
        "..KWWWDDDWWWWWWWDDDWWWK..",
        "..KWWWWWWWWWKWWWWWWWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        ".....KWWSSWWWWWSSWWK.....",
        "....KWKWWWWWWWWWWWKWK....",
        "....KWWKWWWSWWSWWKWWKK...",
        ".....KKWWWWWWWWWWWKKWWK..",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        "........................."
    ]

    // Super sweet happy petting (^ w ^) with bouncing ears!
    private static let bunnyHappy0: [String] = [
        ".....KK...........KK.....",
        "....KWWK.........KWWK....",
        "...KWPPWK.......KWPPWK...",
        "...KWPRWK.......KWRPWK...",
        "....KWPPWK.....KWPPWK....",
        ".....KWPPK.....KPPWK.....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWKWWWDWDWWWK..",
        "..KWRRRWWWKWWWKWWWRRRWK..",
        "..KSPRRWWWWKWKWWWWRRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        "...KWWKKSSWWWWWSSKKWWK...",
        "...KWWKWWWWWWWWWWWKWWK...",
        "....KKWWWWWWWWWWWWWKK....",
        ".....KWWWWWWWWWWWWWKK....",
        ".....KSSSSSSSSSSSSSKWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        ".........................",
        "........................."
    ]

    private static let bunnyHappy1: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWKWWWDWDWWWK..",
        "..KWRRRWWWWKRRKWWWRRRWK..",
        "..KSPRRWWWWKKKKWWWRRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        "..KWWKKKSSWWWWWSSKKKWWK..",
        "..KWWKWWWWWWWWWWWWWKWWK..",
        "...KK.KWWWWWWWWWWWK.KK...",
        "......KWWWWWWWWWWWKK.....",
        "......KSSSSSSSSSSSKWWK...",
        ".....KSSK.......KSSKK....",
        "......KK.........KK......",
        ".........................",
        ".........................",
        "........................."
    ]

    // Big Hug! Arms wide open + giant rosy cheeks + floating heart!
    private static let bunnyHug0: [String] = [
        "......KK..HH.HH..KK......",
        ".....KWWKHHHHHHHKWWK.....",
        "....KWPPWKHHHHHKWPPWK....",
        "....KWPRWK.HHH.KWRPWK....",
        "....KWPPWK..H..KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWKWWWDWDWWWK..",
        "..KWRRRWWWWKRRKWWWRRRWK..",
        "..KSPRRWWWWKKKKWWWRRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        ".KKKKKSSWWWWWWWWWSSKKKKK.",
        "KWWWWKWWWWWWWWWWWWWKWWWWK",
        "KWWWSSWWWWWWWWWWWWWSSWWWK",
        ".KKKK.KWWWWWWWWWWWK.KKKK.",
        "......KWWWSWWWSWWWKWWK...",
        "......KSSSSSSSSSSSKWWK...",
        "......KSSKK...KKSSKKK....",
        ".......KK.......KK.......",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let bunnyHug1: [String] = [
        ".....KK..HHH.HHH..KK.....",
        "....KWWKHHHHHHHHHKWWK....",
        "...KWPPWKHHHHHHHKWPPWK...",
        "....KWPRWKHHHHHKWRPWK....",
        "....KWPPWK.HHH.KWPPWK....",
        ".....KWSSKK.H.KKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWKWWWDWDWWWK..",
        "..KWRRRWWWWKRRKWWWRRRWK..",
        "..KSPRRWWWWKKKKWWWRRPSK..",
        ".KKKKSSWWWWWWWWWWWSSKKKK.",
        "KWWWWKKSSWWWWWWWSSKKWWWWK",
        "KWWWSSWWWWWWWWWWWWWSSWWWK",
        ".KKKK.KWWWWWWWWWWWK.KKKK.",
        "......KWWWWWWWWWWWKK.....",
        "......KSSSSSSSSSSSKWWK...",
        ".....KSSK.......KSSKK....",
        "......KK.........KK......",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    // Knocking playfully on the screen glass (cute pink paw pads pressed forward!)
    private static let bunnyKnock0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRRWWWKWWWKWWWRRRWK..",
        "..KSPRWWWWWKRRKWWWWRPSK..",
        "...KSSWWWWWKKKKWWWWSSK...",
        "..KKKKSSWWWWWWWWWSSKKKK..",
        ".KWPPWKWWWWWWWWWWWKWPWWK.",
        ".KWWWWKWWWWWWWWWWWKWWWWK.",
        "..KKKKKWWWWWWWWWWWKKKKK..",
        "......KWWWSWWWSWWWKWWK...",
        "......KSSSSSSSSSSSKWWK...",
        "......KSSKK...KKSSKKK....",
        ".......KK.......KK.......",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let bunnyKnock1: [String] = [
        ".....KK...........KK.....",
        "....KWWK.........KWWK....",
        "...KWPPWK.......KWPPWK...",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRRWWWKWWWKWWWRRRWK..",
        "..KSPRWWWWWKRRKWWWWRPSK..",
        ".KKKKSSWWWWWWWWWWWSSKKKK.",
        "KWPPWKSSWWWWWWWWWSSKWPPWK",
        "KWWWWKWWWWWWWWWWWWWKWWWWK",
        ".KKKK.KWWWWWWWWWWWK.KKKK.",
        "......KWWWSWWWSWWWKWWK...",
        "......KSSSSSSSSSSSKWWK...",
        "......KSSKK...KKSSKKK....",
        ".......KK.......KK.......",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    // Eating happy munch with pink apple!
    private static let bunnyEat0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWWWWDWWDWWWK..",
        "..KWRRRWWWWKKKKWWWRRRWK..",
        "..KSPRWWWWKRRRRKWWWRPSK..",
        "...KSSWWWWKRRRRKWWWSSK...",
        "....KKSSWWWKKKKWWWSSKK...",
        ".....KWWSSWWGGWWSSWWK....",
        "....KWWKWWKPLPPKWWKWWK...",
        "....KWWKWWKPPPPKWWKWWKK..",
        ".....KKWWWWKKKKWWWWKKWWK.",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let bunnyEat1: [String] = [
        ".........................",
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPPWK.....KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWWDWWWWWWWWWDWWWK...",
        "..KWWWDWDWWWWWWWDWDWWWK..",
        "..KWWWDWWDWWKWWWDWDWWWK..",
        "..KWRRRWWWKWWWKWWWRRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        ".....KWWSSWWWWWSSWWK.....",
        "....KWWKWWWWWWWWWKWWK....",
        ".....KKWWWSWWWSWWWKKWWK..",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        ".........................",
        ".........................",
        "........................."
    ]

    // Peaceful Sleeping Bunny (curled cozy with floppy ears!)
    private static let bunnySleep0: [String] = [
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        ".....KKKK.......KKKK.....",
        "....KWWWWKKKKKKKWWWWK....",
        "...KWPPWWWWWWWWWWWPPWK...",
        "...KWPRWWWWWWWWWWWPRWK...",
        "..KKWPPWWWWWWWWWWWPPWKK..",
        "..KWWWWWWWWWWWWWWWWWWWK..",
        "..KWWWDWWDWWWWWDWWDWWWK..",
        "..KWWWWDDWWWWWWWDDWWWWK..",
        "..KWRRWWWWWKWKWWWWWRRWK..",
        "..KSSWWWWWWWWWWWWWWWSSK..",
        "...KKSSWWWWWWWWWWWSSKK...",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWSSWWWWWWWWWSSWWK...",
        "....KKSSSSSSSSSSSSSKK....",
        "......KKKKKKKKKKKKK......",
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let bunnySleep1: [String] = [
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        ".....KKKK.......KKKK.....",
        "....KWWWWKKKKKKKWWWWK....",
        "...KWPPWWWWWWWWWWWPPWK...",
        "...KWPRWWWWWWWWWWWPRWK...",
        "..KKWPPWWWWWWWWWWWPPWKK..",
        "..KWWWWWWWWWWWWWWWWWWWK..",
        "..KWWWDWWDWWWWWDWWDWWWK..",
        "..KWWWWDDWWWWWWWDDWWWWK..",
        "..KWRRWWWWWKWKWWWWWRRWK..",
        "..KSSWWWWWWWWWWWWWWWSSK..",
        "...KKSSWWWWWWWWWWWSSKK...",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWSSWWWWWWWWWSSWWK...",
        "....KKSSSSSSSSSSSSSKK....",
        "......KKKKKKKKKKKKK......",
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    // Teen Evolution: Exact Kawaii Bunny + Cute Pink Bow Ribbon!
    private static let bunnyRibbon0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        "....KWPRWK.RRR.KWRPWK....",
        "....KWPPWKRRRRRKWPPWK....",
        ".....KWPPK.RRR.KPPWK.....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        ".....KWWSSWWWWWSSWWK.....",
        "....KWKWWWWWWWWWWWKWK....",
        "....KWWKWWWSWWSWWKWWKK...",
        ".....KKWWWWWWWWWWWKKWWK..",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        "........................."
    ]

    private static let bunnyRibbon1: [String] = [
        ".........................",
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.RRR.KWRPWK....",
        "....KWPRWKRRRRRKWRPWK....",
        "....KWPPWK.RRR.KWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        "....KWWKSSWWWWWSSKWWK....",
        "....KWWKWWWWWWWWWKWWK....",
        ".....KKWWWWWWWWWWWKKWK...",
        "......KWWWSWWWSWWWKWWWK..",
        "......KSSSSSSSSSSSKKKK...",
        "......KSSKK...KKSSK......",
        ".......KK.......KK.......",
        "........................."
    ]

    // Master Evolution: Exact Kawaii Bunny + Tiny Golden Princess Crown!
    private static let bunnyCrown0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWKY.Y.YKWPRWK....",
        "....KWPRWKYYYYYKWRPWK....",
        "....KWPPWKYRYRYKWPPWK....",
        ".....KWPPKYYYYYKPPWK.....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        ".....KWWSSWWWWWSSWWK.....",
        "....KWKWWWWWWWWWWWKWK....",
        "....KWWKWWWSWWSWWKWWKK...",
        ".....KKWWWWWWWWWWWKKWWK..",
        "......KSSSSSSSSSSSKWWWK..",
        "......KSSKK...KKSSKKKK...",
        ".......KK.......KK.......",
        "........................."
    ]

    private static let bunnyCrown1: [String] = [
        ".........................",
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWKY.Y.YKWPRWK....",
        "....KWPRWKYYYYYKWRPWK....",
        "....KWPPWKYRYRYKWPPWK....",
        ".....KWSSKKKKKKKSSWK.....",
        "....KWWWWWWWWWWWWWWWK....",
        "...KWWWWWWWWWWWWWWWWWK...",
        "...KWWDDDWWWWWWWDDDWWK...",
        "..KWWWDEDWWWWWWWDEDWWWK..",
        "..KWWWDDDWWWKWWWDDDWWWK..",
        "..KWRRWWWWKWWWKWWWWRRWK..",
        "..KSPRWWWWWKWKWWWWWRPSK..",
        "...KSSWWWWWWWWWWWWWSSK...",
        "....KKSSWWWWWWWWWSSKK....",
        "....KWWKSSWWWWWSSKWWK....",
        "....KWWKWWWWWWWWWKWWK....",
        ".....KKWWWWWWWWWWWKKWK...",
        "......KWWWSWWWSWWWKWWWK..",
        "......KSSSSSSSSSSSKKKK...",
        "......KSSKK...KKSSK......",
        ".......KK.......KK.......",
        "........................."
    ]

    // Cute Pastel Egg with Bunny Ears peeking out
    private static let eggFrame0: [String] = [
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        ".....KWPPK.....KPPWK.....",
        "......KKKKKKKKKKKKK......",
        ".....KLLLLLLLLLLLLLK.....",
        "....KLLWWWWWWWWWWWLLK....",
        "...KLLWWWWWWWWWWWWWLLK...",
        "...KLWWWHHWWWWWWHHWWLK...",
        "..KLLWWHHHHWWWWHHHHWLLK..",
        "..KLLWWWHHWWWWWWHHWWLLK..",
        "..KLLWWWWWWWWWWWWWWWLLK..",
        "..KSSWWWWWWWPPWWWWWWWSSK.",
        "..KSSWWWWWPPPPPPWWWWWSSK.",
        "..KSSWWWPPPPPPPPPPWWWSSK.",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "....KSSPPPPPPPPPPPPSSK...",
        ".....KKSSPPPPPPPPSSKK....",
        ".......KKKKKKKKKKKK......",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let eggFrame1: [String] = [
        ".........................",
        "......KK.........KK......",
        ".....KWWK.......KWWK.....",
        "....KWPPWK.....KWPPWK....",
        "....KWPRWK.....KWRPWK....",
        ".....KWPPKKKKKKKPPWK.....",
        ".....KLLLLLLLLLLLLLK.....",
        "....KLLWWWWWWWWWWWLLK....",
        "...KLLWWWWWWWWWWWWWLLK...",
        "...KLWWWHHWWWWWWHHWWLK...",
        "..KLLWWHHHHWWWWHHHHWLLK..",
        "..KLLWWWHHWWWWWWHHWWLLK..",
        "..KLLWWWWWWWWWWWWWWWLLK..",
        "..KSSWWWWWWWPPWWWWWWWSSK.",
        "..KSSWWWWWPPPPPPWWWWWSSK.",
        "..KSSWWWPPPPPPPPPPWWWSSK.",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "....KSSPPPPPPPPPPPPSSK...",
        ".....KKSSPPPPPPPPSSKK....",
        ".......KKKKKKKKKKKK......",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]

    private static let eggHappy: [String] = [
        ".....KK..HH.HH..KK.......",
        "....KWWKHHHHHHHKWWK......",
        "...KWPPWKHHHHHKWPPWK.....",
        "....KWPRWKHHHKWRPWK......",
        ".....KWPPKKKKKPPWK.......",
        ".....KLLLLLLLLLLLLLK.....",
        "....KLLWWWWWWWWWWWLLK....",
        "...KLLWWWWWWWWWWWWWLLK...",
        "...KLWWWHHWWWWWWHHWWLK...",
        "..KLLWWHHHHWWWWHHHHWLLK..",
        "..KLLWWWHHWWWWWWHHWWLLK..",
        "..KLLWWWWWWWWWWWWWWWLLK..",
        "..KSSWWWWWWWPPWWWWWWWSSK.",
        "..KSSWWWWWPPPPPPWWWWWSSK.",
        "..KSSWWWPPPPPPPPPPWWWSSK.",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "...KSSPPPPPPPPPPPPPPSSK..",
        "....KSSPPPPPPPPPPPPSSK...",
        ".....KKSSPPPPPPPPSSKK....",
        ".......KKKKKKKKKKKK......",
        ".........................",
        ".........................",
        ".........................",
        ".........................",
        "........................."
    ]
}
