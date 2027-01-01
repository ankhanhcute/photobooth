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
        let size = CGSize(width: 1100, height: 760), base = photo(0.55)
        func p(_ t: Double) -> CGPoint { CGPoint(x: 80 + 940 * t, y: 380 + 220 * sin(t * 9)) }
        // Before: one dab per camera frame.
        let old = FrostModel(); old.resize(to: size)
        let c = Mirror(reflecting: old).children.first { $0.label == "canvas" || $0.label == "_canvas" }!.value as! FrostMaskCanvas
        for i in 0...24 { c.wipe([.init(center: p(Double(i) / 24), radius: 45)]) }
        old.publishMask(); spin(0.5)
        png(PhotoComposer.compose(base, viewSize: size, frost: old, snow: nil)!, "a-before")
        let new = FrostModel()
        let w = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = NSHostingView(rootView: FrostOverlay(frost: new).frame(width: 1100, height: 760)); w.makeKeyAndOrderFront(nil); spin(1)
        let t0 = Date()
        while true { let t = Date().timeIntervalSince(t0) / 0.8; if t > 1 { break }
            let n = Int(t * 24)
            new.updateWipe(indexTip: n == 9 ? nil : CGPoint(x: p(t).x + .random(in: -2...2), y: p(t).y + .random(in: -2...2)), handSize: 112); spin(0.033) }
        print("STRIP took", Date().timeIntervalSince(t0)); spin(0.6)
        png(PhotoComposer.compose(base, viewSize: size, frost: new, snow: nil)!, "b-after")
        print("DONE"); exit(0)
    }
}
