import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import Observation

/// Shared look of the frost, so the screen and the saved photos match.
nonisolated enum FrostStyle {
    /// Opacity of the white base layer where the frost is thickest.
    static let whiteOpacity: CGFloat = 0.85
    /// Opacity of the grain texture drawn over the white.
    static let textureOpacity: CGFloat = 0.54
    /// Mask strength of the frost that's there from the start. Breathing on the
    /// glass builds it up from here to 1, so a breath shows on frosted glass too.
    static let startingThickness: CGFloat = 0.65
    /// Size of one texture tile, in view points.
    static let textureTileSize: CGFloat = 256

    /// A tileable grainy texture made once from blurred gray noise.
    static let texture: CGImage? = {
        let tileRect = CGRect(x: 0, y: 0, width: textureTileSize, height: textureTileSize)
        guard let noise = CIFilter.randomGenerator().outputImage else { return nil }

        let gray = CIFilter.colorControls()
        gray.inputImage = noise.cropped(to: tileRect)
        gray.saturation = 0
        gray.brightness = 0.2
        guard let grayNoise = gray.outputImage else { return nil }

        let softened = grayNoise
            .clampedToExtent()
            .applyingGaussianBlur(sigma: 1.2)
            .cropped(to: tileRect)
        return CIContext().createCGImage(softened, from: tileRect)
    }()
}

/// Owns the frost mask, where opaque means frost is visible and transparent
/// means it has been wiped away. In between is thinner frost. Drawing happens on a background queue.
/// SwiftUI only sees a new snapshot when publishMask() runs.
@Observable
final class FrostModel {
    /// Latest published snapshot of the mask. This is exactly what's on screen.
    private(set) var maskImage: CGImage?

    /// The bitmap and all drawing into it, confined to a background queue.
    /// Stored at half resolution, since the edges are soft anyway.
    @ObservationIgnored private let canvas = FrostMaskCanvas(scale: 0.5)

    /// Fills the whole mask again so the frost covers everything.
    func reset() {
        canvas.reset()
        publishMask()
    }

    /// Clears all the frost, leaving bare glass to breathe on.
    func clear() {
        canvas.clear()
        publishMask()
    }

    /// How far the current breath has spread, in view points, and when it was
    /// last fed. Nil between breaths.
    @ObservationIgnored private var breath: (radius: CGFloat, date: Date)?

    /// Called every camera frame with the mouth's position while the person is
    /// blowing, or nil when they aren't. Frost spreads out from the mouth for
    /// as long as the breath lasts.
    func updateBreath(from mouth: CGPoint?, at date: Date = .now) {
        guard let mouth else {
            breath = nil
            return
        }
        // Capped, so a stall doesn't make the frost jump.
        let elapsed = breath.map { min(date.timeIntervalSince($0.date), 0.1) } ?? 0
        let radius = (breath?.radius ?? 70) + 240 * elapsed
        breath = (radius, date)
        canvas.freeze(at: mouth, radius: radius)
    }

    /// Hands SwiftUI a new mask snapshot, if anything was drawn since the last one.
    /// Call once per display frame, after all of that frame's drawing.
    func publishMask() {
        canvas.snapshotIfChanged { image in
            self.maskImage = image
        }
    }

    @ObservationIgnored private var stroke = FrostStroke()
    @ObservationIgnored private var lastHandSize: CGFloat = 100

    /// Called every camera frame with the hand's points, already converted to
    /// view coordinates. Values are nil when not detected.
    /// - Parameters:
    ///   - indexTip: Index fingertip.
    ///   - handSize: Wrist to middle-finger knuckle distance, in view points.
    func updateWipe(indexTip: CGPoint?, handSize: CGFloat?) {
        if let handSize {
            lastHandSize = handSize
        }
        stroke.aim(at: indexTip, radius: min(max(lastHandSize * 0.4, 15), 80), now: .now)
    }

    /// Called every display frame: moves the wipe along and shows the result.
    func advance() {
        let dabs = stroke.advance(now: .now)
        if !dabs.isEmpty {
            canvas.wipe(dabs)
        }
        publishMask()
    }

    /// Rebuilds the mask bitmap for a new view size, keeping existing wipes
    /// by stretching the old mask into the new one.
    func resize(to size: CGSize) {
        canvas.resize(to: size)
        publishMask()
    }

    /// Draws the frost as it looks on screen, wiped areas included, filling an
    /// empty photo-sized context. PhotoComposer then lays it over the photo.
    /// - Parameter pointsPerPixel: View points per photo pixel.
    func draw(in context: CGContext, rect: CGRect, pointsPerPixel: CGFloat) {
        // 1. Build the layer the same way the overlay view does:
        //    translucent white, then the grain texture on top.
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: FrostStyle.whiteOpacity))
        context.fill(rect)
        if let texture = FrostStyle.texture {
            // One tile is 256 view points on screen.
            let tileSize = FrostStyle.textureTileSize / pointsPerPixel
            context.setAlpha(FrostStyle.textureOpacity)
            context.draw(texture, in: CGRect(x: 0, y: 0, width: tileSize, height: tileSize),
                         byTiling: true)
            context.setAlpha(1)
        }

        // 2. Cut out the wiped areas. destinationIn keeps the frost only where
        //    the mask is opaque. The mask covers the view, and so does the
        //    cropped photo, so it stretches over the full rect.
        if let maskImage {
            context.setBlendMode(.destinationIn)
            context.draw(maskImage, in: rect)
            context.setBlendMode(.normal)
        }
    }
}

/// The mask bitmap and all drawing into it. Every method only enqueues
/// work on a private serial queue, so the main thread never draws or copies
/// pixels. The serial queue keeps operations in order, so a snapshot always
/// includes every wipe queued before it.
nonisolated final class FrostMaskCanvas: @unchecked Sendable {
    private let queue = DispatchQueue(label: "FrostMaskCanvas", qos: .userInteractive)
    private let scale: CGFloat

    // Only touched on `queue`.
    private var context: CGContext?
    private var viewSize: CGSize = .zero
    private var hasChanges = false

    /// Brush used by wipe: fully opaque in the middle, fading to clear at the
    /// edge. Only its alpha matters, because it is drawn with destinationOut.
    private let brush = CGGradient(
        colorSpace: CGColorSpaceCreateDeviceRGB(),
        colorComponents: [1, 1, 1, 1,
                          1, 1, 1, 1,
                          1, 1, 1, 0],
        locations: [0, 0.5, 1],
        count: 3
    )

    init(scale: CGFloat) {
        self.scale = scale
    }

    /// Erases soft-edged circles from the frost.
    func wipe(_ dabs: [FrostStroke.Dab]) {
        queue.async { [self] in
            guard let context, let brush else { return }
            context.saveGState()
            // destinationOut keeps the existing mask but removes alpha wherever
            // the brush is opaque: result = existing * (1 - brushAlpha).
            context.setBlendMode(.destinationOut)
            for dab in dabs {
                context.drawRadialGradient(brush,
                                           startCenter: dab.center, startRadius: 0,
                                           endCenter: dab.center, endRadius: dab.radius,
                                           options: [])
            }
            context.restoreGState()
            hasChanges = true
        }
    }

    /// Thickens the frost in a soft circle, with ice crystals growing at its edge.
    /// Each call adds a little, so the frost builds up over about half a second.
    func freeze(at point: CGPoint, radius: CGFloat) {
        queue.async { [self] in
            guard let context, let brush, radius > 0 else { return }
            context.saveGState()
            context.setAlpha(0.18)
            context.drawRadialGradient(brush,
                                       startCenter: point, startRadius: 0,
                                       endCenter: point, endRadius: radius,
                                       options: [])

            // More crystals as the edge gets longer.
            context.setAlpha(0.8)
            context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.setLineCap(.round)
            for _ in 0..<(2 + Int(radius / 90)) {
                let angle = CGFloat.random(in: 0...(2 * .pi))
                let distance = radius * .random(in: 0.55...0.95)
                addCrystal(to: context,
                           from: CGPoint(x: point.x + cos(angle) * distance,
                                         y: point.y + sin(angle) * distance),
                           angle: angle + .random(in: -0.6...0.6),
                           length: .random(in: 22...60))
            }
            context.restoreGState()
            hasChanges = true
        }
    }

    /// Draws a feather of ice: a stem with pairs of barbs that shrink toward the tip.
    private func addCrystal(to context: CGContext, from start: CGPoint, angle: CGFloat, length: CGFloat) {
        func end(_ origin: CGPoint, _ angle: CGFloat, _ length: CGFloat) -> CGPoint {
            CGPoint(x: origin.x + cos(angle) * length, y: origin.y + sin(angle) * length)
        }
        context.setLineWidth(2)
        context.move(to: start)
        context.addLine(to: end(start, angle, length))
        context.strokePath()

        context.setLineWidth(1.5)
        for step in 1...4 {
            let progress = CGFloat(step) / 5
            let joint = end(start, angle, length * progress)
            for side in [-1.0, 1.0] as [CGFloat] {
                context.move(to: joint)
                context.addLine(to: end(joint, angle + side * .pi / 3, length * 0.35 * (1 - progress * 0.7)))
            }
        }
        context.strokePath()
    }

    func reset() {
        fill(thickness: FrostStyle.startingThickness)
    }

    func clear() {
        fill(thickness: 0)
    }

    private func fill(thickness: CGFloat) {
        queue.async { [self] in
            guard let context else { return }
            context.saveGState()
            context.setBlendMode(.copy)
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: thickness))
            context.fill(CGRect(origin: .zero, size: viewSize))
            context.restoreGState()
            hasChanges = true
        }
    }

    func resize(to size: CGSize) {
        queue.async { [self] in
            guard size.width > 0, size.height > 0, size != viewSize else { return }

            let pixelWidth = max(1, Int((size.width * scale).rounded(.up)))
            let pixelHeight = max(1, Int((size.height * scale).rounded(.up)))
            guard let newContext = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }

            // Copy over the old mask, or start fully frosted.
            let pixelRect = CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight)
            if let oldMask = context?.makeImage() {
                newContext.draw(oldMask, in: pixelRect)
            } else {
                newContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: FrostStyle.startingThickness))
                newContext.fill(pixelRect)
            }

            // Core Graphics puts the origin at the bottom-left in pixels. Flip and
            // scale once so all later drawing uses top-left view points, the same
            // space the hand points arrive in.
            newContext.translateBy(x: 0, y: CGFloat(pixelHeight))
            newContext.scaleBy(x: scale, y: -scale)

            context = newContext
            viewSize = size
            hasChanges = true
        }
    }

    /// If anything changed, copies the bitmap into an image on the background
    /// queue and delivers it on the main actor. Does nothing otherwise.
    func snapshotIfChanged(_ deliver: @escaping @MainActor @Sendable (CGImage) -> Void) {
        queue.async { [self] in
            guard hasChanges, let image = context?.makeImage() else { return }
            hasChanges = false
            Task { @MainActor in
                deliver(image)
            }
        }
    }
}

/// A semi-transparent white frost layer, cut out by the FrostModel mask.
struct FrostOverlay: View {
    let frost: FrostModel

    var body: some View {
        ZStack {
            Color.white.opacity(FrostStyle.whiteOpacity)

            if let texture = FrostStyle.texture {
                Image(decorative: texture, scale: 1)
                    .resizable(resizingMode: .tile)
                    .opacity(FrostStyle.textureOpacity)
            }
        }
        .mask {
            if let mask = frost.maskImage {
                Image(decorative: mask, scale: 1)
                    .resizable()
            } else {
                Color.white.opacity(FrostStyle.startingThickness)
            }
        }
        .background {
            // Drives the wipe at the display's pace, not the camera's.
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
                Color.clear.onChange(of: timeline.date) {
                    frost.advance()
                }
            }
        }
        .allowsHitTesting(false)
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            frost.resize(to: newSize)
        }
    }
}
