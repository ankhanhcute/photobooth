import SwiftUI
import AppKit

// MARK: - Gem catalog

/// Sparkle burst tints. Mid-tone pastels, so they still show on white.
enum GemColor: CaseIterable, Hashable {
    case pink, mint, lilac, gold

    var sparkle: Color {
        switch self {
        case .pink: Color(red: 0.95, green: 0.47, blue: 0.69)
        case .mint: Color(red: 0.30, green: 0.76, blue: 0.62)
        case .lilac: Color(red: 0.62, green: 0.49, blue: 0.92)
        case .gold: Color(red: 0.92, green: 0.69, blue: 0.22)
        }
    }
}

/// One decoration from the asset catalog: a gem, gem_01 through gem_48, or one
/// of the cute stickers in CuteStickers.swift.
struct GemKind: Hashable {
    let assetName: String
    /// Longest side on the strip, in the strip's own points. Used for drawing
    /// and hit testing. The image keeps its natural aspect ratio.
    let placedSize: CGFloat
    /// Color used for this decoration's sparkle burst.
    let sparkleColor: Color
    /// Gems catch the light now and then. Paper stickers don't.
    let twinkles: Bool

    /// Longest side in the tray, where big stickers are shrunk to fit a slot.
    var traySize: CGFloat { min(placedSize, 42) }

    /// The gems, in asset order.
    ///
    /// The catalog images were pre-rendered at exactly their display size:
    /// 1x, 2x, and 3x versions, downsampled from the HD originals with a
    /// Lanczos filter, lightly sharpened, and with the light cut-out halo
    /// trimmed. Sizes keep the originals' relative scale (a big pearl is
    /// about twice a small one), clamped to 24–40 pt on the longest side.
    /// Drawing at that size means no resampling on screen, so gems stay crisp.
    static let gems: [GemKind] = (1...48).map { number in
        let assetName = String(format: "gem_%02d", number)
        let size = NSImage(named: assetName)?.size ?? CGSize(width: 32, height: 32)
        return GemKind(assetName: assetName,
                       placedSize: max(size.width, size.height),
                       sparkleColor: GemColor.allCases[(number - 1) % GemColor.allCases.count].sparkle,
                       twinkles: true)
    }
}

// MARK: - Gem view

/// Draws a gem image at its natural aspect ratio, fitted inside a
/// size × size frame so rotation and hit testing stay centered.
struct GemView: View {
    let kind: GemKind
    /// Longest side, in points.
    let size: CGFloat

    var body: some View {
        Image(kind.assetName)
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

// MARK: - Sparkles

enum Sparkle {
    /// A four-point star with curved, pinched sides, like ✦.
    static func path(center: CGPoint, radius: CGFloat, rotation: Double = 0) -> Path {
        var path = Path()
        let tips = (0..<4).map { index -> CGPoint in
            let angle = rotation + Double(index) * .pi / 2 - .pi / 2
            return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        }
        path.move(to: tips[0])
        for index in 1...4 {
            // Control point at the center pulls each side inward.
            path.addQuadCurve(to: tips[index % 4], control: center)
        }
        path.closeSubpath()
        return path
    }
}

#Preview("Gem tray") {
    LazyVGrid(columns: Array(repeating: GridItem(.fixed(52)), count: 8)) {
        ForEach(GemKind.gems, id: \.self) { kind in
            GemView(kind: kind, size: kind.placedSize)
                .frame(width: 52, height: 52)
        }
    }
    .padding()
    .background(Color(red: 0.35, green: 0.15, blue: 0.3))
}
