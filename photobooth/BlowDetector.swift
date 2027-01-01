import CoreGraphics
import Vision

/// The mouth in one camera frame.
nonisolated struct MouthPose: Sendable {
    /// Center of the lips. Normalized 0...1, origin at the bottom-left of the
    /// unmirrored camera frame, the same space as the hand joints.
    let visionLocation: CGPoint
    let isBlowing: Bool
}

/// Decides when someone is blowing, from the shape of their lips.
///
/// Blowing purses the lips: the mouth gets narrower and taller at once, while
/// staying almost closed. `purse` captures the first two in one number. In
/// test photos it was 0.25 to 0.54 for relaxed mouths and mostly 0.64 to 2
/// for pursed ones.
nonisolated struct BlowDetector {
    /// Purse needed to start a blow...
    var startPurse: CGFloat = 0.60
    /// ...and the purse it ends below. The gap stops flickering.
    var endPurse: CGFloat = 0.54
    /// Mouths open wider than this, as a share of the eye distance, are
    /// talking, laughing or yawning.
    var widestOpening: CGFloat = 0.20
    /// Looks in a row needed to start, so a passing "oo" doesn't count.
    var looksToStart = 3

    private(set) var isBlowing = false
    private var looks = 0

    /// Takes one look at the face and returns whether the person is blowing.
    /// The sizes can be in any unit, as long as it's the same one.
    /// - Parameter opening: Height of the gap between the lips.
    mutating func update(lipWidth: CGFloat, lipHeight: CGFloat, opening: CGFloat, eyeDistance: CGFloat) -> Bool {
        guard lipWidth > 0, eyeDistance > 0 else { return stop() }
        // How round the lips are, divided by how wide they are for this face.
        let purse = (lipHeight / lipWidth) / (lipWidth / eyeDistance)
        guard opening / eyeDistance <= widestOpening,
              purse >= (isBlowing ? endPurse : startPurse) else { return stop() }
        looks += 1
        isBlowing = looks >= looksToStart
        return isBlowing
    }

    /// Call when no face is visible.
    mutating func stop() -> Bool {
        looks = 0
        isBlowing = false
        return false
    }

    /// Measures the lips and eyes of a detected face and updates the detector.
    mutating func mouthPose(of face: VNFaceObservation, imageSize: CGSize) -> MouthPose? {
        guard imageSize.width > 0, imageSize.height > 0,
              let landmarks = face.landmarks,
              let lips = landmarks.outerLips?.pointsInImage(imageSize: imageSize), lips.count > 2,
              let gap = landmarks.innerLips?.pointsInImage(imageSize: imageSize), gap.count > 2,
              let leftEye = landmarks.leftEye?.pointsInImage(imageSize: imageSize),
              let rightEye = landmarks.rightEye?.pointsInImage(imageSize: imageSize),
              let left = Self.center(leftEye), let right = Self.center(rightEye),
              let mouth = Self.center(lips) else {
            _ = stop()
            return nil
        }

        // Measure along and across the line between the eyes, so a tilted head
        // gives the same sizes as an upright one.
        let eyeDistance = hypot(right.x - left.x, right.y - left.y)
        guard eyeDistance > 0 else {
            _ = stop()
            return nil
        }
        let axis = CGVector(dx: (right.x - left.x) / eyeDistance, dy: (right.y - left.y) / eyeDistance)
        func width(_ points: [CGPoint]) -> CGFloat {
            let along = points.map { $0.x * axis.dx + $0.y * axis.dy }
            return along.max()! - along.min()!
        }
        func height(_ points: [CGPoint]) -> CGFloat {
            let across = points.map { $0.y * axis.dx - $0.x * axis.dy }
            return across.max()! - across.min()!
        }

        let blowing = update(lipWidth: width(lips), lipHeight: height(lips),
                             opening: height(gap), eyeDistance: eyeDistance)
        return MouthPose(visionLocation: CGPoint(x: mouth.x / imageSize.width, y: mouth.y / imageSize.height),
                         isBlowing: blowing)
    }

    private static func center(_ points: [CGPoint]) -> CGPoint? {
        guard !points.isEmpty else { return nil }
        let count = CGFloat(points.count)
        return CGPoint(x: points.reduce(0) { $0 + $1.x } / count,
                       y: points.reduce(0) { $0 + $1.y } / count)
    }
}
