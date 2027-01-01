import CoreGraphics

/// Builds each photo so it looks like the screen: the visible part of the
/// camera frame, with the frost and snow over it if they're switched on.
enum PhotoComposer {
    /// The preview aspect-fills the window, so the edges of the camera frame
    /// are off screen. The photo is cropped to the visible part first, then
    /// the effects are drawn over it at the same scale as on screen.
    /// - Parameters:
    ///   - photo: The mirrored camera frame.
    ///   - viewSize: Size of the camera area on screen, in points.
    ///   - frost: The frost to draw, or nil when it's switched off.
    ///   - snow: The snow to draw, or nil when it's switched off.
    static func compose(_ photo: CGImage, viewSize: CGSize,
                        frost: FrostModel?, snow: SnowModel?) -> CGImage? {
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
        guard frost != nil || snow != nil else { return visible }

        let fullRect = CGRect(x: 0, y: 0, width: visible.width, height: visible.height)
        let colorSpace = photo.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        func makeContext() -> CGContext? {
            CGContext(data: nil, width: visible.width, height: visible.height,
                      bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        }

        // Same order as the screen: photo, frost, then snow.
        guard let context = makeContext() else { return nil }
        context.draw(visible, in: fullRect)
        if let frost, let layerContext = makeContext() {
            frost.draw(in: layerContext, rect: fullRect, pointsPerPixel: scale)
            if let layer = layerContext.makeImage() {
                context.draw(layer, in: fullRect)
            }
        }
        snow?.draw(in: context, rect: fullRect, pointsPerPixel: scale)
        return context.makeImage()
    }
}
