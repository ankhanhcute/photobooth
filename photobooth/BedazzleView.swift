import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// The strip with its gems. This exact view is shown on screen (scaled to
/// fit) and rendered to the PNG, so the saved file matches the screen.
struct DecoratedStripView: View {
    let photos: [CGImage]
    let gems: [PlacedGem]

    var body: some View {
        PhotoStripView(photos: photos)
            .overlay(alignment: .topLeading) {
                ZStack(alignment: .topLeading) {
                    ForEach(gems) { gem in
                        GemView(kind: gem.kind, size: gem.size)
                            .rotationEffect(gem.rotation)
                            // Shadows go after the rotation so the light always
                            // comes from above, however the gem is turned.
                            // A tight contact shadow makes it sit on the photo,
                            // and a wider soft one gives it a little height.
                            .shadow(color: .black.opacity(0.4), radius: 0.8, x: 0.4, y: 1)
                            .shadow(color: .black.opacity(0.22), radius: 3, x: 0, y: 2.5)
                            .position(gem.position)
                    }
                }
            }
            // Gems hanging past the edge are trimmed the same on screen and in the PNG.
            .clipped()
    }
}

/// Full-window bedazzle mode, decorated with the mouse or trackpad.
/// White theme: off-white page, frosted white tray and buttons, soft shadows.
struct BedazzleView: View {
    /// Every drag and hover location is measured in this one space, the same
    /// space the layout uses, so pointer points and gem positions line up.
    static let space = "bedazzle"

    let model: BedazzleModel
    let onDone: () -> Void

    @State private var errorMessage: String?
    @State private var eventMonitor: Any?

    var body: some View {
        let layout = model.layout
        let movingID = model.movingID
        // The gem being moved is hidden on the strip while its copy follows the pointer.
        let visibleGems = model.placed.filter { $0.id != movingID }

        ZStack(alignment: .topLeading) {
            // Clean off-white page over the camera, which keeps running behind it.
            Rectangle()
                .fill(Theme.background)

            DecoratedStripView(photos: model.photos, gems: visibleGems)
                .overlay { GlintLayer(gems: visibleGems) }
                .fixedSize()
                // Natural size, measured before scaling.
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { size in
                    model.stripNaturalSize = size
                }
                .scaleEffect(layout.stripScale)
                .position(x: layout.stripRect.midX, y: layout.stripRect.midY)
                // Soft lift off the page: a wide faint shadow plus a tight one for the edge.
                .shadow(color: .black.opacity(0.10), radius: 24, y: 12)
                .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
                .allowsHitTesting(false)

            PlacedGemHandles(model: model)

            GemTrayView(model: model)

            buttons

            DragPreviewLayer(model: model)

            SparkleBurstLayer(bursts: model.bursts)
        }
        .coordinateSpace(.named(Self.space))
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { size in
            model.canvasSize = size
        }
        // Tracks the pointer so right-click, scroll, and pinch know which gem they're over.
        .onContinuousHover(coordinateSpace: .named(Self.space)) { phase in
            switch phase {
            case .active(let location): model.mouseLocation = location
            case .ended: model.mouseLocation = nil
            }
        }
        .onAppear(perform: startEventMonitor)
        .onDisappear(perform: stopEventMonitor)
        .alert("Couldn't Save", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            Button {
                model.undo()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(FrostedPillButtonStyle())
            .disabled(model.placed.isEmpty)

            Button {
                save()
            } label: {
                Label("Save as PNG…", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(PrimaryPillButtonStyle())

            Button("Done", action: onDone)
                .buttonStyle(FrostedPillButtonStyle())
        }
        .font(.system(.body, design: .rounded).bold())
        .frame(maxWidth: .infinity)
        // Clears the window's title bar area.
        .padding(.top, 38)
    }

    /// SwiftUI has no gesture for right-click or scroll wheel, so a local event
    /// monitor sees those events first. If the pointer is over a placed gem,
    /// the model uses the event and it's swallowed. Otherwise it passes through,
    /// so the tray still scrolls.
    private func startEventMonitor() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .scrollWheel, .magnify]) { event in
            // Ignore events in other windows, like the save panel.
            guard event.window?.isMainWindow == true else { return event }
            return model.handle(event) ? nil : event
        }
    }

    private func stopEventMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
    }

    /// Renders the decorated strip at 2x and writes it where the user picks.
    private func save() {
        let renderer = ImageRenderer(content: DecoratedStripView(photos: model.photos, gems: model.placed))
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            errorMessage = "The photo strip couldn't be rendered."
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "PhotoStrip.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Invisible grab areas over each placed gem. They carry the move, rotate,
/// and delete gestures, and stay put during a drag so the gesture isn't lost.
struct PlacedGemHandles: View {
    let model: BedazzleModel

    var body: some View {
        let layout = model.layout
        ZStack(alignment: .topLeading) {
            ForEach(model.placed) { gem in
                // At least 18 pt so even a shrunken gem is easy to grab.
                let diameter = max(18, gem.size * layout.stripScale)
                Color.clear
                    .frame(width: diameter, height: diameter)
                    .contentShape(Circle())
                    .pointerStyle(.grabIdle)
                    .onTapGesture(count: 2) {
                        model.delete(gem.id)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 2, coordinateSpace: .named(BedazzleView.space))
                            .onChanged { value in
                                if case .none = model.drag {
                                    model.beginPlacedDrag(gem.id, at: value.startLocation,
                                                          rotate: NSEvent.modifierFlags.contains(.option))
                                }
                                model.updateDrag(to: value.location)
                            }
                            .onEnded { value in
                                model.endDrag(at: value.location)
                            }
                    )
                    .position(layout.fromStrip(gem.position))
            }
        }
    }
}

/// The gem tray along the bottom: a horizontally scrolling grid.
struct GemTrayView: View {
    let model: BedazzleModel

    var body: some View {
        let layout = model.layout

        ZStack(alignment: .topLeading) {
            FrostedGlass(shape: RoundedRectangle(cornerRadius: 22))
                .frame(width: layout.trayRect.width, height: layout.trayRect.height)
                .position(x: layout.trayRect.midX, y: layout.trayRect.midY)
                .allowsHitTesting(false)

            Text("Drag gems onto the strip ✨  ⌥-drag to rotate · scroll or pinch to resize · double-click or right-click to delete")
                .font(.system(.caption, design: .rounded).bold())
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: layout.trayRect.width - 24)
                .position(x: layout.trayRect.midX, y: layout.trayRect.minY + 15)
                .allowsHitTesting(false)

            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    ForEach(Array(model.trayItems.enumerated()), id: \.offset) { index, kind in
                        TraySlotView(kind: kind, slotSize: layout.slotSize * 0.94, model: model)
                            .position(layout.slotContentCenter(index))
                    }
                }
                .frame(width: layout.contentWidth, height: layout.slotArea.height)
            }
            .frame(width: layout.slotArea.width, height: layout.slotArea.height)
            .position(x: layout.slotArea.midX, y: layout.slotArea.midY)
        }
    }
}

/// One tray gem. Lifts on hover; dragging it pulls out a fresh copy.
struct TraySlotView: View {
    let kind: GemKind
    let slotSize: CGFloat
    let model: BedazzleModel

    @State private var isHovered = false

    var body: some View {
        ZStack {
            // A white dish that turns pastel pink on hover.
            Circle()
                .fill(isHovered ? Theme.blush : Color.white.opacity(0.85))
                .overlay(Circle().strokeBorder(isHovered ? Theme.blushBorder : Color.black.opacity(0.05),
                                               lineWidth: 1))
                .shadow(color: Theme.shadow, radius: 3, y: 1.5)
            // Natural size and aspect ratio, same as on the strip.
            GemView(kind: kind, size: kind.placedSize)
                .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
        }
        .frame(width: slotSize, height: slotSize)
        .scaleEffect(isHovered ? 1.15 : 1)
        .animation(.spring(duration: 0.25, bounce: 0.5), value: isHovered)
        .contentShape(Circle())
        .onHover { isHovered = $0 }
        .pointerStyle(.grabIdle)
        .gesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .named(BedazzleView.space))
                .onChanged { value in
                    if case .none = model.drag {
                        model.beginTrayDrag(kind, at: value.startLocation)
                    }
                    model.updateDrag(to: value.location)
                }
                .onEnded { value in
                    model.endDrag(at: value.location)
                }
        )
    }
}

/// The gem following the pointer while it's dragged. Faded when it's over
/// a spot where dropping would cancel.
struct DragPreviewLayer: View {
    let model: BedazzleModel

    var body: some View {
        let layout = model.layout
        ZStack(alignment: .topLeading) {
            switch model.drag {
            case .placingNew(let kind, let rotation):
                preview(kind: kind, size: kind.placedSize * layout.stripScale,
                        rotation: rotation, center: model.dragLocation, layout: layout)
            case .moving(let id, let grabOffset):
                if let gem = model.placed.first(where: { $0.id == id }) {
                    preview(kind: gem.kind, size: gem.size * layout.stripScale, rotation: gem.rotation,
                            center: CGPoint(x: model.dragLocation.x + grabOffset.width,
                                            y: model.dragLocation.y + grabOffset.height),
                            layout: layout)
                }
            case .none, .rotating:
                EmptyView()
            }
        }
        .allowsHitTesting(false)
    }

    /// Shown at the size it will be once dropped, slightly lifted.
    private func preview(kind: GemKind, size: CGFloat, rotation: Angle,
                         center: CGPoint, layout: BedazzleLayout) -> some View {
        GemView(kind: kind, size: size)
            .rotationEffect(rotation)
            .scaleEffect(1.12)
            .shadow(color: .black.opacity(0.18), radius: 8, y: 7)
            .opacity(layout.stripRect.contains(center) ? 1 : 0.55)
            .position(center)
    }
}

/// Rings of little stars bursting out where a gem lands.
struct SparkleBurstLayer: View {
    let bursts: [SparkleBurst]

    var body: some View {
        if !bursts.isEmpty {
            TimelineView(.animation) { timeline in
                Canvas { context, _ in
                    for burst in bursts {
                        let age = timeline.date.timeIntervalSince(burst.start)
                        guard age >= 0, age < SparkleBurst.duration else { continue }
                        let progress = age / SparkleBurst.duration
                        let eased = 1 - pow(1 - progress, 3)
                        context.opacity = 1 - progress

                        for index in 0..<12 {
                            let isLong = index.isMultiple(of: 2)
                            let angle = burst.spin + Double(index) / 12 * 2 * .pi
                            let distance = 8 + 44 * eased * (isLong ? 1 : 0.65)
                            let point = CGPoint(x: burst.center.x + cos(angle) * distance,
                                                y: burst.center.y + sin(angle) * distance)
                            let radius = (isLong ? 5.5 : 3.5) * (1 - progress * 0.6)
                            context.fill(Sparkle.path(center: point, radius: radius, rotation: progress * 2),
                                         // Rose and the gem's pastel, since white would vanish on white.
                                         with: .color(isLong ? Theme.rose : burst.color))
                        }
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// Now and then, a few placed gems catch the light with a tiny white star.
/// Drawn in the strip's own coordinates, on screen only, not in the PNG.
struct GlintLayer: View {
    let gems: [PlacedGem]

    /// Share of gems that twinkle at all. The rest stay still, which reads
    /// as more natural than everything flashing.
    static let twinklingShare = 0.35

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, _ in
                for gem in gems where gem.glintSeed < Self.twinklingShare {
                    // 0...1 within the twinkling group, for per-gem variety.
                    let seed = gem.glintSeed / Self.twinklingShare
                    // Each gem has its own rhythm: a twinkle every 3 to 8 seconds.
                    let period = 3 + seed * 5
                    let phase = (time + seed * period).truncatingRemainder(dividingBy: period)
                    let twinkleLength = 0.45
                    guard phase < twinkleLength else { continue }

                    let progress = phase / twinkleLength
                    let strength = sin(progress * .pi)
                    let size = gem.size
                    // Somewhere on the gem's upper half, different for each gem.
                    let angle = seed * 2 * .pi
                    let center = CGPoint(x: gem.position.x + cos(angle) * size * 0.22,
                                         y: gem.position.y - size * 0.18)

                    // Tiny: about 4–6 pt at its peak, with a faint halo.
                    let radius = max(3, size * 0.15) * strength
                    let halo = radius * 1.6
                    context.fill(Path(ellipseIn: CGRect(x: center.x - halo, y: center.y - halo,
                                                        width: halo * 2, height: halo * 2)),
                                 with: .radialGradient(Gradient(colors: [.white.opacity(0.5), .white.opacity(0)]),
                                                       center: center, startRadius: 0, endRadius: halo))
                    context.fill(Sparkle.path(center: center, radius: radius,
                                              rotation: progress * .pi / 4),
                                 with: .color(.white))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
