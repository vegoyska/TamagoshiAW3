import SwiftUI
import CoreGraphics

/// High-performance 16x16 / 8x8 CoreGraphics bitmap renderer for Apple Watch Series 3.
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
                .fill(Color.green.opacity(0.3))
                .frame(width: size, height: size)
        }
    }
}
