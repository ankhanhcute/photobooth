import SwiftUI
import AppKit
import Vision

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
        let clear = FrostModel(), full = FrostModel()
        for f in [clear, full] { f.resize(to: size); f.publishMask() }
        clear.clear(); full.wipe(at: CGPoint(x: 800, y: 250), radius: 80)
        spin(0.5)
        let base = photo(0.55), start = Date()
        png(PhotoComposer.compose(base, viewSize: size, frost: full, snow: nil)!, "a-start")
        for i in 0...90 {
            for f in [clear, full] { f.updateBreath(from: CGPoint(x: 550, y: 420), at: start.addingTimeInterval(Double(i) / 30)); f.publishMask() }
            if [15, 45, 90].contains(i) { spin(0.5)
                png(PhotoComposer.compose(base, viewSize: size, frost: clear, snow: nil)!, "b-clear-\(i)")
                png(PhotoComposer.compose(base, viewSize: size, frost: full, snow: nil)!, "c-full-\(i)") }
        }
        let fr = FrostModel()
        shot(ZStack { Image(decorative: base, scale: 1).resizable(); CountdownOverlay(number: 3, shot: 2, totalShots: 4) }, "d-count")
        shot(ZStack { Image(decorative: base, scale: 1).resizable(); FrostOverlay(frost: fr); CountdownOverlay(number: 2, shot: 3, totalShots: 4) }, "d-count-frost")
        shot(ContentView(), "e-main")
        let img = NSImage(contentsOfFile: "/tmp/face.png")!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        let req = VNDetectFaceLandmarksRequest(); var det = BlowDetector(); let t = Date()
        for _ in 0..<20 { try! VNImageRequestHandler(cgImage: img, orientation: .up).perform([req])
            if let f = req.results?.first { let m = det.mouthPose(of: f, imageSize: CGSize(width: img.width, height: img.height)); if det.usualWidth != 0.8 || m == nil { print("STRIP face", m as Any, det.usualWidth) } } else { print("STRIP noface") } }
        print("STRIP ms", Date().timeIntervalSince(t) * 50)
        print("DONE"); exit(0)
    }
}
