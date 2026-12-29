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

/// One decoration from the asset catalog, gem_01 through gem_48.
struct GemKind: Hashable {
    /// 1...48.
    let number: Int

    var assetName: String {
        String(format: "gem_%02d", number)
    }

    /// Size on the strip, in the strip's own points, at the image's natural
    /// aspect ratio. The longest side is 24–40 pt.
    var displaySize: CGSize {
        Self.pointSizes[number] ?? CGSize(width: 32, height: 32)
    }

    /// Longest side on the strip. Used for drawing and hit testing.
    var placedSize: CGFloat {
        let size = displaySize
        return max(size.width, size.height)
    }

    /// Color used for this gem's sparkle burst.
    var sparkleColor: Color {
        GemColor.allCases[(number - 1) % GemColor.allCases.count].sparkle
    }

    /// Tray contents, in asset order.
    static let trayItems: [GemKind] = (1...48).map { GemKind(number: $0) }

    /// Point size of each image, read once from the asset catalog.
    ///
    /// The catalog images were pre-rendered at exactly their display size:
    /// 1x, 2x, and 3x versions, downsampled from the HD originals with a
    /// Lanczos filter, lightly sharpened, and with the light cut-out halo
    /// trimmed. Sizes keep the originals' relative scale (a big pearl is
    /// about twice a small one), clamped to 24–40 pt on the longest side.
    /// Drawing at that size means no resampling on screen, so gems stay crisp.
    private static let pointSizes: [Int: CGSize] = {
        var sizes: [Int: CGSize] = [:]
        for number in 1...48 {
            if let image = NSImage(named: String(format: "gem_%02d", number)) {
                sizes[number] = image.size
            }
        }
        return sizes
    }()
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
        ForEach(GemKind.trayItems, id: \.self) { kind in
            GemView(kind: kind, size: kind.placedSize)
                .frame(width: 52, height: 52)
        }
    }
    .padding()
    .background(Color(red: 0.35, green: 0.15, blue: 0.3))
}
