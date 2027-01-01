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
/// Blowing purses the lips: the mouth gets narrower and rounder. The width is
/// compared with the distance between the eyes, so it doesn't matter how close
/// the person is. Everyone's mouth is different, so the detector also keeps
/// learning how wide this person's mouth is when they aren't blowing.
nonisolated struct BlowDetector {
    /// Lips narrower than this share of their usual width start a blow...
    var startWidth: CGFloat = 0.82
    /// ...and wider than this share end it. The gap stops flickering.
    var endWidth: CGFloat = 0.90
    /// Lip height divided by lip width must be at least this to start.
    /// A closed, relaxed mouth is about 0.35.
    var startRoundness: CGFloat = 0.42
    /// Looks in a row needed to start, so a passing "oo" doesn't count.
    var looksToStart = 3

    /// Usual mouth width divided by eye distance. Starts at a typical value.
    private(set) var usualWidth: CGFloat = 0.80
    private(set) var isBlowing = false
    private var looks = 0

    /// Takes one look at the face and returns whether the person is blowing.
    /// The three sizes can be in any unit, as long as it's the same one.
    mutating func update(lipWidth: CGFloat, lipHeight: CGFloat, eyeDistance: CGFloat) -> Bool {
        guard lipWidth > 0, eyeDistance > 0 else { return stop() }
        let width = lipWidth / eyeDistance
        let share = width / usualWidth

        if isBlowing {
            if share > endWidth { _ = stop() }
        } else if share < startWidth, lipHeight / lipWidth > startRoundness {
            looks += 1
            isBlowing = looks >= looksToStart
        } else {
            looks = 0
            // Follow the relaxed width slowly, within what real faces have.
            usualWidth = min(max(usualWidth + (width - usualWidth) * 0.03, 0.65), 1.0)
        }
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
        let along = lips.map { $0.x * axis.dx + $0.y * axis.dy }
        let across = lips.map { $0.y * axis.dx - $0.x * axis.dy }

        let blowing = update(lipWidth: along.max()! - along.min()!,
                             lipHeight: across.max()! - across.min()!,
                             eyeDistance: eyeDistance)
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
