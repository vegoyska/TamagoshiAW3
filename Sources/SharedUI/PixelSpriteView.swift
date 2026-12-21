import SwiftUI
import CoreGraphics
import Foundation

/// High-performance 16x16 / 25x25 CoreGraphics bitmap renderer for Apple Watch Series 3.
/// Renders the entire sprite into a single CGImage node with nearest-neighbor scaling.
public enum PixelArtRenderer {
    public static func makeCGImage(from grid: [String]) -> CGImage? {
        let height = grid.count
        guard height > 0, let firstRow = grid.first else { return nil }
        let width = firstRow.count
        guard width > 0 else { return nil }

        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            let row = Array(grid[y])
            for x in 0..<min(width, row.count) {
                let color = PixelSprites.paletteColor(for: row[x])
                let offset = (y * width + x) * 4
                pixels[offset] = color.r
                pixels[offset + 1] = color.g
                pixels[offset + 2] = color.b
                pixels[offset + 3] = color.a
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        let bytesPerRow = width * 4

        return pixels.withUnsafeMutableBytes { ptr -> CGImage? in
            guard let baseAddress = ptr.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo.rawValue
                  ) else {
                return nil
            }
            return ctx.makeImage()
        }
    }
}

public struct PixelSpriteView: View {
    public let grid: [String]
    public let size: CGFloat

    public init(grid: [String], size: CGFloat = 76) {
        self.grid = grid
        self.size = size
    }

    public var body: some View {
        if let cgImage = PixelArtRenderer.makeCGImage(from: grid) {
            Image(decorative: cgImage, scale: 1.0)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Rectangle()
                .fill(Color.pink.opacity(0.3))
                .frame(width: size, height: size)
        }
    }
}

// ==============================================================================
// MARK: - Smooth HD Anti-Aliased CoreGraphics Kawaii Bunny & Icon Renderer
// Renders crisp 2x Retina CGImages once per state and caches them in RAM so
// Apple Watch Series 3 (armv7k) maintains effortless 60 FPS with studio quality!
// ==============================================================================

public enum KawaiiIconKind: String, Hashable {
    case heart
    case apple
    case star
    case book
    case mic
    case bubble
    case gear
    case poop
    case miniHeart
    case flower
    case butterfly
    case cupcake
    case spoon
    case balloonPink
    case balloonBlue
    case balloonGold
    case balloonMint
}

public enum KawaiiArtworkRenderer {
    private static let lock = NSLock()
    private static var bunnyCache: [String: CGImage] = [:]
    private static var iconCache: [String: CGImage] = [:]
    private static let rgbSpace = CGColorSpaceCreateDeviceRGB()

    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        let comps: [CGFloat] = [r / 255.0, g / 255.0, b / 255.0, a]
        return CGColor(colorSpace: rgbSpace, components: comps)!
    }

    private static let colOutline   = rgba(74, 30, 56, 1.0)
    private static let colFur       = rgba(255, 242, 247, 1.0)
    private static let colShade     = rgba(250, 206, 224, 1.0)
    private static let colEarPink   = rgba(255, 148, 190, 1.0)
    private static let colEarDeep   = rgba(255, 118, 168, 1.0)
    private static let colBlush     = rgba(255, 134, 178, 0.76)
    private static let colEyeDark   = rgba(46, 18, 38, 1.0)
    private static let colEyeGlow   = rgba(196, 108, 166, 0.78)
    private static let colWhite     = rgba(255, 255, 255, 1.0)
    private static let colHeartPink = rgba(255, 138, 184, 1.0)
    private static let colHeartLite = rgba(255, 210, 230, 1.0)
    private static let colNosePink  = rgba(255, 120, 168, 1.0)
    private static let colMouthPink = rgba(255, 116, 162, 1.0)
    private static let colLeafMint  = rgba(144, 232, 174, 1.0)
    private static let colGold      = rgba(255, 222, 118, 1.0)
    private static let colBubbleFil = rgba(255, 148, 190, 0.36)
    private static let colPlumBg    = rgba(54, 26, 46, 1.0)
    private static let colPoop      = rgba(176, 126, 96, 1.0)
    // Pastel Turtle palette (harmonizes with Bunny & plum OLED!)
    private static let colTurtleSkin  = rgba(182, 244, 206, 1.0)
    private static let colTurtleShade = rgba(134, 220, 176, 1.0)
    private static let colShellMain   = rgba(112, 208, 166, 1.0)
    private static let colShellSpot   = rgba(224, 202, 255, 1.0)
    private static let colShellRim    = rgba(255, 234, 174, 1.0)
    private static let colBellyCream  = rgba(255, 244, 208, 1.0)
    // Cute Kitty (Kicia) palette
    private static let colKittyFur    = rgba(255, 250, 252, 1.0)
    private static let colKittyShade  = rgba(246, 218, 232, 1.0)
    private static let colSweater     = rgba(255, 152, 198, 1.0)
    private static let colSweaterShd  = rgba(242, 114, 170, 1.0)
    private static let colWhisker     = rgba(242, 206, 224, 1.0)
    // Vibrant Pastel Rainbow Icon Palette (distinct colors for 6-year-old!)
    private static let colIconHeart     = rgba(255, 86, 134, 1.0)
    private static let colIconHeartHi   = rgba(255, 194, 214, 1.0)
    private static let colIconApple     = rgba(255, 76, 94, 1.0)
    private static let colIconAppleHi   = rgba(255, 178, 186, 1.0)
    private static let colIconLeaf      = rgba(92, 224, 126, 1.0)
    private static let colIconStem      = rgba(154, 102, 68, 1.0)
    private static let colIconStar      = rgba(255, 212, 68, 1.0)
    private static let colIconStarHi    = rgba(255, 246, 186, 1.0)
    private static let colIconMic       = rgba(180, 130, 255, 1.0)
    private static let colIconMicHi     = rgba(230, 208, 255, 1.0)
    private static let colIconBubble    = rgba(108, 224, 255, 1.0)
    private static let colIconBubbleFil = rgba(108, 224, 255, 0.34)
    private static let colIconBook      = rgba(84, 224, 186, 1.0)
    private static let colIconBookPage  = rgba(255, 248, 232, 1.0)
    private static let colIconGear      = rgba(158, 194, 214, 1.0)
    // Trace-E (Spider-Man spider-bot) 3D glossy palette
    private static let colTraceRed      = rgba(224, 24, 36, 1.0)
    private static let colTraceDarkRed  = rgba(148, 12, 22, 1.0)
    private static let colTraceNavy     = rgba(30, 50, 142, 1.0)
    private static let colTraceJet      = rgba(20, 22, 28, 1.0)
    private static let colTraceLens     = rgba(246, 250, 255, 1.0)
    private static let colTraceCyanGlow = rgba(130, 228, 255, 0.92)

    private static func makeCanvas(pxSize: Int) -> CGContext? {
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let ctx = CGContext(
            data: nil,
            width: pxSize,
            height: pxSize,
            bitsPerComponent: 8,
            bytesPerRow: pxSize * 4,
            space: rgbSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return nil
        }
        // Smooth HD anti-aliased 3D vinyl/plush rendering!
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.interpolationQuality = .high
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        // Flip Y so (0, 0) is top-left and logical coordinates are 0...100
        ctx.translateBy(x: 0, y: CGFloat(pxSize))
        ctx.scaleBy(x: CGFloat(pxSize) / 100.0, y: -CGFloat(pxSize) / 100.0)
        return ctx
    }

    /// Automatic 3D spherical volumetric lighting (off-center top-left key light + smooth form shadow + soft specular sheen)!
    private static func fill3DEllipseGradient(_ ctx: CGContext, rect: CGRect, baseColor: CGColor) {
        let comps = baseColor.components ?? [1.0, 0.9, 0.95, 1.0]
        let r = comps.count >= 3 ? comps[0] : 1.0
        let g = comps.count >= 3 ? comps[1] : 0.9
        let b = comps.count >= 3 ? comps[2] : 0.95
        let a = comps.last ?? 1.0

        // If translucent (blush, eye sheen, cast shadow), render soft radial airbrush falloff!
        if a < 0.92 {
            let c0 = CGColor(colorSpace: rgbSpace, components: [r, g, b, a])!
            let c1 = CGColor(colorSpace: rgbSpace, components: [r, g, b, 0.0])!
            if let grad = CGGradient(colorsSpace: rgbSpace, colors: [c0, c1] as CFArray, locations: [0.0, 1.0]) {
                ctx.saveGState()
                ctx.addEllipse(in: rect)
                ctx.clip()
                let cx = rect.midX
                let cy = rect.midY
                let rx = max(0.5, rect.width * 0.5)
                let ry = max(0.5, rect.height * 0.5)
                ctx.translateBy(x: cx, y: cy)
                ctx.scaleBy(x: rx, y: ry)
                ctx.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1.0, options: [.drawsAfterEndLocation])
                ctx.restoreGState()
                return
            }
        }

        // Solid body/head/limb: compute 3D lit crown, mid-tone, and warm deep 3D shadow
        let lum = 0.299 * r + 0.587 * g + 0.114 * b
        if lum < 0.22 {
            // Very dark element (pupil) -> keep crisp deep glossy fill
            ctx.setFillColor(baseColor)
            ctx.fillEllipse(in: rect)
            return
        }

        let hi = CGColor(
            colorSpace: rgbSpace,
            components: [min(1.0, r + (1.0 - r) * 0.55), min(1.0, g + (1.0 - g) * 0.55), min(1.0, b + (1.0 - b) * 0.55), a]
        )!
        let mid = baseColor
        let shd = CGColor(
            colorSpace: rgbSpace,
            components: [max(0.0, r * 0.76), max(0.0, g * 0.70), max(0.0, b * 0.78), a]
        )!
        let rim = CGColor(
            colorSpace: rgbSpace,
            components: [min(1.0, r * 0.88 + 0.08), min(1.0, g * 0.82 + 0.05), min(1.0, b * 0.90 + 0.09), a]
        )!

        let locs: [CGFloat] = [0.0, 0.36, 0.82, 1.0]
        guard let grad = CGGradient(colorsSpace: rgbSpace, colors: [hi, mid, shd, rim] as CFArray, locations: locs) else {
            ctx.setFillColor(baseColor)
            ctx.fillEllipse(in: rect)
            return
        }

        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        let cx = rect.midX
        let cy = rect.midY
        let rx = max(0.5, rect.width * 0.5)
        let ry = max(0.5, rect.height * 0.5)
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: rx, y: ry)
        // Top-left 3D studio key light (-0.34, -0.36) -> spherical volume shading!
        ctx.drawRadialGradient(
            grad,
            startCenter: CGPoint(x: -0.34, y: -0.36),
            startRadius: 0.04,
            endCenter: CGPoint(x: 0.06, y: 0.10),
            endRadius: 1.18,
            options: [.drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private static func drawEllipse(
        _ ctx: CGContext,
        cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat,
        fill: CGColor? = nil, stroke: CGColor? = nil, lineWidth: CGFloat = 0
    ) {
        let rect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2.0, height: ry * 2.0)
        if let f = fill {
            if rx >= 3.2 && ry >= 2.2 {
                fill3DEllipseGradient(ctx, rect: rect, baseColor: f)
            } else {
                ctx.setFillColor(f)
                ctx.fillEllipse(in: rect)
            }
        }
        if let s = stroke, lineWidth > 0 {
            ctx.setStrokeColor(s)
            ctx.setLineWidth(lineWidth * 0.72)
            ctx.strokeEllipse(in: rect)
        }
    }

    private static func drawRotatedEllipse(
        _ ctx: CGContext,
        cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat, angleDeg: CGFloat,
        fill: CGColor? = nil, stroke: CGColor? = nil, lineWidth: CGFloat = 0
    ) {
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: angleDeg * CGFloat.pi / 180.0)
        drawEllipse(ctx, cx: 0, cy: 0, rx: rx, ry: ry, fill: fill, stroke: stroke, lineWidth: lineWidth)
        ctx.restoreGState()
    }

    private static func drawHeart(
        _ ctx: CGContext,
        cx: CGFloat, cy: CGFloat, radius: CGFloat,
        fill: CGColor, stroke: CGColor? = nil, lineWidth: CGFloat = 0, shine: Bool = true
    ) {
        let path = CGMutablePath()
        let steps = 48
        let rD = Double(radius)
        let cxD = Double(cx)
        let cyD = Double(cy)
        for i in 0...steps {
            let t = 2.0 * Double.pi * Double(i) / Double(steps)
            let s = sin(t)
            let hx = 16.0 * s * s * s
            let hy = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
            let pt = CGPoint(x: CGFloat(cxD + hx * rD / 17.0), y: CGFloat(cyD + hy * rD / 17.0))
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        if let st = stroke, lineWidth > 0 {
            ctx.addPath(path)
            ctx.setStrokeColor(st)
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
        if shine {
            drawEllipse(ctx, cx: cx - radius * 0.34, cy: cy - radius * 0.22,
                        rx: radius * 0.20, ry: radius * 0.14, fill: colHeartLite)
        }
    }

    private static func drawArc(
        _ ctx: CGContext,
        cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat,
        startDeg: CGFloat, endDeg: CGFloat,
        stroke: CGColor, lineWidth: CGFloat
    ) {
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: 1.0, y: ry / max(0.01, rx))
        ctx.addArc(
            center: .zero,
            radius: rx,
            startAngle: startDeg * CGFloat.pi / 180.0,
            endAngle: endDeg * CGFloat.pi / 180.0,
            clockwise: false
        )
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawWMouth(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, openHappy: Bool) {
        if openHappy {
            drawEllipse(ctx, cx: cx, cy: cy + 2.8, rx: 4.4, ry: 3.8, fill: colMouthPink, stroke: colOutline, lineWidth: 2.0)
            drawEllipse(ctx, cx: cx, cy: cy + 4.3, rx: 2.5, ry: 1.5, fill: colHeartLite)
        }
        // Left & right cute 'w' smile arcs (sweeping downward through +90 deg)
        drawArc(ctx, cx: cx - 2.9, cy: cy + 0.6, rx: 3.0, ry: 2.4, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.1)
        drawArc(ctx, cx: cx + 2.9, cy: cy + 0.6, rx: 3.0, ry: 2.4, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.1)
    }

    /// Cute scrunched '> <' eyes for the sneeze animation!
    private static func drawSneezeEyes(_ ctx: CGContext, leftX: CGFloat, rightX: CGFloat, cy: CGFloat) {
        ctx.setStrokeColor(colOutline)
        ctx.setLineWidth(2.6)
        // Left '>' eye
        ctx.move(to: CGPoint(x: leftX - 4.2, y: cy - 3.6))
        ctx.addLine(to: CGPoint(x: leftX + 3.2, y: cy))
        ctx.addLine(to: CGPoint(x: leftX - 4.2, y: cy + 3.6))
        // Right '<' eye
        ctx.move(to: CGPoint(x: rightX + 4.2, y: cy - 3.6))
        ctx.addLine(to: CGPoint(x: rightX - 3.2, y: cy))
        ctx.addLine(to: CGPoint(x: rightX + 4.2, y: cy + 3.6))
        ctx.strokePath()
    }

    /// Cute swirling dizzy '@ @' eyes when shaken!
    private static func drawDizzyEyes(_ ctx: CGContext, leftX: CGFloat, rightX: CGFloat, cy: CGFloat, frame: Int) {
        let shift: CGFloat = (frame == 0) ? 0.0 : 18.0
        for ex in [leftX, rightX] {
            drawEllipse(ctx, cx: ex, cy: cy, rx: 5.8, ry: 5.8, fill: colWhite, stroke: colOutline, lineWidth: 2.1)
            drawArc(ctx, cx: ex, cy: cy, rx: 3.3, ry: 3.3, startDeg: shift, endDeg: 250.0 + shift, stroke: colOutline, lineWidth: 1.9)
            drawEllipse(ctx, cx: ex, cy: cy, rx: 1.4, ry: 1.4, fill: colOutline)
        }
    }

    public static func bunnyImage(
        species: PetSpecies = .bunny,
        stage: PetStage,
        mood: PetMood,
        animation: PetVisualAnimation,
        frame: Int,
        gazeDir: Int = 0,
        isTalkingOpen: Bool = false
    ) -> CGImage? {
        let f = frame % 2
        let clampedGaze = max(-1, min(1, gazeDir))
        let talkFlag = isTalkingOpen ? 1 : 0
        let key = "\(species.rawValue)_\(stage.rawValue)_\(mood.rawValue)_\(animation.rawValue)_\(f)_g\(clampedGaze)_t\(talkFlag)"

        lock.lock()
        if let cached = bunnyCache[key] {
            lock.unlock()
            return cached
        }
        // Bound RAM strictly below ~2.8 MB on 32-bit Apple Watch Series 3
        if bunnyCache.count > 26 {
            bunnyCache.removeAll(keepingCapacity: true)
        }
        lock.unlock()

        // Smooth HD 160x160 3D volumetric vinyl-toy canvas (cached in RAM for effortless 60 FPS!)
        guard let ctx = makeCanvas(pxSize: 160) else { return nil }

        // Soft 3D ambient occlusion ground contact shadow beneath the character!
        drawEllipse(ctx, cx: 50.0, cy: 90.5, rx: 24.0, ry: 5.5, fill: rgba(18, 6, 16, 0.55))

        let isSleep = (animation == .sleeping || mood == .sleepy || mood == .hibernating)
        let isScratchLeft = (animation == .scratchLeftEar)
        let isScratchRight = (animation == .scratchRightEar)
        let isSneeze = (animation == .sneezing)
        let isDizzy = (animation == .dizzy)
        let isHappy = (animation == .petting || animation == .sendingHearts || animation == .bathing || isScratchLeft || isScratchRight)
        let isHug = (animation == .hugging)
        let isKnock = (animation == .knocking)
        let isEat = (animation == .eating)
        let isBlink = (animation == .blinking)
        let gazeShiftX: CGFloat = CGFloat(clampedGaze) * 2.3

        if stage == .egg && !isSleep {
            drawEgg(ctx, happy: isHappy || isHug, frame: f)
        } else if species == .tracee {
            if isSleep {
                drawSleepingTraceE(ctx, frame: f)
            } else {
                drawTraceE(
                    ctx,
                    stage: stage,
                    isHappy: isHappy,
                    isHug: isHug,
                    isKnock: isKnock,
                    isEat: isEat,
                    isBlink: isBlink,
                    isSneeze: isSneeze,
                    isDizzy: isDizzy,
                    tiltDeg: isDizzy ? (f == 0 ? -9.0 : 9.0) : (isScratchLeft ? -7.0 : (isScratchRight ? 7.0 : 0.0)),
                    gazeShiftX: gazeShiftX,
                    isTalkingOpen: isTalkingOpen,
                    frame: f
                )
            }
        } else if species == .kitty {
            if isSleep {
                drawSleepingKitty(ctx, frame: f)
            } else {
                drawKitty(
                    ctx,
                    stage: stage,
                    isHappy: isHappy,
                    isHug: isHug,
                    isKnock: isKnock,
                    isEat: isEat,
                    isBlink: isBlink,
                    isSneeze: isSneeze,
                    isDizzy: isDizzy,
                    tiltDeg: isDizzy ? (f == 0 ? -9.0 : 9.0) : (isScratchLeft ? -7.0 : (isScratchRight ? 7.0 : 0.0)),
                    gazeShiftX: gazeShiftX,
                    isTalkingOpen: isTalkingOpen,
                    frame: f
                )
            }
        } else if species == .turtle {
            if isSleep {
                drawSleepingTurtle(ctx, frame: f)
            } else {
                drawTurtle(
                    ctx,
                    stage: stage,
                    isHappy: isHappy,
                    isHug: isHug,
                    isKnock: isKnock,
                    isEat: isEat,
                    isBlink: isBlink,
                    isSneeze: isSneeze,
                    isDizzy: isDizzy,
                    tiltDeg: isDizzy ? (f == 0 ? -9.0 : 9.0) : (isScratchLeft ? -7.0 : (isScratchRight ? 7.0 : 0.0)),
                    gazeShiftX: gazeShiftX,
                    isTalkingOpen: isTalkingOpen,
                    frame: f
                )
            }
        } else if isSleep {
            drawSleepingBunny(ctx, frame: f)
        } else {
            // Subtle frame-1 living ear/body motion + joyful ear-scratch tilt or sneeze/dizzy motion
            let frameEarDelta: CGFloat = (f == 1) ? 3.5 : 0.0
            let frameBodyShiftY: CGFloat = isSneeze ? (f == 0 ? -2.0 : 2.5) : ((f == 1) ? 1.2 : 0.0)
            let tiltDeg: CGFloat = isDizzy ? (f == 0 ? -9.0 : 9.0) : (isScratchLeft ? -7.0 : (isScratchRight ? 7.0 : 0.0))
            ctx.saveGState()
            if tiltDeg != 0.0 {
                ctx.translateBy(x: 50, y: 58)
                ctx.rotate(by: tiltDeg * CGFloat.pi / 180.0)
                ctx.translateBy(x: -50, y: -58)
            }
            ctx.translateBy(x: 0, y: frameBodyShiftY)

            // 1. Fluffy round pom-pom tail (lower-right behind torso)
            drawEllipse(ctx, cx: 71.5, cy: 79.5, rx: 7.2, ry: 6.8, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            drawEllipse(ctx, cx: 72.0, cy: 81.2, rx: 4.8, ry: 3.8, fill: colShade)

            // 2. Tall cute upright bunny ears
            let earTilt: CGFloat = (isHappy || isHug ? 14.0 : 8.0) + frameEarDelta
            drawRotatedEllipse(ctx, cx: 35.0, cy: 22.0, rx: 8.8, ry: 18.0, angleDeg: -earTilt, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            drawRotatedEllipse(ctx, cx: 35.2, cy: 23.0, rx: 4.6, ry: 11.8, angleDeg: -earTilt, fill: colEarPink)
            drawRotatedEllipse(ctx, cx: 35.4, cy: 24.5, rx: 2.6, ry: 7.2, angleDeg: -earTilt, fill: colEarDeep)

            drawRotatedEllipse(ctx, cx: 65.0, cy: 22.0, rx: 8.8, ry: 18.0, angleDeg: earTilt, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            drawRotatedEllipse(ctx, cx: 64.8, cy: 23.0, rx: 4.6, ry: 11.8, angleDeg: earTilt, fill: colEarPink)
            drawRotatedEllipse(ctx, cx: 64.6, cy: 24.5, rx: 2.6, ry: 7.2, angleDeg: earTilt, fill: colEarDeep)

            // 3. Little stubby feet
            drawEllipse(ctx, cx: 40.0, cy: 87.5, rx: 6.8, ry: 5.2, fill: colShade, stroke: colOutline, lineWidth: 2.8)
            drawEllipse(ctx, cx: 60.0, cy: 87.5, rx: 6.8, ry: 5.2, fill: colShade, stroke: colOutline, lineWidth: 2.8)

            // 4. Chubby chibi torso with soft pink tummy shading
            drawEllipse(ctx, cx: 50.0, cy: 75.5, rx: 20.0, ry: 14.5, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            drawEllipse(ctx, cx: 50.0, cy: 82.0, rx: 15.5, ry: 6.0, fill: colShade)

            // 5. Cute little arms
            if isHug {
                drawRotatedEllipse(ctx, cx: 21.0, cy: 70.0, rx: 10.5, ry: 5.8, angleDeg: -14, fill: colFur, stroke: colOutline, lineWidth: 2.8)
                drawRotatedEllipse(ctx, cx: 79.0, cy: 70.0, rx: 10.5, ry: 5.8, angleDeg: 14, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            } else if isHappy {
                let wave: CGFloat = (f == 0) ? 28.0 : 14.0
                drawRotatedEllipse(ctx, cx: 26.5, cy: 69.0, rx: 8.2, ry: 5.2, angleDeg: wave, fill: colFur, stroke: colOutline, lineWidth: 2.8)
                drawRotatedEllipse(ctx, cx: 73.5, cy: 69.0, rx: 8.2, ry: 5.2, angleDeg: -wave, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            } else if isKnock {
                let lift: CGFloat = (f == 0) ? -2.0 : 2.0
                drawEllipse(ctx, cx: 26.0, cy: 72.0 + lift, rx: 7.5, ry: 6.8, fill: colFur, stroke: colOutline, lineWidth: 2.8)
                drawEllipse(ctx, cx: 26.0, cy: 73.0 + lift, rx: 3.6, ry: 2.8, fill: colEarPink)
                drawEllipse(ctx, cx: 74.0, cy: 72.0 - lift, rx: 7.5, ry: 6.8, fill: colFur, stroke: colOutline, lineWidth: 2.8)
                drawEllipse(ctx, cx: 74.0, cy: 73.0 - lift, rx: 3.6, ry: 2.8, fill: colEarPink)
            } else {
                drawRotatedEllipse(ctx, cx: 30.5, cy: 75.0, rx: 6.8, ry: 4.8, angleDeg: -32, fill: colFur, stroke: colOutline, lineWidth: 2.8)
                drawRotatedEllipse(ctx, cx: 69.5, cy: 75.0, rx: 6.8, ry: 4.8, angleDeg: 32, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            }

            // 6. Plump wide chibi head + soft pastel chin glow
            drawEllipse(ctx, cx: 50.0, cy: 50.0, rx: 27.5, ry: 22.0, fill: colFur, stroke: colOutline, lineWidth: 2.8)
            drawEllipse(ctx, cx: 50.0, cy: 64.5, rx: 19.5, ry: 5.2, fill: colShade)

            // 7. Eyes!
            if isDizzy {
                drawDizzyEyes(ctx, leftX: 36.5, rightX: 63.5, cy: 50.0, frame: f)
            } else if isSneeze {
                drawSneezeEyes(ctx, leftX: 36.5, rightX: 63.5, cy: 50.5)
            } else if isHappy || isHug || isEat {
                // Joyful curved '^ ^' arches
                drawArc(ctx, cx: 36.0, cy: 51.0, rx: 5.8, ry: 5.0, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
                drawArc(ctx, cx: 64.0, cy: 51.0, rx: 5.8, ry: 5.0, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
            } else if isBlink {
                // Gentle blinking curves
                drawArc(ctx, cx: 36.5, cy: 50.0, rx: 5.6, ry: 2.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
                drawArc(ctx, cx: 63.5, cy: 50.0, rx: 5.6, ry: 2.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
            } else {
                // Huge glossy 3D kawaii anime eyes with live gaze tracking!
                for baseEx in [CGFloat(36.5), CGFloat(63.5)] {
                    let ex = baseEx + gazeShiftX
                    drawEllipse(ctx, cx: ex, cy: 50.0, rx: 6.0, ry: 7.0, fill: colEyeDark)
                    drawEllipse(ctx, cx: ex, cy: 53.6, rx: 3.8, ry: 2.1, fill: colEyeGlow)
                    drawEllipse(ctx, cx: ex - 2.1, cy: 47.0, rx: 2.2, ry: 2.4, fill: colWhite)
                    drawEllipse(ctx, cx: ex + 2.2, cy: 52.8, rx: 1.0, ry: 1.0, fill: colWhite)
                }
            }

            // 8. Velvety rosy oval cheeks
            let blushRX: CGFloat = (isHappy || isHug || isSneeze) ? 6.0 : 5.0
            drawEllipse(ctx, cx: 27.2, cy: 57.8, rx: blushRX, ry: 3.1, fill: colBlush)
            drawEllipse(ctx, cx: 72.8, cy: 57.8, rx: blushRX, ry: 3.1, fill: colBlush)

            // 9. Cute pink button nose + curved 'w' smile (with live lip-sync!)
            drawEllipse(ctx, cx: 50.0, cy: isSneeze ? 53.6 : 54.8, rx: isSneeze ? 2.4 : 1.9, ry: isSneeze ? 1.7 : 1.3, fill: colNosePink)
            if isSneeze {
                drawEllipse(ctx, cx: 50.0, cy: 59.5, rx: 3.6, ry: 4.0, fill: colMouthPink, stroke: colOutline, lineWidth: 2.0)
            } else {
                drawWMouth(ctx, cx: 50.0, cy: 57.0, openHappy: (isHug || isEat || isKnock || isTalkingOpen))
            }

            // 10. Active animation prop (heart on hug, apple on eat)
            if isHug {
                drawHeart(ctx, cx: 50.0, cy: 15.5 - (f == 1 ? 2.0 : 0.0), radius: 8.5, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
            } else if isEat {
                drawEllipse(ctx, cx: 50.0, cy: 79.0, rx: 7.5, ry: 6.8, fill: colHeartPink, stroke: colOutline, lineWidth: 2.2)
                drawEllipse(ctx, cx: 47.2, cy: 76.5, rx: 2.0, ry: 1.4, fill: colHeartLite)
                drawRotatedEllipse(ctx, cx: 52.0, cy: 71.2, rx: 3.5, ry: 1.8, angleDeg: -28, fill: colLeafMint, stroke: colOutline, lineWidth: 1.4)
            }

            // 11. Evolution accessories (Teen: pink bow; Master: golden princess crown)
            if stage == .teen {
                drawRotatedEllipse(ctx, cx: 45.0, cy: 29.0, rx: 5.0, ry: 3.4, angleDeg: -18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
                drawRotatedEllipse(ctx, cx: 55.0, cy: 29.0, rx: 5.0, ry: 3.4, angleDeg: 18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
                drawEllipse(ctx, cx: 50.0, cy: 29.5, rx: 2.8, ry: 2.8, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
            } else if stage == .master {
                let crown = CGMutablePath()
                crown.move(to: CGPoint(x: 41, y: 31))
                crown.addLine(to: CGPoint(x: 43, y: 20))
                crown.addLine(to: CGPoint(x: 47, y: 26))
                crown.addLine(to: CGPoint(x: 50, y: 18))
                crown.addLine(to: CGPoint(x: 53, y: 26))
                crown.addLine(to: CGPoint(x: 57, y: 20))
                crown.addLine(to: CGPoint(x: 59, y: 31))
                crown.closeSubpath()
                ctx.addPath(crown)
                ctx.setFillColor(colGold)
                ctx.fillPath()
                ctx.addPath(crown)
                ctx.setStrokeColor(colOutline)
                ctx.setLineWidth(1.8)
                ctx.strokePath()
                drawEllipse(ctx, cx: 50.0, cy: 27.5, rx: 2.0, ry: 2.0, fill: colNosePink)
            }

            ctx.restoreGState()
        }

        guard let img = ctx.makeImage() else { return nil }
        lock.lock()
        bunnyCache[key] = img
        lock.unlock()
        return img
    }

    private static func drawSleepingBunny(_ ctx: CGContext, frame: Int) {
        let breath: CGFloat = (frame == 1) ? 1.5 : 0.0
        ctx.saveGState()
        ctx.translateBy(x: 0, y: breath)
        // Floppy relaxed ears
        drawRotatedEllipse(ctx, cx: 24.0, cy: 48.0, rx: 12.0, ry: 7.2, angleDeg: -22, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawRotatedEllipse(ctx, cx: 23.5, cy: 48.5, rx: 7.2, ry: 3.8, angleDeg: -22, fill: colEarPink)
        drawRotatedEllipse(ctx, cx: 76.0, cy: 48.0, rx: 12.0, ry: 7.2, angleDeg: 22, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawRotatedEllipse(ctx, cx: 76.5, cy: 48.5, rx: 7.2, ry: 3.8, angleDeg: 22, fill: colEarPink)
        // Curled cozy body pillow
        drawEllipse(ctx, cx: 50.0, cy: 68.0, rx: 29.0, ry: 18.0, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawEllipse(ctx, cx: 50.0, cy: 76.0, rx: 23.0, ry: 7.5, fill: colShade)
        // Tucked round head
        drawEllipse(ctx, cx: 50.0, cy: 56.0, rx: 25.5, ry: 20.5, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawEllipse(ctx, cx: 50.0, cy: 68.5, rx: 19.0, ry: 5.5, fill: colShade)
        // Peaceful closed 'u u' eyes
        drawArc(ctx, cx: 37.5, cy: 56.5, rx: 5.2, ry: 3.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.4)
        drawArc(ctx, cx: 62.5, cy: 56.5, rx: 5.2, ry: 3.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.4)
        // Soft blush, nose & gentle smile
        drawEllipse(ctx, cx: 29.5, cy: 62.0, rx: 4.8, ry: 2.7, fill: colBlush)
        drawEllipse(ctx, cx: 70.5, cy: 62.0, rx: 4.8, ry: 2.7, fill: colBlush)
        drawEllipse(ctx, cx: 50.0, cy: 59.5, rx: 1.8, ry: 1.2, fill: colNosePink)
        drawWMouth(ctx, cx: 50.0, cy: 61.5, openHappy: false)
        ctx.restoreGState()
    }

    private static func drawTurtle(
        _ ctx: CGContext,
        stage: PetStage,
        isHappy: Bool,
        isHug: Bool,
        isKnock: Bool,
        isEat: Bool,
        isBlink: Bool,
        isSneeze: Bool,
        isDizzy: Bool,
        tiltDeg: CGFloat,
        gazeShiftX: CGFloat,
        isTalkingOpen: Bool,
        frame: Int
    ) {
        let shiftY: CGFloat = isSneeze ? (frame == 0 ? -2.0 : 2.5) : ((frame == 1) ? 1.2 : 0.0)
        ctx.saveGState()
        if tiltDeg != 0.0 {
            ctx.translateBy(x: 50, y: 58)
            ctx.rotate(by: tiltDeg * CGFloat.pi / 180.0)
            ctx.translateBy(x: -50, y: -58)
        }
        ctx.translateBy(x: 0, y: shiftY)

        // 1. Cute tiny mint tail peeking lower-right
        drawRotatedEllipse(ctx, cx: 73.0, cy: 81.0, rx: 6.0, ry: 3.5, angleDeg: -18, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)

        // 2. Pastel rounded shell peeking behind shoulders & sides
        drawEllipse(ctx, cx: 50.0, cy: 64.0, rx: 27.5, ry: 21.0, fill: colShellMain, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 32.0, cy: 57.0, rx: 6.5, ry: 6.5, fill: colShellSpot, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 68.0, cy: 57.0, rx: 6.5, ry: 6.5, fill: colShellSpot, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 50.0, cy: 72.0, rx: 25.5, ry: 15.0, fill: colShellRim, stroke: colOutline, lineWidth: 2.6)

        // 3. Stubby mint feet
        drawEllipse(ctx, cx: 38.0, cy: 86.5, rx: 7.2, ry: 5.2, fill: colTurtleShade, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 62.0, cy: 86.5, rx: 7.2, ry: 5.2, fill: colTurtleShade, stroke: colOutline, lineWidth: 2.6)

        // 4. Warm creamy-yellow chubby tummy (plastron)
        drawEllipse(ctx, cx: 50.0, cy: 74.0, rx: 18.5, ry: 13.5, fill: colBellyCream, stroke: colOutline, lineWidth: 2.6)
        ctx.setStrokeColor(colShellRim)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 36, y: 74))
        ctx.addLine(to: CGPoint(x: 64, y: 74))
        ctx.move(to: CGPoint(x: 50, y: 64))
        ctx.addLine(to: CGPoint(x: 50, y: 85))
        ctx.strokePath()

        // 5. Cute mint flippers
        if isHug {
            drawRotatedEllipse(ctx, cx: 20.0, cy: 69.0, rx: 10.5, ry: 5.8, angleDeg: -14, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 80.0, cy: 69.0, rx: 10.5, ry: 5.8, angleDeg: 14, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
        } else if isHappy {
            let wave: CGFloat = (frame == 0) ? 30.0 : 14.0
            drawRotatedEllipse(ctx, cx: 25.0, cy: 67.0, rx: 8.8, ry: 5.4, angleDeg: wave, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 75.0, cy: 67.0, rx: 8.8, ry: 5.4, angleDeg: -wave, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
        } else if isKnock {
            let lift: CGFloat = (frame == 0) ? -2.0 : 2.0
            drawEllipse(ctx, cx: 25.0, cy: 70.0 + lift, rx: 7.6, ry: 6.6, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
            drawEllipse(ctx, cx: 25.0, cy: 71.0 + lift, rx: 3.4, ry: 2.6, fill: colEarPink)
            drawEllipse(ctx, cx: 75.0, cy: 70.0 - lift, rx: 7.6, ry: 6.6, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
            drawEllipse(ctx, cx: 75.0, cy: 71.0 - lift, rx: 3.4, ry: 2.6, fill: colEarPink)
        } else {
            let wiggle: CGFloat = (frame == 1) ? 6.0 : 0.0
            drawRotatedEllipse(ctx, cx: 27.5, cy: 73.0, rx: 7.8, ry: 5.0, angleDeg: -28 - wiggle, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 72.5, cy: 73.0, rx: 7.8, ry: 5.0, angleDeg: 28 + wiggle, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
        }

        // 6. Round chibi mint turtle head + forehead shine
        drawEllipse(ctx, cx: 50.0, cy: 44.0, rx: 25.5, ry: 20.5, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 57.5, rx: 18.0, ry: 4.8, fill: colTurtleShade)
        drawEllipse(ctx, cx: 42.0, cy: 31.5, rx: 4.5, ry: 2.4, fill: colWhite)

        // 7. Glossy kawaii anime eyes
        if isDizzy {
            drawDizzyEyes(ctx, leftX: 37.5, rightX: 62.5, cy: 44.5, frame: frame)
        } else if isSneeze {
            drawSneezeEyes(ctx, leftX: 37.5, rightX: 62.5, cy: 45.0)
        } else if isHappy || isHug || isEat {
            drawArc(ctx, cx: 37.0, cy: 45.0, rx: 5.4, ry: 4.5, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
            drawArc(ctx, cx: 63.0, cy: 45.0, rx: 5.4, ry: 4.5, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
        } else if isBlink {
            drawArc(ctx, cx: 37.5, cy: 44.5, rx: 5.2, ry: 2.6, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
            drawArc(ctx, cx: 62.5, cy: 44.5, rx: 5.2, ry: 2.6, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
        } else {
            for baseEx in [CGFloat(37.5), CGFloat(62.5)] {
                let ex = baseEx + gazeShiftX
                drawEllipse(ctx, cx: ex, cy: 44.5, rx: 5.6, ry: 6.5, fill: colEyeDark)
                drawEllipse(ctx, cx: ex, cy: 48.0, rx: 3.4, ry: 2.0, fill: colEyeGlow)
                drawEllipse(ctx, cx: ex - 2.0, cy: 41.6, rx: 2.0, ry: 2.1, fill: colWhite)
                drawEllipse(ctx, cx: ex + 2.0, cy: 47.2, rx: 1.0, ry: 1.0, fill: colWhite)
            }
        }

        // 8. Rosy cheeks & cute 'w' turtle smile (with live lip-sync!)
        let blushRX: CGFloat = (isHappy || isHug || isSneeze) ? 5.6 : 4.6
        drawEllipse(ctx, cx: 28.5, cy: 51.5, rx: blushRX, ry: 2.9, fill: colBlush)
        drawEllipse(ctx, cx: 71.5, cy: 51.5, rx: blushRX, ry: 2.9, fill: colBlush)
        if isSneeze {
            drawEllipse(ctx, cx: 50.0, cy: 53.0, rx: 3.5, ry: 3.8, fill: colMouthPink, stroke: colOutline, lineWidth: 2.0)
        } else {
            drawWMouth(ctx, cx: 50.0, cy: 50.8, openHappy: (isHug || isEat || isKnock || isTalkingOpen))
        }

        // 9. Active prop (heart on hug, apple on eat)
        if isHug {
            drawHeart(ctx, cx: 50.0, cy: 15.0 - (frame == 1 ? 2.0 : 0.0), radius: 8.2, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
        } else if isEat {
            drawEllipse(ctx, cx: 50.0, cy: 77.0, rx: 7.2, ry: 6.5, fill: colHeartPink, stroke: colOutline, lineWidth: 2.2)
            drawEllipse(ctx, cx: 47.2, cy: 74.5, rx: 2.0, ry: 1.5, fill: colHeartLite)
            drawRotatedEllipse(ctx, cx: 52.0, cy: 69.2, rx: 3.5, ry: 1.8, angleDeg: -28, fill: colLeafMint, stroke: colOutline, lineWidth: 1.4)
        }

        // 10. Evolution accessories on top of turtle head!
        if stage == .teen {
            drawRotatedEllipse(ctx, cx: 45.0, cy: 23.0, rx: 5.0, ry: 3.4, angleDeg: -18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
            drawRotatedEllipse(ctx, cx: 55.0, cy: 23.0, rx: 5.0, ry: 3.4, angleDeg: 18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
            drawEllipse(ctx, cx: 50.0, cy: 23.5, rx: 2.8, ry: 2.8, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
        } else if stage == .master {
            let crown = CGMutablePath()
            crown.move(to: CGPoint(x: 41, y: 25))
            crown.addLine(to: CGPoint(x: 43, y: 14))
            crown.addLine(to: CGPoint(x: 47, y: 20))
            crown.addLine(to: CGPoint(x: 50, y: 12))
            crown.addLine(to: CGPoint(x: 53, y: 20))
            crown.addLine(to: CGPoint(x: 57, y: 14))
            crown.addLine(to: CGPoint(x: 59, y: 25))
            crown.closeSubpath()
            ctx.addPath(crown)
            ctx.setFillColor(colGold)
            ctx.fillPath()
            ctx.addPath(crown)
            ctx.setStrokeColor(colOutline)
            ctx.setLineWidth(1.8)
            ctx.strokePath()
            drawEllipse(ctx, cx: 50.0, cy: 21.5, rx: 2.0, ry: 2.0, fill: colNosePink)
        }

        ctx.restoreGState()
    }

    private static func drawSleepingTurtle(_ ctx: CGContext, frame: Int) {
        let breath: CGFloat = (frame == 1) ? 1.4 : 0.0
        ctx.saveGState()
        ctx.translateBy(x: 0, y: breath)
        // Cozy pastel dome shell
        drawEllipse(ctx, cx: 50.0, cy: 58.0, rx: 30.0, ry: 22.0, fill: colShellMain, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 48.0, rx: 9.0, ry: 6.5, fill: colShellSpot, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 34.0, cy: 57.0, rx: 7.5, ry: 6.0, fill: colShellSpot, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 66.0, cy: 57.0, rx: 7.5, ry: 6.0, fill: colShellSpot, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 50.0, cy: 72.0, rx: 31.0, ry: 7.5, fill: colShellRim, stroke: colOutline, lineWidth: 2.6)
        // Cozy mint head peeking out of shell!
        drawEllipse(ctx, cx: 50.0, cy: 66.0, rx: 17.0, ry: 13.0, fill: colTurtleSkin, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 73.0, rx: 12.0, ry: 3.8, fill: colTurtleShade)
        drawArc(ctx, cx: 41.5, cy: 65.0, rx: 4.0, ry: 2.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.3)
        drawArc(ctx, cx: 58.5, cy: 65.0, rx: 4.0, ry: 2.8, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.3)
        drawEllipse(ctx, cx: 36.5, cy: 69.5, rx: 3.8, ry: 2.2, fill: colBlush)
        drawEllipse(ctx, cx: 63.5, cy: 69.5, rx: 3.8, ry: 2.2, fill: colBlush)
        drawWMouth(ctx, cx: 50.0, cy: 69.0, openHappy: false)
        ctx.restoreGState()
    }

    private static func drawPoly(
        _ ctx: CGContext,
        points: [(CGFloat, CGFloat)],
        fill: CGColor,
        stroke: CGColor? = nil,
        lineWidth: CGFloat = 0
    ) {
        guard let first = points.first else { return }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: first.0, y: first.1))
        for pt in points.dropFirst() {
            path.addLine(to: CGPoint(x: pt.0, y: pt.1))
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        if let st = stroke, lineWidth > 0 {
            ctx.addPath(path)
            ctx.setStrokeColor(st)
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
    }

    private static func drawKittyWhiskers(_ ctx: CGContext, cy: CGFloat) {
        ctx.setStrokeColor(colWhisker)
        ctx.setLineWidth(2.0)
        // Left & right cute light whiskers (crisp against dark plum!)
        ctx.move(to: CGPoint(x: 15, y: cy - 3.0))
        ctx.addLine(to: CGPoint(x: 24, y: cy - 1.5))
        ctx.move(to: CGPoint(x: 15, y: cy + 3.0))
        ctx.addLine(to: CGPoint(x: 24, y: cy + 1.5))
        ctx.move(to: CGPoint(x: 85, y: cy - 3.0))
        ctx.addLine(to: CGPoint(x: 76, y: cy - 1.5))
        ctx.move(to: CGPoint(x: 85, y: cy + 3.0))
        ctx.addLine(to: CGPoint(x: 76, y: cy + 1.5))
        ctx.strokePath()
    }

    private static func drawKitty(
        _ ctx: CGContext,
        stage: PetStage,
        isHappy: Bool,
        isHug: Bool,
        isKnock: Bool,
        isEat: Bool,
        isBlink: Bool,
        isSneeze: Bool,
        isDizzy: Bool,
        tiltDeg: CGFloat,
        gazeShiftX: CGFloat,
        isTalkingOpen: Bool,
        frame: Int
    ) {
        let shiftY: CGFloat = isSneeze ? (frame == 0 ? -2.0 : 2.5) : ((frame == 1) ? 1.2 : 0.0)
        let tailSwish: CGFloat = (frame == 1) ? -8.0 : 0.0
        ctx.saveGState()
        if tiltDeg != 0.0 {
            ctx.translateBy(x: 50, y: 58)
            ctx.rotate(by: tiltDeg * CGFloat.pi / 180.0)
            ctx.translateBy(x: -50, y: -58)
        }
        ctx.translateBy(x: 0, y: shiftY)

        // 1. Continuous curved white kitty tail swishing on right
        drawRotatedEllipse(ctx, cx: 71.0, cy: 76.0, rx: 12.0, ry: 5.2, angleDeg: -34 + tailSwish, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)

        // 2. Cute triangular cat ears with pastel pink inner triangles
        drawPoly(ctx, points: [(23, 44), (25, 17), (43, 30)], fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawPoly(ctx, points: [(27, 38), (28, 24), (38, 31)], fill: colEarPink)
        drawPoly(ctx, points: [(77, 44), (75, 17), (57, 30)], fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawPoly(ctx, points: [(73, 38), (72, 24), (62, 31)], fill: colEarPink)

        // 3. Little white kitty feet
        drawEllipse(ctx, cx: 40.0, cy: 87.0, rx: 6.4, ry: 4.8, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 60.0, cy: 87.0, rx: 6.4, ry: 4.8, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)

        // 4. Pastel pink sweater/dress torso + white collar + tiny gold heart
        drawEllipse(ctx, cx: 50.0, cy: 74.5, rx: 19.5, ry: 14.5, fill: colSweater, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 81.5, rx: 15.5, ry: 5.8, fill: colSweaterShd)
        drawEllipse(ctx, cx: 43.5, cy: 65.5, rx: 5.5, ry: 3.0, fill: colKittyFur, stroke: colOutline, lineWidth: 1.8)
        drawEllipse(ctx, cx: 56.5, cy: 65.5, rx: 5.5, ry: 3.0, fill: colKittyFur, stroke: colOutline, lineWidth: 1.8)
        drawHeart(ctx, cx: 50.0, cy: 75.0, radius: 4.8, fill: colGold, shine: false)

        // 5. Little white kitty paws
        if isHug {
            drawRotatedEllipse(ctx, cx: 22.0, cy: 69.0, rx: 9.5, ry: 5.2, angleDeg: -14, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 78.0, cy: 69.0, rx: 9.5, ry: 5.2, angleDeg: 14, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        } else if isHappy {
            let wave: CGFloat = (frame == 0) ? 28.0 : 14.0
            drawRotatedEllipse(ctx, cx: 27.0, cy: 68.0, rx: 7.8, ry: 4.8, angleDeg: wave, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 73.0, cy: 68.0, rx: 7.8, ry: 4.8, angleDeg: -wave, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        } else if isKnock {
            let lift: CGFloat = (frame == 0) ? -2.0 : 2.0
            drawEllipse(ctx, cx: 26.5, cy: 71.0 + lift, rx: 7.2, ry: 6.4, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
            drawEllipse(ctx, cx: 26.5, cy: 72.0 + lift, rx: 3.4, ry: 2.6, fill: colEarPink)
            drawEllipse(ctx, cx: 73.5, cy: 71.0 - lift, rx: 7.2, ry: 6.4, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
            drawEllipse(ctx, cx: 73.5, cy: 72.0 - lift, rx: 3.4, ry: 2.6, fill: colEarPink)
        } else {
            drawRotatedEllipse(ctx, cx: 30.0, cy: 74.0, rx: 6.5, ry: 4.5, angleDeg: -32, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
            drawRotatedEllipse(ctx, cx: 70.0, cy: 74.0, rx: 6.5, ry: 4.5, angleDeg: 32, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        }

        // 6. Plump snowy-white kitty head + blush chin shade + whiskers
        drawKittyWhiskers(ctx, cy: 50.0)
        drawEllipse(ctx, cx: 50.0, cy: 46.0, rx: 27.0, ry: 21.0, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 60.0, rx: 19.0, ry: 4.8, fill: colKittyShade)

        // 7. Glossy kawaii anime eyes
        if isDizzy {
            drawDizzyEyes(ctx, leftX: 36.8, rightX: 63.2, cy: 46.0, frame: frame)
        } else if isSneeze {
            drawSneezeEyes(ctx, leftX: 36.8, rightX: 63.2, cy: 46.5)
        } else if isHappy || isHug || isEat {
            drawArc(ctx, cx: 36.5, cy: 46.5, rx: 5.6, ry: 4.6, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
            drawArc(ctx, cx: 63.5, cy: 46.5, rx: 5.6, ry: 4.6, startDeg: 195, endDeg: 345, stroke: colOutline, lineWidth: 2.6)
        } else if isBlink {
            drawArc(ctx, cx: 36.8, cy: 46.0, rx: 5.4, ry: 2.6, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
            drawArc(ctx, cx: 63.2, cy: 46.0, rx: 5.4, ry: 2.6, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.5)
        } else {
            for baseEx in [CGFloat(36.8), CGFloat(63.2)] {
                let ex = baseEx + gazeShiftX
                drawEllipse(ctx, cx: ex, cy: 46.0, rx: 5.8, ry: 6.6, fill: colEyeDark)
                drawEllipse(ctx, cx: ex, cy: 49.5, rx: 3.5, ry: 2.0, fill: colEyeGlow)
                drawEllipse(ctx, cx: ex - 2.0, cy: 43.0, rx: 2.1, ry: 2.2, fill: colWhite)
                drawEllipse(ctx, cx: ex + 2.0, cy: 48.8, rx: 1.1, ry: 1.1, fill: colWhite)
            }
        }

        // 8. Rosy cheeks + coral nose + cute 'w' kitty smile (with live lip-sync!)
        let blushRX: CGFloat = (isHappy || isHug || isSneeze) ? 5.8 : 4.8
        drawEllipse(ctx, cx: 27.5, cy: 54.0, rx: blushRX, ry: 2.9, fill: colBlush)
        drawEllipse(ctx, cx: 72.5, cy: 54.0, rx: blushRX, ry: 2.9, fill: colBlush)
        drawEllipse(ctx, cx: 50.0, cy: isSneeze ? 49.8 : 51.0, rx: isSneeze ? 2.4 : 1.9, ry: isSneeze ? 1.7 : 1.3, fill: colNosePink)
        if isSneeze {
            drawEllipse(ctx, cx: 50.0, cy: 55.6, rx: 3.6, ry: 4.0, fill: colMouthPink, stroke: colOutline, lineWidth: 2.0)
        } else {
            drawWMouth(ctx, cx: 50.0, cy: 53.2, openHappy: (isHug || isEat || isKnock || isTalkingOpen))
        }

        // 9. Active prop (heart on hug, apple on eat)
        if isHug {
            drawHeart(ctx, cx: 50.0, cy: 14.0 - (frame == 1 ? 2.0 : 0.0), radius: 8.2, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
        } else if isEat {
            drawEllipse(ctx, cx: 50.0, cy: 77.0, rx: 7.2, ry: 6.5, fill: colHeartPink, stroke: colOutline, lineWidth: 2.2)
            drawEllipse(ctx, cx: 47.2, cy: 74.5, rx: 2.0, ry: 1.5, fill: colHeartLite)
            drawRotatedEllipse(ctx, cx: 52.0, cy: 69.2, rx: 3.5, ry: 1.8, angleDeg: -28, fill: colLeafMint, stroke: colOutline, lineWidth: 1.4)
        }

        // 10. Evolution accessories (Teen: pink bow; Master: tiny gold crown)
        if stage == .teen {
            drawRotatedEllipse(ctx, cx: 45.0, cy: 25.0, rx: 5.0, ry: 3.4, angleDeg: -18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
            drawRotatedEllipse(ctx, cx: 55.0, cy: 25.0, rx: 5.0, ry: 3.4, angleDeg: 18, fill: colNosePink, stroke: colOutline, lineWidth: 1.8)
            drawEllipse(ctx, cx: 50.0, cy: 25.5, rx: 2.8, ry: 2.8, fill: colHeartPink, stroke: colOutline, lineWidth: 1.8)
        } else if stage == .master {
            drawPoly(
                ctx,
                points: [(41, 27), (43, 16), (47, 22), (50, 14), (53, 22), (57, 16), (59, 27)],
                fill: colGold,
                stroke: colOutline,
                lineWidth: 1.8
            )
            drawEllipse(ctx, cx: 50.0, cy: 23.5, rx: 2.0, ry: 2.0, fill: colNosePink)
        }

        ctx.restoreGState()
    }

    private static func drawSleepingKitty(_ ctx: CGContext, frame: Int) {
        let breath: CGFloat = (frame == 1) ? 1.4 : 0.0
        ctx.saveGState()
        ctx.translateBy(x: 0, y: breath)
        // Ears
        drawPoly(ctx, points: [(25, 48), (28, 28), (43, 39)], fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawPoly(ctx, points: [(29, 43), (30, 33), (38, 39)], fill: colEarPink)
        drawPoly(ctx, points: [(75, 48), (72, 28), (57, 39)], fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawPoly(ctx, points: [(71, 43), (70, 33), (62, 39)], fill: colEarPink)
        // Cozy pink sweater body loaf + wrapped white tail
        drawEllipse(ctx, cx: 50.0, cy: 68.0, rx: 28.0, ry: 16.0, fill: colSweater, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 74.0, rx: 22.0, ry: 6.5, fill: colSweaterShd)
        drawRotatedEllipse(ctx, cx: 69.0, cy: 75.0, rx: 11.0, ry: 5.2, angleDeg: -16, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        // Round kitty head resting on paws + light whiskers
        drawKittyWhiskers(ctx, cy: 58.0)
        drawEllipse(ctx, cx: 50.0, cy: 54.0, rx: 24.5, ry: 19.5, fill: colKittyFur, stroke: colOutline, lineWidth: 2.6)
        drawEllipse(ctx, cx: 50.0, cy: 66.0, rx: 18.0, ry: 5.0, fill: colKittyShade)
        drawArc(ctx, cx: 38.0, cy: 54.0, rx: 5.0, ry: 3.2, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.4)
        drawArc(ctx, cx: 62.0, cy: 54.0, rx: 5.0, ry: 3.2, startDeg: 15, endDeg: 165, stroke: colOutline, lineWidth: 2.4)
        drawEllipse(ctx, cx: 30.0, cy: 60.0, rx: 4.6, ry: 2.5, fill: colBlush)
        drawEllipse(ctx, cx: 70.0, cy: 60.0, rx: 4.6, ry: 2.5, fill: colBlush)
        drawEllipse(ctx, cx: 50.0, cy: 57.5, rx: 1.8, ry: 1.2, fill: colNosePink)
        drawWMouth(ctx, cx: 50.0, cy: 59.6, openHappy: false)
        ctx.restoreGState()
    }

    // MARK: - 3D Volumetric Trace-E (Spider-Man Spider-Bot) Renderer

    /// Draws one of Trace-E's 8 sculpted 3D red leg-armor pods with navy-blue strut, black upper joint oval, and navy boot tip!
    private static func drawTraceELegPod(
        _ ctx: CGContext,
        anchorX: CGFloat,
        anchorY: CGFloat,
        cx: CGFloat,
        cy: CGFloat,
        rx: CGFloat,
        ry: CGFloat,
        angleDeg: CGFloat
    ) {
        // 1. Navy-blue articulated inner mechanical strut
        ctx.setStrokeColor(colTraceNavy)
        ctx.setLineWidth(4.2)
        ctx.move(to: CGPoint(x: anchorX, y: anchorY))
        ctx.addLine(to: CGPoint(x: (anchorX + cx) * 0.5, y: anchorY - 3.5))
        ctx.addLine(to: CGPoint(x: cx, y: cy - ry * 0.25))
        ctx.strokePath()

        // 2. Glossy 3D red leg pod + clipped Spider-Man navy-blue lower boot tip!
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: angleDeg * CGFloat.pi / 180.0)

        let podRect = CGRect(x: -rx, y: -ry, width: rx * 2.0, height: ry * 2.0)
        fill3DEllipseGradient(ctx, rect: podRect, baseColor: colTraceRed)

        // Clip to pod ellipse and fill lower 34% with Spider-Man navy-blue boot tip
        ctx.saveGState()
        ctx.addEllipse(in: podRect)
        ctx.clip()
        ctx.setFillColor(colTraceNavy)
        ctx.fill(CGRect(x: -rx - 2.0, y: ry * 0.30, width: rx * 2.0 + 4.0, height: ry * 0.80))
        ctx.restoreGState()

        // Subtle dark outline
        ctx.setStrokeColor(colTraceJet)
        ctx.setLineWidth(1.4)
        ctx.strokeEllipse(in: podRect)

        // Distinctive black oval sensor/joint cap near the top of the red pod + specular glint
        drawEllipse(ctx, cx: 0, cy: -ry * 0.42, rx: rx * 0.42, ry: ry * 0.22, fill: colTraceJet)
        drawEllipse(ctx, cx: -rx * 0.28, cy: -ry * 0.12, rx: rx * 0.16, ry: ry * 0.22, fill: rgba(255, 255, 255, 0.42))

        ctx.restoreGState()
    }

    private static func drawTraceE(
        _ ctx: CGContext,
        stage: PetStage,
        isHappy: Bool,
        isHug: Bool,
        isKnock: Bool,
        isEat: Bool,
        isBlink: Bool,
        isSneeze: Bool,
        isDizzy: Bool,
        tiltDeg: CGFloat,
        gazeShiftX: CGFloat,
        isTalkingOpen: Bool,
        frame: Int
    ) {
        let stepBob: CGFloat = isSneeze ? (frame == 0 ? -2.2 : 2.8) : ((frame == 1) ? 1.4 : 0.0)
        let legStep: CGFloat = (frame == 1) ? 2.2 : -1.5
        ctx.saveGState()
        if tiltDeg != 0.0 {
            ctx.translateBy(x: 50, y: 56)
            ctx.rotate(by: tiltDeg * CGFloat.pi / 180.0)
            ctx.translateBy(x: -50, y: -56)
        }
        ctx.translateBy(x: 0, y: stepBob)

        // 1. Back 4 Spider-Bot Legs (2 far-left, 2 far-right fanning outward like the toy!)
        drawTraceELegPod(ctx, anchorX: 28, anchorY: 56, cx: 11.5, cy: 61.0 - legStep * 0.5, rx: 5.2, ry: 13.5, angleDeg: 24)
        drawTraceELegPod(ctx, anchorX: 30, anchorY: 54, cx: 18.5, cy: 52.0 + legStep * 0.4, rx: 5.4, ry: 13.0, angleDeg: 14)
        drawTraceELegPod(ctx, anchorX: 72, anchorY: 56, cx: 88.5, cy: 61.0 + legStep * 0.5, rx: 5.2, ry: 13.5, angleDeg: -24)
        drawTraceELegPod(ctx, anchorX: 70, anchorY: 54, cx: 81.5, cy: 52.0 - legStep * 0.4, rx: 5.4, ry: 13.0, angleDeg: -14)

        // 2. Cylindrical red lower chassis / undercarriage beneath the dome
        drawEllipse(ctx, cx: 50.0, cy: 66.5, rx: 20.5, ry: 9.5, fill: colTraceDarkRed, stroke: colTraceJet, lineWidth: 2.0)

        // 3. Glossy 3D Crimson Spider-Bot Head Dome!
        drawEllipse(ctx, cx: 50.0, cy: 48.5, rx: 25.0, ry: 18.8, fill: colTraceRed, stroke: colTraceJet, lineWidth: 2.2)

        // Top crown speaker/vent grille slots (exact Trace-E dome detail!)
        ctx.setStrokeColor(colTraceDarkRed)
        ctx.setLineWidth(1.6)
        for vy in [CGFloat(33.2), CGFloat(35.4), CGFloat(37.6)] {
            let halfW: CGFloat = (vy == 35.4) ? 8.5 : 6.5
            ctx.move(to: CGPoint(x: 50.0 - halfW, y: vy))
            ctx.addLine(to: CGPoint(x: 50.0 + halfW, y: vy))
        }
        ctx.strokePath()

        // Glossy 3D white specular highlight on upper-left red dome
        drawRotatedEllipse(ctx, cx: 38.0, cy: 36.5, rx: 6.5, ry: 2.6, angleDeg: -18, fill: rgba(255, 255, 255, 0.48))

        // 4. Iconic Huge Spider-Man Lenses (black mask rim + glowing white 3D lenses!)
        let gx = gazeShiftX * 0.75
        if isDizzy {
            drawDizzyEyes(ctx, leftX: 37.5, rightX: 62.5, cy: 50.5, frame: frame)
        } else if isSneeze {
            drawSneezeEyes(ctx, leftX: 37.5, rightX: 62.5, cy: 50.5)
        } else if isHappy || isHug || isEat {
            // Joyful upward-curving Spider-Man '^ ^' crescent lenses!
            for (ex, ang) in [(CGFloat(37.0), CGFloat(-12.0)), (CGFloat(63.0), CGFloat(12.0))] {
                drawRotatedEllipse(ctx, cx: ex, cy: 50.5, rx: 8.6, ry: 6.2, angleDeg: ang, fill: colTraceJet)
                drawRotatedEllipse(ctx, cx: ex, cy: 50.0, rx: 6.0, ry: 3.6, angleDeg: ang, fill: colTraceLens)
                drawRotatedEllipse(ctx, cx: ex, cy: 53.5, rx: 6.8, ry: 3.6, angleDeg: ang, fill: colTraceRed)
            }
        } else if isBlink {
            drawRotatedEllipse(ctx, cx: 37.0, cy: 51.0, rx: 8.2, ry: 2.6, angleDeg: -10, fill: colTraceJet)
            drawRotatedEllipse(ctx, cx: 63.0, cy: 51.0, rx: 8.2, ry: 2.6, angleDeg: 10, fill: colTraceJet)
        } else {
            // Full iconic tilted Spider-Man lenses (matching photo!)
            drawRotatedEllipse(ctx, cx: 36.8 + gx, cy: 50.5, rx: 8.8, ry: 10.6, angleDeg: -16, fill: colTraceJet)
            drawRotatedEllipse(ctx, cx: 37.0 + gx, cy: 50.6, rx: 6.2, ry: 7.9, angleDeg: -16, fill: colTraceLens)
            drawEllipse(ctx, cx: 35.0 + gx, cy: 46.8, rx: 2.0, ry: 2.4, fill: colWhite)

            drawRotatedEllipse(ctx, cx: 63.2 + gx, cy: 50.5, rx: 8.8, ry: 10.6, angleDeg: 16, fill: colTraceJet)
            drawRotatedEllipse(ctx, cx: 63.0 + gx, cy: 50.6, rx: 6.2, ry: 7.9, angleDeg: 16, fill: colTraceLens)
            drawEllipse(ctx, cx: 61.2 + gx, cy: 46.8, rx: 2.0, ry: 2.4, fill: colWhite)
        }

        // Cute glowing cyan-white LED spider-bot voice/eat indicator when speaking or eating!
        if isTalkingOpen || isEat || isSneeze {
            drawEllipse(ctx, cx: 50.0, cy: 61.5, rx: 4.5, ry: 2.6, fill: colTraceCyanGlow, stroke: colTraceJet, lineWidth: 1.2)
        }

        // 5. Front 4 Foreground Spider-Bot Legs (wave excitedly on hug/happy/knock!)
        let frontLift: CGFloat = (isHug || isHappy) ? -7.0 : (isKnock ? (frame == 0 ? -5.0 : 2.0) : 0.0)
        let frontTilt: CGFloat = (isHug || isHappy) ? 28.0 : 14.0
        drawTraceELegPod(ctx, anchorX: 33, anchorY: 62, cx: 22.5, cy: 70.5 + legStep * 0.6, rx: 5.8, ry: 14.8, angleDeg: 16)
        drawTraceELegPod(ctx, anchorX: 40, anchorY: 64, cx: 34.5, cy: 73.5 + frontLift - legStep * 0.5, rx: 6.0, ry: 15.2, angleDeg: frontTilt)
        drawTraceELegPod(ctx, anchorX: 67, anchorY: 62, cx: 77.5, cy: 70.5 - legStep * 0.6, rx: 5.8, ry: 14.8, angleDeg: -16)
        drawTraceELegPod(ctx, anchorX: 60, anchorY: 64, cx: 65.5, cy: 73.5 + frontLift + legStep * 0.5, rx: 6.0, ry: 15.2, angleDeg: -frontTilt)

        // 6. Active hug heart or Master golden crown
        if isHug {
            drawHeart(ctx, cx: 50.0, cy: 17.0 - (frame == 1 ? 2.0 : 0.0), radius: 8.2, fill: colHeartPink, stroke: colTraceJet, lineWidth: 1.8)
        }
        if stage == .master {
            drawPoly(
                ctx,
                points: [(42, 30), (44, 20), (47, 25), (50, 18), (53, 25), (56, 20), (58, 30)],
                fill: colGold,
                stroke: colTraceJet,
                lineWidth: 1.6
            )
        }

        ctx.restoreGState()
    }

    private static func drawSleepingTraceE(_ ctx: CGContext, frame: Int) {
        let breath: CGFloat = (frame == 1) ? 1.4 : 0.0
        ctx.saveGState()
        ctx.translateBy(x: 0, y: breath)
        // Tucked cozy resting spider-bot legs folded low beside dome
        drawTraceELegPod(ctx, anchorX: 30, anchorY: 65, cx: 16.0, cy: 70.0, rx: 5.2, ry: 11.0, angleDeg: 42)
        drawTraceELegPod(ctx, anchorX: 70, anchorY: 65, cx: 84.0, cy: 70.0, rx: 5.2, ry: 11.0, angleDeg: -42)
        // Lowered sleeping red dome
        drawEllipse(ctx, cx: 50.0, cy: 61.0, rx: 25.5, ry: 17.5, fill: colTraceRed, stroke: colTraceJet, lineWidth: 2.2)
        drawRotatedEllipse(ctx, cx: 38.0, cy: 50.0, rx: 6.0, ry: 2.4, angleDeg: -18, fill: rgba(255, 255, 255, 0.40))
        // Peaceful closed Spider-Man crescent eyes
        drawArc(ctx, cx: 37.5, cy: 61.5, rx: 6.5, ry: 3.6, startDeg: 15, endDeg: 165, stroke: colTraceJet, lineWidth: 3.0)
        drawArc(ctx, cx: 62.5, cy: 61.5, rx: 6.5, ry: 3.6, startDeg: 15, endDeg: 165, stroke: colTraceJet, lineWidth: 3.0)
        // Front folded legs
        drawTraceELegPod(ctx, anchorX: 38, anchorY: 70, cx: 29.0, cy: 76.5, rx: 5.5, ry: 11.5, angleDeg: 32)
        drawTraceELegPod(ctx, anchorX: 62, anchorY: 70, cx: 71.0, cy: 76.5, rx: 5.5, ry: 11.5, angleDeg: -32)
        ctx.restoreGState()
    }

    private static func drawEgg(_ ctx: CGContext, happy: Bool, frame: Int) {
        let wiggle: CGFloat = (frame == 1) ? 4.0 : -4.0
        ctx.saveGState()
        ctx.translateBy(x: 50, y: 60)
        ctx.rotate(by: wiggle * CGFloat.pi / 180.0)
        ctx.translateBy(x: -50, y: -60)
        // Bunny ears peeking over pastel egg
        drawRotatedEllipse(ctx, cx: 36.0, cy: 22.0, rx: 7.8, ry: 15.0, angleDeg: -10, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawRotatedEllipse(ctx, cx: 36.2, cy: 23.0, rx: 4.0, ry: 9.5, angleDeg: -10, fill: colEarPink)
        drawRotatedEllipse(ctx, cx: 64.0, cy: 22.0, rx: 7.8, ry: 15.0, angleDeg: 10, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawRotatedEllipse(ctx, cx: 63.8, cy: 23.0, rx: 4.0, ry: 9.5, angleDeg: 10, fill: colEarPink)
        // Pastel egg shell
        drawEllipse(ctx, cx: 50.0, cy: 60.0, rx: 24.0, ry: 28.0, fill: colFur, stroke: colOutline, lineWidth: 2.8)
        drawEllipse(ctx, cx: 50.0, cy: 73.0, rx: 18.0, ry: 9.0, fill: colShade)
        drawHeart(ctx, cx: 50.0, cy: 57.0, radius: 9.0, fill: colHeartPink, shine: true)
        if happy {
            drawHeart(ctx, cx: 50.0, cy: 14.0, radius: 7.0, fill: colHeartPink, stroke: colOutline, lineWidth: 1.6)
        }
        ctx.restoreGState()
    }

    public static func iconImage(kind: KawaiiIconKind) -> CGImage? {
        let key = kind.rawValue
        lock.lock()
        if let cached = iconCache[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let iconPx = (kind == .miniHeart) ? 24 : 56
        guard let ctx = makeCanvas(pxSize: iconPx) else { return nil }

        switch kind {
        case .heart:
            drawHeart(ctx, cx: 50, cy: 52, radius: 37, fill: colIconHeart, shine: false)
            drawEllipse(ctx, cx: 37, cy: 43, rx: 7, ry: 5, fill: colIconHeartHi)

        case .miniHeart:
            drawHeart(ctx, cx: 50, cy: 52, radius: 36, fill: colHeartPink, shine: true)

        case .apple:
            // Juicy cherry-red apple + mint-green leaf + tiny brown stem
            ctx.setStrokeColor(colIconStem)
            ctx.setLineWidth(6.0)
            ctx.move(to: CGPoint(x: 50, y: 36))
            ctx.addLine(to: CGPoint(x: 47, y: 20))
            ctx.strokePath()
            drawEllipse(ctx, cx: 41, cy: 60, rx: 24, ry: 26, fill: colIconApple)
            drawEllipse(ctx, cx: 59, cy: 60, rx: 24, ry: 26, fill: colIconApple)
            drawEllipse(ctx, cx: 36, cy: 50, rx: 7, ry: 10, fill: colIconAppleHi)
            drawRotatedEllipse(ctx, cx: 60, cy: 25, rx: 14, ry: 7.0, angleDeg: -30, fill: colIconLeaf)

        case .star:
            // Bright sunny golden star
            let path = CGMutablePath()
            for i in 0..<10 {
                let ang = (-90.0 + Double(i) * 36.0) * Double.pi / 180.0
                let rad: Double = (i % 2 == 0) ? 39.0 : 18.0
                let pt = CGPoint(x: CGFloat(50.0 + rad * cos(ang)), y: CGFloat(52.0 + rad * sin(ang)))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.closeSubpath()
            ctx.addPath(path)
            ctx.setFillColor(colIconStar)
            ctx.fillPath()
            drawEllipse(ctx, cx: 45, cy: 44, rx: 7, ry: 7, fill: colIconStarHi)

        case .book:
            // Bright pastel turquoise/mint open fairytale storybook with golden star!
            let cover = CGPath(roundedRect: CGRect(x: 12, y: 24, width: 76, height: 56), cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.addPath(cover)
            ctx.setFillColor(colIconBook)
            ctx.fillPath()
            let leftPage = CGPath(roundedRect: CGRect(x: 18, y: 20, width: 30, height: 52), cornerWidth: 5, cornerHeight: 5, transform: nil)
            let rightPage = CGPath(roundedRect: CGRect(x: 52, y: 20, width: 30, height: 52), cornerWidth: 5, cornerHeight: 5, transform: nil)
            ctx.addPath(leftPage)
            ctx.addPath(rightPage)
            ctx.setFillColor(colIconBookPage)
            ctx.fillPath()
            drawEllipse(ctx, cx: 67, cy: 44, rx: 8, ry: 8, fill: colIconStar)

        case .mic:
            // Pastel lavender-violet voice microphone
            let pill = CGPath(roundedRect: CGRect(x: 34, y: 14, width: 32, height: 46), cornerWidth: 16, cornerHeight: 16, transform: nil)
            ctx.addPath(pill)
            ctx.setFillColor(colIconMic)
            ctx.fillPath()
            drawEllipse(ctx, cx: 44, cy: 30, rx: 5, ry: 8, fill: colIconMicHi)
            drawArc(ctx, cx: 50, cy: 49, rx: 28, ry: 23, startDeg: 10, endDeg: 170, stroke: colIconMic, lineWidth: 6.5)
            ctx.setStrokeColor(colIconMic)
            ctx.setLineWidth(6.5)
            ctx.move(to: CGPoint(x: 50, y: 72))
            ctx.addLine(to: CGPoint(x: 50, y: 86))
            ctx.move(to: CGPoint(x: 34, y: 86))
            ctx.addLine(to: CGPoint(x: 66, y: 86))
            ctx.strokePath()

        case .bubble:
            // Sparkling aqua sky-blue soap bubbles
            drawEllipse(ctx, cx: 46, cy: 54, rx: 28, ry: 28, fill: colIconBubbleFil, stroke: colIconBubble, lineWidth: 6.5)
            drawEllipse(ctx, cx: 36, cy: 44, rx: 7, ry: 5, fill: colWhite)
            drawEllipse(ctx, cx: 74, cy: 30, rx: 12, ry: 12, fill: colIconBubbleFil, stroke: colIconBubble, lineWidth: 5.0)

        case .gear:
            // Soft cool silver-blue parent gear (subtle vs bright play icons)
            for i in 0..<8 {
                let ang = Double(i) * 45.0 * Double.pi / 180.0
                drawEllipse(ctx, cx: 50.0 + CGFloat(30.0 * cos(ang)), cy: 50.0 + CGFloat(30.0 * sin(ang)), rx: 9, ry: 9, fill: colIconGear)
            }
            drawEllipse(ctx, cx: 50, cy: 50, rx: 28, ry: 28, fill: colIconGear)
            ctx.saveGState()
            ctx.setBlendMode(.clear)
            drawEllipse(ctx, cx: 50, cy: 50, rx: 12, ry: 12, fill: colPlumBg)
            ctx.restoreGState()

        case .poop:
            drawEllipse(ctx, cx: 50, cy: 70, rx: 28, ry: 15, fill: colPoop, stroke: colOutline, lineWidth: 4.0)
            drawEllipse(ctx, cx: 50, cy: 52, rx: 21, ry: 13, fill: colPoop, stroke: colOutline, lineWidth: 4.0)
            drawEllipse(ctx, cx: 50, cy: 36, rx: 12, ry: 10, fill: colPoop, stroke: colOutline, lineWidth: 4.0)
            drawEllipse(ctx, cx: 43, cy: 51, rx: 3.5, ry: 3.5, fill: colWhite)
            drawEllipse(ctx, cx: 57, cy: 51, rx: 3.5, ry: 3.5, fill: colWhite)

        case .flower:
            // Pastel lavender-pink blossom with sunny golden center (for Memory game!)
            for i in 0..<5 {
                let ang = (-90.0 + Double(i) * 72.0) * Double.pi / 180.0
                let px = 50.0 + CGFloat(24.0 * cos(ang))
                let py = 50.0 + CGFloat(24.0 * sin(ang))
                drawEllipse(ctx, cx: px, cy: py, rx: 16, ry: 16, fill: colIconMic)
            }
            drawEllipse(ctx, cx: 50, cy: 50, rx: 15, ry: 15, fill: colIconStar)
            drawEllipse(ctx, cx: 45, cy: 45, rx: 4, ry: 4, fill: colWhite)

        case .butterfly:
            // Sky-blue & rose pastel butterfly (for Memory game!)
            drawRotatedEllipse(ctx, cx: 30, cy: 40, rx: 20, ry: 16, angleDeg: -22, fill: colIconBubble)
            drawRotatedEllipse(ctx, cx: 70, cy: 40, rx: 20, ry: 16, angleDeg: 22, fill: colIconBubble)
            drawRotatedEllipse(ctx, cx: 34, cy: 65, rx: 15, ry: 12, angleDeg: 18, fill: colIconHeart)
            drawRotatedEllipse(ctx, cx: 66, cy: 65, rx: 15, ry: 12, angleDeg: -18, fill: colIconHeart)
            drawEllipse(ctx, cx: 50, cy: 52, rx: 6, ry: 22, fill: colOutline)
            drawEllipse(ctx, cx: 28, cy: 38, rx: 6, ry: 5, fill: colWhite)
            drawEllipse(ctx, cx: 72, cy: 38, rx: 6, ry: 5, fill: colWhite)

        case .cupcake:
            // Strawberry cream cupcake with red cherry on top (for Memory game!)
            drawPoly(ctx, points: [(25, 56), (75, 56), (66, 86), (34, 86)], fill: colIconStar)
            drawEllipse(ctx, cx: 35, cy: 52, rx: 16, ry: 14, fill: colHeartLite)
            drawEllipse(ctx, cx: 65, cy: 52, rx: 16, ry: 14, fill: colHeartLite)
            drawEllipse(ctx, cx: 50, cy: 44, rx: 20, ry: 16, fill: colIconHeart)
            drawEllipse(ctx, cx: 50, cy: 25, rx: 9, ry: 9, fill: colIconApple)
            drawEllipse(ctx, cx: 47, cy: 22, rx: 3, ry: 3, fill: colWhite)

        case .spoon:
            // Cute pastel silver spoon holding yummy pink strawberry scoop (for Interactive Spoon Feeding!)
            ctx.setStrokeColor(colIconGear)
            ctx.setLineWidth(11.0)
            ctx.move(to: CGPoint(x: 42, y: 54))
            ctx.addLine(to: CGPoint(x: 86, y: 74))
            ctx.strokePath()
            // Spoon bowl (left side, aimed toward pet mouth!)
            drawRotatedEllipse(ctx, cx: 30, cy: 48, rx: 20, ry: 13, angleDeg: 22, fill: colWhite, stroke: colIconGear, lineWidth: 4.5)
            // Yummy strawberry-cream food scoop on the spoon!
            drawEllipse(ctx, cx: 27, cy: 40, rx: 14, ry: 11, fill: colIconHeart)
            drawEllipse(ctx, cx: 23, cy: 36, rx: 5, ry: 3.5, fill: colHeartLite)

        case .balloonPink:
            draw3DBalloonIcon(ctx, bodyColor: colIconHeart, hiColor: colHeartLite, starBadge: false)

        case .balloonBlue:
            draw3DBalloonIcon(ctx, bodyColor: colIconBubble, hiColor: colWhite, starBadge: false)

        case .balloonGold:
            draw3DBalloonIcon(ctx, bodyColor: colIconStar, hiColor: colIconStarHi, starBadge: true)

        case .balloonMint:
            draw3DBalloonIcon(ctx, bodyColor: colIconBook, hiColor: colWhite, starBadge: false)
        }

        guard let img = ctx.makeImage() else { return nil }
        lock.lock()
        iconCache[key] = img
        lock.unlock()
        return img
    }

    private static func draw3DBalloonIcon(_ ctx: CGContext, bodyColor: CGColor, hiColor: CGColor, starBadge: Bool) {
        // Curvy balloon string at bottom
        ctx.setStrokeColor(rgba(255, 235, 245, 0.72))
        ctx.setLineWidth(3.2)
        ctx.move(to: CGPoint(x: 50, y: 74))
        ctx.addCurve(to: CGPoint(x: 52, y: 96), control1: CGPoint(x: 42, y: 82), control2: CGPoint(x: 58, y: 88))
        ctx.strokePath()
        // Balloon tie knot
        drawPoly(ctx, points: [(45, 75), (55, 75), (50, 68)], fill: bodyColor)
        // Plump 3D glossy balloon sphere!
        drawEllipse(ctx, cx: 50, cy: 41, rx: 27, ry: 31, fill: bodyColor, stroke: rgba(255, 255, 255, 0.35), lineWidth: 2.0)
        // Crisp curved 3D window specular reflection
        drawRotatedEllipse(ctx, cx: 37, cy: 28, rx: 6.5, ry: 11.5, angleDeg: 24, fill: hiColor)
        drawEllipse(ctx, cx: 33, cy: 43, rx: 2.6, ry: 2.6, fill: hiColor)
        if starBadge {
            drawHeart(ctx, cx: 53, cy: 45, radius: 11, fill: colIconHeart, shine: false)
        }
    }
}

public struct KawaiiBunnyView: View {
    public let species: PetSpecies
    public let stage: PetStage
    public let mood: PetMood
    public let animation: PetVisualAnimation
    public let frame: Int
    public let gazeDir: Int
    public let isTalkingOpen: Bool
    public let size: CGFloat

    public init(
        species: PetSpecies = .bunny,
        stage: PetStage,
        mood: PetMood,
        animation: PetVisualAnimation = .idle,
        frame: Int = 0,
        gazeDir: Int = 0,
        isTalkingOpen: Bool = false,
        size: CGFloat = 96
    ) {
        self.species = species
        self.stage = stage
        self.mood = mood
        self.animation = animation
        self.frame = frame
        self.gazeDir = gazeDir
        self.isTalkingOpen = isTalkingOpen
        self.size = size
    }

    public var body: some View {
        if let cgImage = KawaiiArtworkRenderer.bunnyImage(
            species: species,
            stage: stage,
            mood: mood,
            animation: animation,
            frame: frame,
            gazeDir: gazeDir,
            isTalkingOpen: isTalkingOpen
        ) {
            Image(decorative: cgImage, scale: 2.0)
                .interpolation(.high)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            PixelSpriteView(
                grid: PixelSprites.spriteGrid(for: stage, mood: mood, animation: animation, frame: frame),
                size: size
            )
        }
    }
}

public struct KawaiiIconView: View {
    public let kind: KawaiiIconKind
    public let size: CGFloat

    public init(_ kind: KawaiiIconKind, size: CGFloat = 18) {
        self.kind = kind
        self.size = size
    }

    public var body: some View {
        if let cgImage = KawaiiArtworkRenderer.iconImage(kind: kind) {
            Image(decorative: cgImage, scale: 2.0)
                .interpolation(.high)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Circle()
                .fill(Color.pink)
                .frame(width: size, height: size)
        }
    }
}
