import SwiftUI
import Vision

/// One detected hand joint, still in Vision's coordinate space.
nonisolated struct HandJoint: Identifiable, Sendable {
    let id: String
    /// Which detected hand this joint belongs to, in Vision's result order.
    let handIndex: Int
    let name: VNHumanHandPoseObservation.JointName
    /// Normalized 0...1, origin at the bottom-left of the unmirrored camera frame.
    let visionLocation: CGPoint

    var isIndexTip: Bool { name == .indexTip }
}

/// All joints found in one camera frame, plus that frame's pixel size.
nonisolated struct HandPoseResult: Sendable {
    let joints: [HandJoint]
    let imageSize: CGSize
    /// Increments every frame, so views can react even when joints repeat.
    let frameNumber: Int
    /// The closest face's mouth, or nil when there's no face.
    var mouth: MouthPose?

    static let empty = HandPoseResult(joints: [], imageSize: .zero, frameNumber: 0)

    /// The joint with this name on the given hand, if it was detected.
    func joint(_ name: VNHumanHandPoseObservation.JointName, hand: Int = 0) -> HandJoint? {
        joints.first { $0.handIndex == hand && $0.name == name }
    }
}

/// Draws debug dots for hand joints over the camera preview, and a ring on the
/// mouth that fills in while it counts as blowing.
struct HandPoseOverlay: View {
    let result: HandPoseResult

    var body: some View {
        Canvas { context, size in
            for joint in result.joints {
                let center = Self.viewPoint(
                    fromVision: joint.visionLocation,
                    imageSize: result.imageSize,
                    viewSize: size
                )
                let radius: CGFloat = joint.isIndexTip ? 12 : 4
                let dot = Path(ellipseIn: CGRect(
                    x: center.x - radius, y: center.y - radius,
                    width: radius * 2, height: radius * 2
                ))
                context.fill(dot, with: .color(.pink))
                if joint.isIndexTip {
                    context.stroke(dot, with: .color(.white), lineWidth: 2)
                }
            }
            if let mouth = result.mouth {
                let center = Self.viewPoint(fromVision: mouth.visionLocation,
                                            imageSize: result.imageSize, viewSize: size)
                let ring = Path(ellipseIn: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32))
                if mouth.isBlowing {
                    context.fill(ring, with: .color(.cyan))
                }
                context.stroke(ring, with: .color(.cyan), lineWidth: 3)
            }
        }
        .allowsHitTesting(false)
    }

    /// Converts a Vision point to a point in the mirrored, aspect-filled preview.
    ///
    /// - Parameters:
    ///   - point: Normalized 0...1, origin bottom-left, unmirrored camera frame.
    ///   - imageSize: Pixel size of the camera frame Vision analyzed.
    ///   - viewSize: Size of the view the preview fills.
    /// - Returns: The point in view coordinates, origin top-left.
    static func viewPoint(fromVision point: CGPoint, imageSize: CGSize, viewSize: CGSize) -> CGPoint {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }

        // 1. Mirror and flip, still normalized.
        //    Mirror: the preview is flipped horizontally, so x becomes 1 - x.
        //    Flip: Vision's origin is bottom-left but SwiftUI's is top-left,
        //    so y becomes 1 - y.
        let mirroredX = 1 - point.x
        let flippedY = 1 - point.y

        // 2. Scale to aspect fill. The preview scales the frame by the larger
        //    of the two ratios so it covers the whole view.
        let scale = max(viewSize.width / imageSize.width,
                        viewSize.height / imageSize.height)
        let scaledWidth = imageSize.width * scale
        let scaledHeight = imageSize.height * scale

        // 3. Center. The overflow is cropped equally on both sides, so shift
        //    by half of it. These offsets are zero or negative.
        let offsetX = (viewSize.width - scaledWidth) / 2
        let offsetY = (viewSize.height - scaledHeight) / 2

        return CGPoint(x: mirroredX * scaledWidth + offsetX,
                       y: flippedY * scaledHeight + offsetY)
    }
}
