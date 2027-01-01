import SwiftUI
import AppKit
import Vision
import AVFoundation

@main enum Harness {
    static func main() {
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
            var det = BlowDetector(); var on = -1
            for i in 0..<30 { if det.mouthPose(of: f, imageSize: size)?.isBlowing == true { on = i; break } }
            print(String(format: "STRIP %@ face=%.0fpx yaw=%.2f pitch=%.2f w/eye=%.2f round=%.2f inner w=%.2f h=%.2f blowAt=%d", file, f.boundingBox.width * size.width, f.yaw?.doubleValue ?? 9, f.pitch?.doubleValue ?? 9, w / d, h / w, iw / d, ih / d, on))
        }
        // Whole pipeline: feed one face through the real frame grabber.
        let pick = ProcessInfo.processInfo.environment["PICK"] ?? ""
        _ = pick
        print("DONE"); exit(0)
    }
}
