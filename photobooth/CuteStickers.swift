import SwiftUI

/// The cute sticker set. The artwork is drawn by Tools/make-art.mjs.
extension GemKind {
    /// Tray contents, in order: hearts and bows, neon doodles, animals,
    /// flowers and sky, treats, things to wear, then words.
    static let cuteStickers: [GemKind] = [
        cute("heart", .pink), cute("hearts", .pink), cute("heart_lilac", .lilac),
        cute("bow_pink", .pink), cute("bow_red", .pink), cute("bow_blue", .mint),

        cute("doodle_heart", .pink), cute("doodle_star", .lilac), cute("doodle_crown", .pink),
        cute("doodle_sparkle", .lilac), cute("doodle_swirl", .mint), cute("doodle_love", .pink, size: 68),

        cute("bunny", .pink), cute("bear", .gold), cute("cat", .gold), cute("puppy", .gold),
        cute("panda", .lilac), cute("frog", .mint), cute("chick", .gold), cute("penguin", .lilac),

        cute("daisy", .gold), cute("blossom", .pink), cute("tulip", .pink), cute("clover", .mint),
        cute("butterfly", .lilac), cute("star", .gold), cute("moon", .gold), cute("sparkles", .gold),
        cute("cloud", .mint), cute("rainbow", .pink), cute("snowflake", .mint),

        cute("cherries", .pink), cute("strawberry", .pink), cute("peach", .gold), cute("boba", .gold),
        cute("cupcake", .pink), cute("ice_cream", .mint), cute("mushroom", .pink),

        // Sized to fit a face.
        cute("crown", .gold, size: 76), cute("heart_glasses", .pink, size: 84),
        cute("cat_ears", .pink, size: 92), cute("bunny_ears", .pink, size: 92),
        cute("flower_crown", .mint, size: 92),

        cute("camera", .pink), cute("cutie", .pink, size: 64), cute("xoxo", .lilac, size: 64),
        cute("bff", .mint, size: 64), cute("love_you", .pink, size: 64),
    ]

    private static func cute(_ name: String, _ sparkle: GemColor, size: CGFloat = 54) -> GemKind {
        GemKind(assetName: "cute_\(name)", placedSize: size, sparkleColor: sparkle.sparkle, twinkles: false)
    }
}
