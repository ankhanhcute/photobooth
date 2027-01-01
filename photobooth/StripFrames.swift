import SwiftUI

// MARK: - Frame catalog

/// A design for the card behind the photos. Every frame shares the same strip
/// size, so changing it never moves the photos or the stickers.
/// To add one, describe it in `all` below.
struct StripFrame: Identifiable {
    /// A charm printed on the strip, drawn with a sticker from the asset catalog.
    struct Charm: Identifiable {
        let assetName: String
        /// Where its center sits, as a fraction of the strip...
        let anchor: UnitPoint
        /// ...plus an offset in strip points.
        var offset = CGSize.zero
        let size: CGFloat
        var rotation = Angle.zero

        var id: String { "\(assetName) \(anchor) \(offset)" }
    }

    /// One printed pattern in one color.
    struct Print {
        let pattern: StripPattern
        let color: Color
    }

    let id: String
    let name: String
    /// Card colors, top to bottom. One color makes a flat card.
    let card: [Color]
    /// Patterns printed on the card, bottom to top.
    var prints: [Print] = []
    /// Thin outline around each photo.
    var photoBorder: Color?
    var photoCornerRadius: CGFloat = 6
    let captionColor: Color
    /// Label behind the date, so it stays readable over a busy pattern.
    var captionLabel: Color?
    var charms: [Charm] = []

    static let classic = StripFrame(id: "classic", name: "Classic",
                                    card: [.white], captionColor: Theme.rose)

    static let all: [StripFrame] = [
        classic,

        StripFrame(id: "pink-dots", name: "Pink dots",
                   card: [Color(red: 1.0, green: 0.72, blue: 0.82)],
                   prints: [Print(pattern: .dots(radius: 4.5, spacing: 25), color: .white)],
                   photoBorder: .white,
                   captionColor: Theme.rose, captionLabel: .white),

        StripFrame(id: "cherry-dots", name: "Cherry dots",
                   card: [cream],
                   prints: [Print(pattern: .dots(radius: 2.2, spacing: 15), color: cherry)],
                   photoBorder: cherry,
                   captionColor: cherry, captionLabel: cream),

        StripFrame(id: "blue-stripes", name: "Blue stripes",
                   card: [.white],
                   prints: [Print(pattern: .columns(width: 4), color: Color(red: 0.66, green: 0.83, blue: 0.97))],
                   photoBorder: .white,
                   captionColor: Color(red: 0.20, green: 0.43, blue: 0.68), captionLabel: .white),

        StripFrame(id: "candy-stripes", name: "Candy stripes",
                   card: [cream],
                   prints: [Print(pattern: .columns(width: 12), color: Color(red: 1.0, green: 0.67, blue: 0.78))],
                   photoBorder: cream,
                   captionColor: Theme.rose, captionLabel: cream),

        StripFrame(id: "gingham", name: "Gingham",
                   card: [.white],
                   prints: [Print(pattern: .columns(width: 10), color: gingham),
                            Print(pattern: .rows(height: 10), color: gingham)],
                   photoBorder: .white,
                   captionColor: Theme.rose, captionLabel: .white,
                   charms: [Charm(assetName: "cute_bow_pink", anchor: .top,
                                  offset: CGSize(width: 0, height: 20), size: 72)]),

        StripFrame(id: "matcha", name: "Matcha",
                   card: [Color(red: 0.97, green: 0.97, blue: 0.90)],
                   prints: [Print(pattern: .checks(size: 15), color: Color(red: 0.70, green: 0.81, blue: 0.56))],
                   photoBorder: Color(red: 0.97, green: 0.97, blue: 0.90),
                   captionColor: Color(red: 0.27, green: 0.41, blue: 0.20),
                   captionLabel: Color(red: 0.97, green: 0.97, blue: 0.90),
                   charms: [Charm(assetName: "cute_bunny", anchor: .bottomTrailing,
                                  offset: CGSize(width: -31, height: -34), size: 54, rotation: .degrees(8))]),

        StripFrame(id: "purikura", name: "Purikura",
                   card: [Color(red: 1.0, green: 0.80, blue: 0.92), Color(red: 0.83, green: 0.78, blue: 1.0)],
                   photoBorder: .white, photoCornerRadius: 14,
                   captionColor: Color(red: 0.64, green: 0.16, blue: 0.70), captionLabel: .white,
                   charms: [
                       Charm(assetName: "cute_doodle_crown", anchor: UnitPoint(x: 0.13, y: 0.035), size: 60, rotation: .degrees(-16)),
                       Charm(assetName: "cute_doodle_star", anchor: UnitPoint(x: 0.92, y: 0.05), size: 49, rotation: .degrees(12)),
                       Charm(assetName: "cute_doodle_heart", anchor: UnitPoint(x: 0.92, y: 0.25), size: 55, rotation: .degrees(14)),
                       Charm(assetName: "cute_doodle_sparkle", anchor: UnitPoint(x: 0.07, y: 0.37), size: 47),
                       Charm(assetName: "cute_doodle_swirl", anchor: UnitPoint(x: 0.88, y: 0.48), size: 65, rotation: .degrees(-10)),
                       Charm(assetName: "cute_doodle_heart", anchor: UnitPoint(x: 0.08, y: 0.60), size: 47, rotation: .degrees(-18)),
                       Charm(assetName: "cute_doodle_sparkle", anchor: UnitPoint(x: 0.93, y: 0.72), size: 44),
                       Charm(assetName: "cute_doodle_star", anchor: UnitPoint(x: 0.09, y: 0.83), size: 49, rotation: .degrees(-8)),
                       Charm(assetName: "cute_doodle_love", anchor: .bottomTrailing,
                             offset: CGSize(width: -36, height: -34), size: 56, rotation: .degrees(-8)),
                   ]),

        StripFrame(id: "film", name: "Film",
                   card: [Color(white: 0.07)],
                   prints: [Print(pattern: .sprockets, color: Color(white: 0.96))],
                   photoCornerRadius: 3,
                   captionColor: Color(red: 1.0, green: 0.78, blue: 0.42)),
    ]

    private static let cream = Color(red: 1.0, green: 0.97, blue: 0.90)
    private static let cherry = Color(red: 0.80, green: 0.13, blue: 0.24)
    /// See-through, so columns and rows add up to a darker square where they cross.
    private static let gingham = Color(red: 0.96, green: 0.45, blue: 0.62).opacity(0.45)
}

// MARK: - Patterns

/// The repeating shapes a frame can be printed with. Sizes are in strip points.
nonisolated enum StripPattern: Sendable {
    /// Polka dots in staggered rows.
    case dots(radius: CGFloat, spacing: CGFloat)
    /// Vertical stripes, with gaps as wide as the stripes.
    case columns(width: CGFloat)
    /// Horizontal stripes, with gaps as tall as the stripes.
    case rows(height: CGFloat)
    /// A checkerboard.
    case checks(size: CGFloat)
    /// Film perforations down both sides.
    case sprockets
}

/// Draws a pattern as one path, so it's sharp at any export size.
/// Patterns are centered across the strip, so both margins match.
nonisolated struct StripPatternShape: Shape {
    let pattern: StripPattern

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch pattern {
        case .dots(let radius, let spacing):
            let rowHeight = spacing / 2
            for row in 0...Int(rect.height / rowHeight) + 1 {
                let shift = row.isMultiple(of: 2) ? 0 : spacing / 2
                let y = rect.minY + CGFloat(row) * rowHeight
                for column in Self.centered(rect.width, step: spacing) {
                    let x = rect.midX + CGFloat(column) * spacing + shift
                    path.addEllipse(in: CGRect(x: x - radius, y: y - radius,
                                               width: radius * 2, height: radius * 2))
                }
            }

        case .columns(let width):
            for column in Self.centered(rect.width, step: width * 2) {
                path.addRect(CGRect(x: rect.midX + (CGFloat(column) * 2 - 0.5) * width, y: rect.minY,
                                    width: width, height: rect.height))
            }

        case .rows(let height):
            for row in 0...Int(rect.height / (height * 2)) {
                path.addRect(CGRect(x: rect.minX, y: rect.minY + CGFloat(row) * height * 2,
                                    width: rect.width, height: height))
            }

        case .checks(let size):
            for row in 0...Int(rect.height / size) {
                let shift = row.isMultiple(of: 2) ? 0 : size
                for column in Self.centered(rect.width, step: size * 2) {
                    path.addRect(CGRect(x: rect.midX + CGFloat(column) * size * 2 + shift,
                                        y: rect.minY + CGFloat(row) * size, width: size, height: size))
                }
            }

        case .sprockets:
            let hole = CGSize(width: 9, height: 7)
            let count = max(1, Int(rect.height / 17))
            let pitch = rect.height / CGFloat(count)
            for index in 0..<count {
                let y = rect.minY + (CGFloat(index) + 0.5) * pitch - hole.height / 2
                for x in [rect.minX + 5.5, rect.maxX - 5.5 - hole.width] {
                    path.addRoundedRect(in: CGRect(origin: CGPoint(x: x, y: y), size: hole),
                                        cornerSize: CGSize(width: 2, height: 2))
                }
            }
        }
        return path
    }

    /// Whole-number positions around 0 that cover `length`, plus one spare each side.
    private static func centered(_ length: CGFloat, step: CGFloat) -> ClosedRange<Int> {
        let half = Int(length / 2 / step) + 1
        return -half...half
    }
}

// MARK: - Frame views

/// The card and its printed patterns, filling whatever space it's given.
struct StripCardView: View {
    let design: StripFrame

    var body: some View {
        ZStack {
            LinearGradient(colors: design.card.count > 1 ? design.card : design.card + design.card,
                           startPoint: .top, endPoint: .bottom)
            ForEach(design.prints.indices, id: \.self) { index in
                StripPatternShape(pattern: design.prints[index].pattern)
                    .fill(design.prints[index].color)
            }
        }
        .clipped()
    }
}

/// The frame's charms, placed over the photos and under the user's stickers.
struct StripCharmsView: View {
    let charms: [StripFrame.Charm]

    var body: some View {
        GeometryReader { proxy in
            ForEach(charms) { charm in
                Image(charm.assetName)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: charm.size, height: charm.size)
                    .rotationEffect(charm.rotation)
                    .position(x: proxy.size.width * charm.anchor.x + charm.offset.width,
                              y: proxy.size.height * charm.anchor.y + charm.offset.height)
            }
        }
    }
}

/// A small sample strip in the tray. Clicking it picks that frame.
struct FrameSwatch: View {
    let design: StripFrame
    let isSelected: Bool
    let onPick: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onPick) {
            VStack(spacing: 4) {
                StripCardView(design: design)
                    .frame(width: 52, height: 76)
                    .overlay {
                        VStack(spacing: 4) {
                            ForEach(0..<2, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color(white: 0.80))
                                    .overlay(RoundedRectangle(cornerRadius: 2)
                                        .strokeBorder(design.photoBorder ?? .clear, lineWidth: 1))
                                    .frame(width: 24, height: 22)
                            }
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        if let charm = design.charms.first {
                            Image(charm.assetName)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 22, height: 22)
                        }
                    }
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(isSelected ? Theme.rose : Color.black.opacity(0.12),
                                      lineWidth: isSelected ? 2.5 : 1))
                    .shadow(color: Theme.shadow, radius: 3, y: 1.5)
                Text(design.name)
                    .font(.system(.caption2, design: .rounded).bold())
                    .foregroundStyle(isSelected ? Theme.rose : Theme.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(width: 78)
            .contentShape(Rectangle())
            .scaleEffect(isHovered ? 1.05 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel("\(design.name) frame")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Frames") {
    HStack {
        ForEach(StripFrame.all) { frame in
            FrameSwatch(design: frame, isSelected: frame.id == StripFrame.classic.id) {}
        }
    }
    .padding()
    .background(Theme.background)
}
