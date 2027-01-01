import SwiftUI
import AppKit
import Vision
import AVFoundation
import CoreImage

@main enum Harness {
    static func main() {
        var good: [(String, CGFloat, CGFloat)] = []
        for file in try! FileManager.default.contentsOfDirectory(atPath: "/tmp/faces").sorted() {
            guard let img = NSImage(contentsOfFile: "/tmp/faces/\(file)")?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
            let req = VNDetectFaceLandmarksRequest()
            try? VNImageRequestHandler(cgImage: img, orientation: .up).perform([req])
            let size = CGSize(width: img.width, height: img.height)
            guard let f = req.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }), let l = f.landmarks,
                  let lips = l.outerLips?.pointsInImage(imageSize: size), let inner = l.innerLips?.pointsInImage(imageSize: size),
                  let le = l.leftEye?.pointsInImage(imageSize: size), let re = l.rightEye?.pointsInImage(imageSize: size) else { print("STRIP \(file) noface"); continue }
            func c(_ p: [CGPoint]) -> CGPoint { CGPoint(x: p.map(\.x).reduce(0, +) / CGFloat(p.count), y: p.map(\.y).reduce(0, +) / CGFloat(p.count)) }
            let a = c(le), b = c(re), d = hypot(b.x - a.x, b.y - a.y)
            let ax = CGVector(dx: (b.x - a.x) / d, dy: (b.y - a.y) / d)
            func wh(_ p: [CGPoint]) -> (CGFloat, CGFloat) { let u = p.map { $0.x * ax.dx + $0.y * ax.dy }, v = p.map { $0.y * ax.dx - $0.x * ax.dy }; return (u.max()! - u.min()!, v.max()! - v.min()!) }
            let (w, h) = wh(lips), (iw, ih) = wh(inner)
            good.append((file, h / w / (w / d), ih / d)); var det = BlowDetector(); var on = -1
            for i in 0..<30 { if det.mouthPose(of: f, imageSize: size)?.isBlowing == true { on = i; break } }
            print(String(format: "STRIP %@ face=%.0fpx yaw=%.2f pitch=%.2f w/eye=%.2f round=%.2f inner w=%.2f h=%.2f blowAt=%d", file, f.boundingBox.width * size.width, f.yaw?.doubleValue ?? 9, f.pitch?.doubleValue ?? 9, w / d, h / w, iw / d, ih / d, on))
        }
        // Whole pipeline: real frame grabber, real overlay, camera pace.
        func sample(_ f: String) -> CMSampleBuffer {
            let img = NSImage(contentsOfFile: "/tmp/faces/\(f)")!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(nil, img.width, img.height, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pb)
            CIContext().render(CIImage(cgImage: img), to: pb!)
            var fd: CMVideoFormatDescription?; CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pb!, formatDescriptionOut: &fd)
            var t = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: .zero, decodeTimeStamp: .invalid); var sb: CMSampleBuffer?
            CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pb!, formatDescription: fd!, sampleTiming: &t, sampleBufferOut: &sb)
            return sb!
        }
        let size = CGSize(width: 1100, height: 760)
        let blow = good.filter { $0.1 > 0.65 && $0.2 < 0.2 }.prefix(5), calm = good.filter { $0.1 < 0.5 }.prefix(5)
        let q = DispatchQueue(label: "f"), out = AVCaptureVideoDataOutput(), conn = AVCaptureConnection(inputPorts: [], output: out)
        for (f, _, _) in Array(blow) + Array(calm) {
            let g = FrameGrabber(), frost = FrostModel(); g.setTracksMouth(true); frost.clear()
            let w = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: FrostOverlay(frost: frost).frame(width: 1100, height: 760)); w.makeKeyAndOrderFront(nil)
            RunLoop.main.run(until: Date().addingTimeInterval(0.5)); frost.clear()
            var seen = 0, joints = 0, first = -1
            g.onHandPose = { r in Task { @MainActor in
                if r.mouth?.isBlowing == true { seen += 1; if first < 0 { first = r.frameNumber } }; joints += r.joints.count
                frost.updateBreath(from: r.mouth.flatMap { $0.isBlowing ? CGPoint(x: 550, y: 400) : nil }) } }
            let s = sample(f)
            for _ in 0..<40 { q.async { g.captureOutput(out, didOutput: s, from: conn) }; RunLoop.main.run(until: Date().addingTimeInterval(0.04)) }
            RunLoop.main.run(until: Date().addingTimeInterval(1))
            var px = [UInt8](repeating: 0, count: 4)
            let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            if let m = frost.maskImage { c.draw(m.cropping(to: CGRect(x: m.width / 2 - 2, y: m.height / 2 - 2, width: 4, height: 4))!, in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
            print("STRIP pipe \(f) blowingFrames=\(seen) first=\(first) frostAtMouth=\(px[3]) handJoints=\(joints)")
            w.orderOut(nil)
        }
        print("DONE"); exit(0)
    }
}
