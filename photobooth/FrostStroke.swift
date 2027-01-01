import Foundation

/// Turns the fingertip, which the camera reports about 30 times a second with
/// some shake and the odd missed frame, into one smooth, unbroken wipe.
///
/// The camera only sets where the brush should go. The brush itself glides
/// there on every display frame, leaving evenly spaced dabs along the way.
nonisolated struct FrostStroke {
    /// One round touch of the brush, in view points.
    struct Dab: Equatable {
        var center: CGPoint
        var radius: CGFloat
    }

    /// Seconds the brush trails a slow finger, which irons out the shake...
    var slowLag: TimeInterval = 0.06
    /// ...and a fast one, where keeping up matters more.
    var fastLag: TimeInterval = 0.025
    /// Losing the finger for less than this doesn't break the stroke.
    var patience: TimeInterval = 0.25
    /// A jump longer than this between two looks is another hand, not a swipe.
    var longestSwipe: CGFloat = 500

    private var target: Dab?
    private var brush: Dab?
    private var lastSeen = Date.distantPast
    private var lastStep = Date.distantPast
    /// Distance covered since the last dab.
    private var sinceDab: CGFloat = 0

    /// Call for every camera frame, with nil when the finger isn't visible.
    mutating func aim(at point: CGPoint?, radius: CGFloat, now: Date) {
        guard let point else { return }
        if let target, hypot(point.x - target.center.x, point.y - target.center.y) > longestSwipe {
            brush = nil
        }
        target = Dab(center: point, radius: radius)
        lastSeen = now
    }

    /// Call for every display frame. Returns the dabs to wipe away.
    mutating func advance(now: Date) -> [Dab] {
        defer { lastStep = now }
        guard let target, now.timeIntervalSince(lastSeen) < patience else {
            self.target = nil
            brush = nil
            return []
        }
        guard let start = brush else {
            // A new stroke begins right under the finger.
            brush = target
            sinceDab = 0
            return [target]
        }

        let dx = target.center.x - start.center.x
        let dy = target.center.y - start.center.y
        let gap = hypot(dx, dy)
        let speed = Double(min(gap / max(start.radius, 1), 1))
        let lag = slowLag + (fastLag - slowLag) * speed
        let elapsed = min(max(now.timeIntervalSince(lastStep), 0), 0.05)
        let share = CGFloat(1 - exp(-elapsed / lag))

        let end = Dab(center: CGPoint(x: start.center.x + dx * share, y: start.center.y + dy * share),
                      // The hand size wobbles more than the position, so follow it slower.
                      radius: start.radius + (target.radius - start.radius) * share * 0.3)
        brush = end

        // Evenly spaced, so the edge looks the same at any speed.
        let length = gap * share
        let spacing = max(end.radius * 0.2, 2)
        var dabs: [Dab] = []
        var next = spacing - sinceDab
        while next <= length {
            let progress = next / length
            dabs.append(Dab(center: CGPoint(x: start.center.x + (end.center.x - start.center.x) * progress,
                                            y: start.center.y + (end.center.y - start.center.y) * progress),
                            radius: end.radius))
            next += spacing
        }
        sinceDab = length - (next - spacing)
        return dabs
    }
}
