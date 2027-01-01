import SwiftUI
import AppKit
import Observation

/// A gem or sticker stuck on the strip. Position is in the strip's own unscaled
/// points, so it's the same on screen at any window size and in the PNG.
struct PlacedGem: Identifiable, Equatable {
    let id: UUID
    let kind: GemKind
    var position: CGPoint
    var rotation: Angle
    /// Resize factor set by scrolling or pinching. 1 is the gem's natural size.
    var scale: CGFloat = 1
    /// Random 0...1 that sets when and how often this gem twinkles.
    let glintSeed: Double

    /// Longest side on the strip, in strip points.
    var size: CGFloat { kind.placedSize * scale }

    static let scaleRange: ClosedRange<CGFloat> = 0.5...2.5
}

/// What the tray along the bottom is showing.
enum TrayTab: String, CaseIterable, Identifiable {
    case frames = "Frames"
    case stickers = "Stickers"
    case gems = "Gems"

    var id: Self { self }
}

/// What the mouse is doing right now.
enum BedazzleDrag {
    case none
    /// Dragging a fresh copy out of the tray.
    case placingNew(kind: GemKind, rotation: Angle)
    /// Moving a placed gem. The gem stays in the list, hidden, until dropped.
    /// grabOffset keeps the spot you grabbed under the pointer.
    case moving(id: UUID, grabOffset: CGSize)
    /// Option-dragging to rotate a placed gem around its center.
    case rotating(id: UUID, startPointerAngle: Double, startRotation: Angle)
}

/// A short sparkle explosion where a gem was placed. Screen coordinates.
struct SparkleBurst: Identifiable {
    static let duration: TimeInterval = 0.7

    let id = UUID()
    let center: CGPoint
    let color: Color
    let start = Date()
    let spin = Double.random(in: 0...(2 * .pi))
}

/// Where everything sits on the bedazzle screen. Built from the screen size
/// and the strip's natural size, so the view and the hit testing always agree.
struct BedazzleLayout {
    /// Room at the top for the title bar and the buttons.
    static let topBarHeight: CGFloat = 84
    static let trayHeight: CGFloat = 162
    /// Room in the tray for the tabs and the hint.
    static let trayHeaderHeight: CGFloat = 38
    static let margin: CGFloat = 12
    static let trayRows = 2
    /// Slot pitch. Big enough for a 40 pt gem plus hover lift.
    static let maxSlotSize: CGFloat = 52

    let stripScale: CGFloat
    /// The strip's on-screen frame.
    let stripRect: CGRect
    let trayRect: CGRect
    let slotSize: CGFloat
    /// Visible window of the scrolling tray, in screen points.
    let slotArea: CGRect
    /// Full width of the scrolling tray content.
    let contentWidth: CGFloat
    private let gridWidth: CGFloat

    init(canvasSize: CGSize, stripNaturalSize: CGSize, itemCount: Int) {
        let margin = Self.margin
        trayRect = CGRect(x: margin,
                          y: canvasSize.height - Self.trayHeight,
                          width: max(0, canvasSize.width - margin * 2),
                          height: max(0, Self.trayHeight - margin))

        // The strip gets everything between the top bar and the tray, scaled
        // to fit but never blown up more than 1.5x.
        let stripArea = CGRect(x: margin,
                               y: Self.topBarHeight,
                               width: max(0, canvasSize.width - margin * 2),
                               height: max(0, trayRect.minY - margin - Self.topBarHeight))
        if stripNaturalSize.width > 0, stripNaturalSize.height > 0 {
            stripScale = min(stripArea.width / stripNaturalSize.width,
                             stripArea.height / stripNaturalSize.height,
                             1.5)
        } else {
            stripScale = 1
        }
        let shownSize = CGSize(width: stripNaturalSize.width * stripScale,
                               height: stripNaturalSize.height * stripScale)
        stripRect = CGRect(x: stripArea.midX - shownSize.width / 2,
                           y: stripArea.midY - shownSize.height / 2,
                           width: shownSize.width, height: shownSize.height)

        // Tray slots in a horizontally scrolling grid, below the tabs.
        // Filled column by column, so scrolling reveals gems in order.
        let columns = max(1, Int((Double(itemCount) / Double(Self.trayRows)).rounded(.up)))
        slotArea = CGRect(x: trayRect.minX + 10, y: trayRect.minY + Self.trayHeaderHeight,
                          width: max(0, trayRect.width - 20), height: max(0, trayRect.height - Self.trayHeaderHeight - 8))
        slotSize = max(0, min(Self.maxSlotSize, slotArea.height / CGFloat(Self.trayRows)))
        gridWidth = slotSize * CGFloat(columns)
        contentWidth = max(gridWidth, slotArea.width)
    }

    /// Center of tray slot `index` inside the scrolling content.
    func slotContentCenter(_ index: Int) -> CGPoint {
        let column = index / Self.trayRows
        let row = index % Self.trayRows
        let startX = (contentWidth - gridWidth) / 2
        let startY = (slotArea.height - slotSize * CGFloat(Self.trayRows)) / 2
        return CGPoint(x: startX + (CGFloat(column) + 0.5) * slotSize,
                       y: startY + (CGFloat(row) + 0.5) * slotSize)
    }

    /// Screen point to the strip's own unscaled points.
    func toStrip(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - stripRect.minX) / stripScale,
                y: (point.y - stripRect.minY) / stripScale)
    }

    /// Strip point to screen point.
    func fromStrip(_ point: CGPoint) -> CGPoint {
        CGPoint(x: stripRect.minX + point.x * stripScale,
                y: stripRect.minY + point.y * stripScale)
    }
}

/// Runs mouse-and-trackpad bedazzling: dragging gems from the tray onto the
/// strip, moving, rotating, resizing, and deleting them.
/// All points are in the bedazzle screen's coordinate space, top-left origin.
@Observable
final class BedazzleModel {
    let photos: [CGImage]
    /// The design behind the photos.
    var frame = StripFrame.classic
    var trayTab = TrayTab.frames

    /// Decorations in the open tray tab. The frames tab draws its own content.
    var trayItems: [GemKind] {
        switch trayTab {
        case .frames: []
        case .stickers: GemKind.cuteStickers
        case .gems: GemKind.gems
        }
    }

    private(set) var placed: [PlacedGem] = []
    /// The strip as it was last saved, or nil if it never was.
    private var saved: (frameID: String, placed: [PlacedGem])?
    private(set) var drag: BedazzleDrag = .none
    /// Where the pointer is during a drag.
    private(set) var dragLocation: CGPoint = .zero
    private(set) var bursts: [SparkleBurst] = []

    /// Pointer position while hovering, used to aim right-click, scroll, and pinch.
    var mouseLocation: CGPoint?
    /// Set by the view so layout and hit testing match what's drawn.
    var canvasSize: CGSize = .zero
    var stripNaturalSize: CGSize = .zero

    var layout: BedazzleLayout {
        BedazzleLayout(canvasSize: canvasSize, stripNaturalSize: stripNaturalSize,
                       itemCount: trayItems.count)
    }

    /// True until the strip is saved, and again after any change to it.
    var hasUnsavedChanges: Bool {
        guard let saved else { return true }
        return saved.frameID != frame.id || saved.placed != placed
    }

    func markSaved() {
        saved = (frame.id, placed)
    }

    /// The gem being moved, which the strip hides while its copy follows the pointer.
    var movingID: UUID? {
        if case .moving(let id, _) = drag { return id }
        return nil
    }

    /// A few copies of the system Tink sound, so quick placements can overlap.
    @ObservationIgnored private let tinkSounds: [NSSound]
    @ObservationIgnored private var nextTink = 0

    init(photos: [CGImage]) {
        self.photos = photos
        let tink = NSSound(named: NSSound.Name("Tink"))
        tinkSounds = (0..<3).compactMap { _ in tink?.copy() as? NSSound }
    }

    // MARK: Dragging

    /// Starts dragging a new copy of a tray gem. The random tilt is picked now
    /// so the dragged copy already looks the way it will land.
    func beginTrayDrag(_ kind: GemKind, at location: CGPoint) {
        guard case .none = drag else { return }
        drag = .placingNew(kind: kind, rotation: .degrees(.random(in: -15...15)))
        dragLocation = location
    }

    /// Starts moving a placed gem, or rotating it if Option is held.
    func beginPlacedDrag(_ id: UUID, at location: CGPoint, rotate: Bool) {
        guard case .none = drag, let gem = placed.first(where: { $0.id == id }) else { return }
        let center = layout.fromStrip(gem.position)
        if rotate {
            drag = .rotating(id: id,
                             startPointerAngle: atan2(location.y - center.y, location.x - center.x),
                             startRotation: gem.rotation)
        } else {
            drag = .moving(id: id, grabOffset: CGSize(width: center.x - location.x,
                                                       height: center.y - location.y))
        }
        dragLocation = location
    }

    func updateDrag(to location: CGPoint) {
        dragLocation = location
        // Rotating applies live: the gem turns by however far the pointer has
        // swung around the gem's center since the drag began.
        if case .rotating(let id, let startAngle, let startRotation) = drag,
           let index = placed.firstIndex(where: { $0.id == id }) {
            let center = layout.fromStrip(placed[index].position)
            let angle = atan2(location.y - center.y, location.x - center.x)
            placed[index].rotation = startRotation + .radians(angle - startAngle)
        }
    }

    /// Drops whatever is being dragged. Over the strip it lands; anywhere else
    /// it's cancelled.
    func endDrag(at location: CGPoint) {
        defer { drag = .none }
        dragLocation = location
        let layout = layout

        switch drag {
        case .none, .rotating:
            return

        case .placingNew(let kind, let rotation):
            guard layout.stripRect.contains(location) else { return } // Cancelled.
            placed.append(PlacedGem(id: UUID(), kind: kind,
                                    position: layout.toStrip(location),
                                    rotation: rotation,
                                    glintSeed: .random(in: 0...1)))
            celebrate(at: location, kind: kind)

        case .moving(let id, let grabOffset):
            let center = CGPoint(x: location.x + grabOffset.width, y: location.y + grabOffset.height)
            // Cancelled: the gem was never removed, so it simply reappears where it was.
            guard layout.stripRect.contains(center),
                  let index = placed.firstIndex(where: { $0.id == id }) else { return }
            var gem = placed.remove(at: index)
            gem.position = layout.toStrip(center)
            // Re-append so a moved gem sits on top and counts as the latest for Undo.
            placed.append(gem)
            celebrate(at: center, kind: gem.kind)
        }
    }

    // MARK: Editing placed gems

    func delete(_ id: UUID) {
        placed.removeAll { $0.id == id }
    }

    /// Multiplies a gem's size, within limits.
    func resize(_ id: UUID, by factor: CGFloat) {
        guard let index = placed.firstIndex(where: { $0.id == id }) else { return }
        let range = PlacedGem.scaleRange
        placed[index].scale = min(max(placed[index].scale * factor, range.lowerBound), range.upperBound)
    }

    /// Removes the most recently placed gem.
    func undo() {
        _ = placed.popLast()
    }

    // MARK: Trackpad and right-click

    /// Handles right-click, scroll, and pinch aimed at a placed gem.
    /// Returns true if the event was used, so it doesn't also scroll the tray.
    func handle(_ event: NSEvent) -> Bool {
        guard case .none = drag,
              let point = mouseLocation,
              let index = placedGemIndex(at: point) else { return false }
        let id = placed[index].id

        switch event.type {
        case .rightMouseDown:
            delete(id)
        case .magnify:
            // magnification is the change since the last event: +0.1 means 10% bigger.
            resize(id, by: 1 + event.magnification)
        case .scrollWheel:
            // Trackpads send many small precise deltas, mouse wheels a few big
            // ones, so each gets its own sensitivity. Up or away grows the gem.
            let sensitivity: CGFloat = event.hasPreciseScrollingDeltas ? 0.006 : 0.06
            resize(id, by: exp(event.scrollingDeltaY * sensitivity))
        default:
            return false
        }
        return true
    }

    /// Topmost placed gem under a screen point, if any.
    func placedGemIndex(at point: CGPoint) -> Int? {
        let layout = layout
        guard layout.stripRect.contains(point) else { return nil }
        let local = layout.toStrip(point)
        return placed.indices.reversed().first { index in
            let gem = placed[index]
            return hypot(local.x - gem.position.x, local.y - gem.position.y) <= gem.size * 0.6
        }
    }

    // MARK: Effects

    private func celebrate(at point: CGPoint, kind: GemKind) {
        playTink()
        bursts.append(SparkleBurst(center: point, color: kind.sparkleColor))
        // Clear it once it has finished, so the burst layer stops animating.
        Task {
            try? await Task.sleep(for: .seconds(SparkleBurst.duration + 0.1))
            pruneBursts()
        }
    }

    private func playTink() {
        guard !tinkSounds.isEmpty else { return }
        let sound = tinkSounds[nextTink]
        nextTink = (nextTink + 1) % tinkSounds.count
        sound.stop()
        sound.play()
    }

    private func pruneBursts() {
        let now = Date()
        bursts.removeAll { now.timeIntervalSince($0.start) > SparkleBurst.duration }
    }
}
