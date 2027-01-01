import SwiftUI
import AppKit

@main enum Harness {
    static func png(_ i: CGImage, _ n: String) {
        let r = NSBitmapImageRep(cgImage: i)
        try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "/tmp/out/\(n).png"))
    }
    static func photo(_ h: Double) -> CGImage {
        let r = ImageRenderer(content: ZStack {
            LinearGradient(colors: [Color(hue: h, saturation: 0.45, brightness: 0.6), Color(hue: h + 0.1, saturation: 0.5, brightness: 0.35)], startPoint: .top, endPoint: .bottom)
            Circle().fill(.orange.opacity(0.7)).frame(width: 520)
        }.frame(width: 1920, height: 1080))
        return r.cgImage!
    }
    static func spin(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    static func shot<V: View>(_ v: V, _ n: String) {
        let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1100, height: 760), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        let h = NSHostingView(rootView: v.preferredColorScheme(.light).tint(Theme.rose).frame(width: 1100, height: 760))
        w.isReleasedWhenClosed = false
        w.contentView = h; w.makeKeyAndOrderFront(nil); spin(2)
        let b = h.bitmapImageRepForCachingDisplay(in: h.bounds)!
        h.cacheDisplay(in: h.bounds, to: b)
        try! b.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "/tmp/out/\(n).png"))
        w.orderOut(nil)
    }
    static func main() {
        let app = NSApplication.shared; app.setActivationPolicy(.regular); app.finishLaunching()
        let size = CGSize(width: 1100, height: 760)
        let frost = FrostModel(), snow = SnowModel()
        frost.resize(to: size); frost.wipe(at: CGPoint(x: 300, y: 200), radius: 80); frost.publishMask(); spin(0.5)
        snow.update(to: Date(), in: size); snow.update(to: Date().addingTimeInterval(0.05), in: size)
        // Marker flake near the top left, to check the flip.
        for i in snow.flakes.indices.suffix(4) { snow.flakes[i].position = CGPoint(x: 60 + i % 4 * 50, y: 60) }
        let photos = [PhotoComposer.compose(photo(0.55), viewSize: size, frost: frost, snow: snow)!,
                      PhotoComposer.compose(photo(0.3), viewSize: size, frost: nil, snow: snow)!,
                      PhotoComposer.compose(photo(0.8), viewSize: size, frost: nil, snow: nil)!,
                      PhotoComposer.compose(photo(0.0), viewSize: size, frost: nil, snow: nil)!]
        png(photos[0], "composed")
        let kinds = GemKind.cuteStickers
        var gems: [PlacedGem] = []
        for (i, k) in (kinds + GemKind.gems.prefix(8)).enumerated() {
            gems.append(PlacedGem(id: UUID(), kind: k, position: CGPoint(x: 40 + i % 5 * 55, y: 40 + i / 5 * 62), rotation: .degrees(Double(i % 3) * 8), glintSeed: 1))
        }
        for f in StripFrame.all {
            let r = ImageRenderer(content: DecoratedStripView(photos: photos, design: f, gems: f.id == "pink-dots" ? gems : []))
            r.scale = BedazzleView.exportWidth / PhotoStripView.width
            let i = r.cgImage!; print("STRIP", f.id, i.width, i.height); png(i, "strip-\(f.id)")
        }
        print("ASSETS missing:", kinds.filter { NSImage(named: $0.assetName) == nil }.map(\.assetName))
        let m = BedazzleModel(photos: photos)
        print("UNSAVED", m.hasUnsavedChanges); m.markSaved(); print("SAVED", !m.hasUnsavedChanges)
        m.frame = StripFrame.all[5]; print("CHANGED", m.hasUnsavedChanges)
        shot(BedazzleView(model: m) {}, "ui-frames")
        m.trayTab = .stickers; shot(BedazzleView(model: m) {}, "ui-stickers")
        m.trayTab = .gems; shot(BedazzleView(model: m) {}, "ui-gems")
        shot(ContentView(), "ui-main")
        print("DONE"); exit(0)
    }
}
