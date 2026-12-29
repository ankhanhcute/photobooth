import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins
import Observation

/// Shared look of the frost, so the screen and the saved photos match.
enum FrostStyle {
    /// Opacity of the white base layer.
    static let whiteOpacity: CGFloat = 0.55
    /// Opacity of the grain texture drawn over the white.
    static let textureOpacity: CGFloat = 0.35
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
/// means it has been wiped away. Drawing happens on a background queue.
/// SwiftUI only sees a new snapshot when publishMask() runs.
@Observable
final class FrostModel {
    /// Latest published snapshot of the mask. This is exactly what's on screen.
    private(set) var maskImage: CGImage?

    /// The bitmap and all drawing into it, confined to a background queue.
    /// Stored at half resolution, since the edges are soft anyway.
    @ObservationIgnored private let canvas = FrostMaskCanvas(scale: 0.5)

    /// Erases a soft-edged circle from the frost. Point and radius are in view points.
    /// This only queues drawing into the bitmap. The change appears on screen
    /// at the next publishMask().
    func wipe(at point: CGPoint, radius: CGFloat) {
        canvas.wipe(at: point, radius: radius)
    }

    /// Fills the whole mask again so the frost covers everything.
    func reset() {
        canvas.reset()
        publishMask()
    }

    /// Hands SwiftUI a new mask snapshot, if anything was drawn since the last one.
    /// Call once per frame, after all of that frame's wipes.
    func publishMask() {
        canvas.snapshotIfChanged { image in
            self.maskImage = image
        }
    }

    /// Called every camera frame with the first hand's points, already
    /// converted to view coordinates. Values are nil when not detected.
    /// - Parameters:
    ///   - indexTip: Index fingertip.
    ///   - middleTip: Middle fingertip.
    ///   - handSize: Wrist to middle-finger knuckle distance, in view points.
    var prevIndex: CGPoint? = nil
    var lastHandSize: CGFloat = 100

    func updateWipe(indexTip: CGPoint?, middleTip: CGPoint?, handSize: CGFloat?) {   // ← opens
        guard let index = indexTip else {
            prevIndex = nil
            return
        }
        if let newSize = handSize {
            lastHandSize = newSize
        }
        let size = lastHandSize

        let k: CGFloat = 0.4
        let radius = min(max(size * k, 15), 80)

        wipe(at: index, radius: radius)
        prevIndex = index
    }   // ← closes
    /// Rebuilds the mask bitmap for a new view size, keeping existing wipes
    /// by stretching the old mask into the new one.
    func resize(to size: CGSize) {
        canvas.resize(to: size)
        publishMask()
    }

    /// Draws the frost, including wiped areas, over a mirrored camera frame,
    /// so a photo looks like the screen.
    ///
    /// The preview aspect-fills the window, so the edges of the camera frame
    /// are off screen. The photo is cropped to the visible part first, then
    /// the frost is drawn over it at the same scale as on screen.
    /// - Parameters:
    ///   - photo: The mirrored camera frame.
    ///   - viewSize: Size of the camera area on screen, in points.
    func composite(onto photo: CGImage, viewSize: CGSize) -> CGImage? {
        let imageWidth = CGFloat(photo.width)
        let imageHeight = CGFloat(photo.height)
        guard viewSize.width > 0, viewSize.height > 0, imageWidth > 0, imageHeight > 0 else {
            return nil
        }

        // Same aspect-fill scale the preview uses: view points per image pixel.
        let scale = max(viewSize.width / imageWidth, viewSize.height / imageHeight)

        // The visible part of the frame is the view size in image pixels,
        // centered. Cropping is symmetric, so mirroring doesn't affect it.
        let visibleWidth = viewSize.width / scale
        let visibleHeight = viewSize.height / scale
        let cropRect = CGRect(x: (imageWidth - visibleWidth) / 2,
                              y: (imageHeight - visibleHeight) / 2,
                              width: visibleWidth,
                              height: visibleHeight).integral
        guard let visible = photo.cropping(to: cropRect) else { return nil }

        let width = visible.width
        let height = visible.height
        let fullRect = CGRect(x: 0, y: 0, width: width, height: height)
        let colorSpace = photo.colorSpace ?? CGColorSpaceCreateDeviceRGB()

        func makeContext() -> CGContext? {
            CGContext(data: nil, width: width, height: height,
                      bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }
        guard let photoContext = makeContext(), let frostContext = makeContext() else {
            return nil
        }

        // 1. Build the frost layer the same way the overlay view does:
        //    translucent white, then the grain texture on top.
        frostContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: FrostStyle.whiteOpacity))
        frostContext.fill(fullRect)
        if let texture = FrostStyle.texture {
            // One tile is 256 view points on screen, which is 256 / scale photo pixels.
            let tileSize = FrostStyle.textureTileSize / scale
            frostContext.setAlpha(FrostStyle.textureOpacity)
            frostContext.draw(texture, in: CGRect(x: 0, y: 0, width: tileSize, height: tileSize),
                              byTiling: true)
            frostContext.setAlpha(1)
        }

        // 2. Cut out the wiped areas. destinationIn keeps the frost only where
        //    the mask is opaque. The mask covers the view, and so does the
        //    cropped photo, so it stretches over the full rect.
        if let maskImage {
            frostContext.setBlendMode(.destinationIn)
            frostContext.draw(maskImage, in: fullRect)
        }
        guard let frostLayer = frostContext.makeImage() else { return nil }

        // 3. Photo first, frost over it.
        photoContext.draw(visible, in: fullRect)
        photoContext.draw(frostLayer, in: fullRect)
        return photoContext.makeImage()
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

    func wipe(at point: CGPoint, radius: CGFloat) {
        queue.async { [self] in
            guard let context, let brush, radius > 0 else { return }
            context.saveGState()
            // destinationOut keeps the existing mask but removes alpha wherever
            // the brush is opaque: result = existing * (1 - brushAlpha).
            context.setBlendMode(.destinationOut)
            context.drawRadialGradient(brush,
                                       startCenter: point, startRadius: 0,
                                       endCenter: point, endRadius: radius,
                                       options: [])
            context.restoreGState()
            hasChanges = true
        }
    }

    func reset() {
        queue.async { [self] in
            guard let context else { return }
            context.saveGState()
            context.setBlendMode(.copy)
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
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
                newContext.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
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
                Color.white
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
