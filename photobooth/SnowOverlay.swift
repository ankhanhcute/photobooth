import SwiftUI
import CoreImage

/// One snowflake. Positions are in view points, origin top-left.
struct Snowflake {
    /// Center of the flake.
    var position: CGPoint
    /// Current motion in points per second. Positive dy falls down.
    /// Change this to push a flake. It eases back to restingVelocity.
    var velocity: CGVector
    /// The steady drift the flake returns to after being pushed.
    var restingVelocity: CGVector
    /// Diameter of the flake's core in points. The blur halo extends beyond it.
    var size: CGFloat
    /// 0...1.
    var opacity: Double
    /// Where the flake is in its side-to-side sway cycle, in radians.
    var swayPhase: Double
    /// How fast the sway cycle advances, in radians per second.
    var swaySpeed: Double
    /// Peak sideways sway speed, in points per second.
    var swayAmount: CGFloat
    /// Distance from the camera: 0 is far away, 1 is right at the lens.
    /// Size, fall speed, opacity, blur, sway, and wind response all come from this.
    var depth: CGFloat
    /// Which pre-rendered sprite to draw: 0 is sharp, higher is blurrier.
    var blurLevel: Int
}

/// Owns the flakes and moves them. Deliberately not @Observable: the
/// TimelineView already redraws every display frame, and observing many
/// changing flakes would only add overhead.
final class SnowModel {
    /// All flakes, ordered far to near so near flakes draw on top.
    /// Modify freely, for example from pushSnow.
    var flakes: [Snowflake] = []

    /// How many flakes to make in each depth band, and the depth range of each.
    let layers: [(count: Int, depth: ClosedRange<CGFloat>)] = [
        (120, 0.0...0.3),   // far
        (50, 0.35...0.7),   // mid
        (8, 0.85...1.0),    // near
    ]

    /// How quickly a pushed flake returns to its resting velocity, per second.
    /// Higher settles faster.
    var velocityRecovery: CGFloat = 1.5

    private var area: CGSize = .zero
    private var lastUpdate: Date?
    /// Seconds of simulated time, used to drive the wind.
    private var elapsed: Double = 0

    /// Called every camera frame with the index fingertip in view points,
    /// or nil when it isn't detected.
    func pushSnow(from fingertip: CGPoint?) {
        guard let finger = fingertip else { return }

        let pushRadius: CGFloat = 120
        let strength: CGFloat = 150

        for i in flakes.indices {
            let dx = flakes[i].position.x - finger.x
            let dy = flakes[i].position.y - finger.y
            let distance = sqrt(dx * dx + dy * dy)

            if distance > pushRadius || distance == 0 { continue }

            let dirX = dx / distance
            let dirY = dy / distance
            let falloff = 1 - distance / pushRadius

            flakes[i].velocity.dx += dirX * strength * falloff
            flakes[i].velocity.dy += dirY * strength * falloff
        }
    }

    /// Advances every flake to the given time. Called once per display frame.
    func update(to date: Date, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        area = size
        if flakes.isEmpty {
            flakes = makeAllFlakes()
        }

        // Seconds since the last frame. Capped so a stall, such as a window
        // drag or the app being hidden, doesn't teleport the flakes.
        let deltaTime = min(date.timeIntervalSince(lastUpdate ?? date), 1.0 / 15.0)
        lastUpdate = date
        guard deltaTime > 0 else { return }
        let dt = CGFloat(deltaTime)
        elapsed += deltaTime

        // One wind value for the whole scene this frame.
        let wind = Self.wind(at: elapsed)

        // Blend factor for easing back to resting velocity this frame.
        let recovery = min(1, velocityRecovery * dt)

        for index in flakes.indices {
            var flake = flakes[index]

            // Ease any push back toward the steady drift.
            flake.velocity.dx += (flake.restingVelocity.dx - flake.velocity.dx) * recovery
            flake.velocity.dy += (flake.restingVelocity.dy - flake.velocity.dy) * recovery

            // Sway: each flake has its own sine wave frequency and phase.
            flake.swayPhase += flake.swaySpeed * deltaTime
            let sway = flake.swayAmount * CGFloat(sin(flake.swayPhase))

            // The same wind moves near flakes farther across the screen than
            // far ones, like real parallax.
            let flakeWind = wind * Self.parallax(flake.depth)

            flake.position.x += (flake.velocity.dx + sway + flakeWind) * dt
            flake.position.y += flake.velocity.dy * dt

            wrap(&flake)
            flakes[index] = flake
        }
    }

    /// Draws the flakes where they are right now over a photo.
    /// - Parameter pointsPerPixel: View points per photo pixel.
    func draw(in context: CGContext, rect: CGRect, pointsPerPixel: CGFloat) {
        let sprites = SnowSprites.images
        guard !sprites.isEmpty else { return }
        context.saveGState()
        for flake in flakes {
            let drawSize = flake.size * SnowSprites.drawScale / pointsPerPixel
            // Core Graphics counts y up from the bottom, so flip it.
            let center = CGPoint(x: flake.position.x / pointsPerPixel,
                                 y: rect.height - flake.position.y / pointsPerPixel)
            context.setAlpha(flake.opacity)
            context.draw(sprites[min(max(flake.blurLevel, 0), sprites.count - 1)],
                         in: CGRect(x: center.x - drawSize / 2, y: center.y - drawSize / 2,
                                    width: drawSize, height: drawSize))
        }
        context.restoreGState()
    }

    // MARK: - Depth mappings

    /// Core diameter. Cubic, so most depths stay small and only the nearest
    /// flakes grow big: about 1.5 pt far, 3 to 8 pt mid, 13 to 20 pt near.
    static func size(forDepth depth: CGFloat) -> CGFloat {
        1.5 + 18.5 * depth * depth * depth
    }

    /// Fall speed in points per second: about 15 far, 30 to 85 mid, 110 to 135 near.
    static func fallSpeed(forDepth depth: CGFloat) -> CGFloat {
        15 + 120 * pow(depth, 1.5)
    }

    /// Faint when far, strongest in the middle, semi-transparent when near,
    /// because near flakes are out of focus and spread their light.
    static func opacity(forDepth depth: CGFloat) -> Double {
        let d = Double(depth)
        if d < 0.5 {
            return 0.3 + (0.85 - 0.3) * (d / 0.5)
        } else {
            return 0.85 + (0.55 - 0.85) * ((d - 0.5) / 0.5)
        }
    }

    /// Sprite index. Steep curve, so far flakes are sharp and only near ones are heavily blurred.
    static func blurLevel(forDepth depth: CGFloat) -> Int {
        let maxLevel = SnowSprites.levelCount - 1
        return min(maxLevel, Int(pow(depth, 2.5) * CGFloat(SnowSprites.levelCount)))
    }

    /// How strongly wind and sway move a flake on screen.
    static func parallax(_ depth: CGFloat) -> CGFloat {
        0.3 + 0.7 * depth
    }

    /// Sideways wind in points per second at time t.
    /// Two slow sine waves with unrelated periods, about 57 s and 23 s, make
    /// a breeze that drifts back and forth without an obvious repeat. A third
    /// wave, cubed and kept only when positive, adds a gust every ~33 s that
    /// builds and dies away over a few seconds.
    static func wind(at t: Double) -> CGFloat {
        let breeze = 8 * sin(t * 0.11) + 5 * sin(t * 0.27 + 1.3)
        let gustWave = max(0, sin(t * 0.19 + 0.6))
        let gust = 35 * gustWave * gustWave * gustWave
        return CGFloat(breeze + gust)
    }

    // MARK: - Creating and wrapping

    private func makeAllFlakes() -> [Snowflake] {
        var result: [Snowflake] = []
        for layer in layers {
            for _ in 0..<layer.count {
                let depth = CGFloat.random(in: layer.depth)
                result.append(makeFlake(depth: depth, y: .random(in: 0...area.height)))
            }
        }
        // Far first, so near flakes are drawn on top.
        return result.sorted { $0.depth < $1.depth }
    }

    private func makeFlake(depth: CGFloat, y: CGFloat) -> Snowflake {
        // A little randomness per flake so a depth band isn't uniform.
        let fall = Self.fallSpeed(forDepth: depth) * .random(in: 0.85...1.15)
        let resting = CGVector(dx: .random(in: -3...3), dy: fall)
        return Snowflake(
            position: CGPoint(x: .random(in: 0...area.width), y: y),
            velocity: resting,
            restingVelocity: resting,
            size: Self.size(forDepth: depth) * .random(in: 0.85...1.15),
            opacity: Self.opacity(forDepth: depth),
            swayPhase: .random(in: 0...(2 * .pi)),
            // Own frequency per flake: one cycle every ~3 to 10 seconds.
            swaySpeed: .random(in: 0.6...2.0),
            swayAmount: .random(in: 4...12) * Self.parallax(depth),
            depth: depth,
            blurLevel: Self.blurLevel(forDepth: depth)
        )
    }

    /// Off the bottom goes back to a random spot just above the top.
    /// Off either side comes in from the other side. The margin covers the
    /// blur halo so flakes never pop in or out visibly.
    private func wrap(_ flake: inout Snowflake) {
        let margin = flake.size * SnowSprites.drawScale / 2
        if flake.position.y > area.height + margin {
            flake.position.y = -margin
            flake.position.x = .random(in: 0...area.width)
        }
        if flake.position.x < -margin {
            flake.position.x += area.width + margin * 2
        } else if flake.position.x > area.width + margin {
            flake.position.x -= area.width + margin * 2
        }
    }
}

/// Flake images rendered once at launch: a soft radial gradient, blurred by
/// increasing amounts. Drawing a pre-blurred image is just a textured quad,
/// far cheaper than running a blur on every flake every frame.
enum SnowSprites {
    static let levelCount = 5
    /// Gaussian blur sigma per level, in sprite pixels.
    private static let blurSigmas: [CGFloat] = [0, 2, 5, 9, 14]
    /// Sprite image size. Big enough that the blurriest level isn't clipped.
    private static let imageSize: CGFloat = 160
    /// Radius of the unblurred dot inside the sprite.
    private static let dotRadius: CGFloat = 32

    /// Multiply a flake's size by this to get the rect to draw the sprite in,
    /// so the dot itself lands at the flake's size and the halo extends beyond it.
    static let drawScale: CGFloat = imageSize / (dotRadius * 2)

    static let images: [CGImage] = {
        guard let dot = makeDot() else { return [] }
        let extent = CGRect(x: 0, y: 0, width: imageSize, height: imageSize)
        let ciContext = CIContext()
        let base = CIImage(cgImage: dot)
        return blurSigmas.compactMap { sigma in
            let blurred = sigma > 0
                ? base.clampedToExtent().applyingGaussianBlur(sigma: Double(sigma)).cropped(to: extent)
                : base
            return ciContext.createCGImage(blurred, from: extent)
        }
    }()

    /// A white dot that is solid in the middle and fades to clear at its edge.
    private static func makeDot() -> CGImage? {
        let pixels = Int(imageSize)
        guard let context = CGContext(
            data: nil, width: pixels, height: pixels,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let gradient = CGGradient(
            colorSpace: CGColorSpaceCreateDeviceRGB(),
            colorComponents: [1, 1, 1, 1,
                              1, 1, 1, 0.6,
                              1, 1, 1, 0],
            locations: [0, 0.45, 1],
            count: 3
        ) else { return nil }

        let center = CGPoint(x: imageSize / 2, y: imageSize / 2)
        context.drawRadialGradient(gradient,
                                   startCenter: center, startRadius: 0,
                                   endCenter: center, endRadius: dotRadius,
                                   options: [])
        return context.makeImage()
    }
}

/// Draws the snow. A TimelineView asks for a new frame on every display
/// refresh, and the Canvas moves and draws all flakes in one pass.
struct SnowOverlay: View {
    let snow: SnowModel

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                snow.update(to: timeline.date, in: size)

                // Resolving is cached by SwiftUI, so this is cheap per frame.
                let sprites = SnowSprites.images.map {
                    context.resolve(Image(decorative: $0, scale: 1))
                }
                guard !sprites.isEmpty else { return }

                for flake in snow.flakes {
                    let sprite = sprites[min(max(flake.blurLevel, 0), sprites.count - 1)]
                    let drawSize = flake.size * SnowSprites.drawScale
                    let rect = CGRect(x: flake.position.x - drawSize / 2,
                                      y: flake.position.y - drawSize / 2,
                                      width: drawSize, height: drawSize)
                    context.opacity = flake.opacity
                    context.draw(sprite, in: rect)
                }
            }
        }
        .allowsHitTesting(false)
    }
}
