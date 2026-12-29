import SwiftUI
import AVFoundation
import AppKit

/// Bridges an AVCaptureVideoPreviewLayer into SwiftUI.
struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> PreviewNSView {
        PreviewNSView(session: session)
    }

    func updateNSView(_ nsView: PreviewNSView, context: Context) {}
}

/// An NSView hosting the preview layer, sized to fill and flipped horizontally.
final class PreviewNSView: NSView {
    private let previewLayer: AVCaptureVideoPreviewLayer

    init(session: AVCaptureSession) {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        // Fill the whole view, cropping edges rather than letterboxing.
        previewLayer.videoGravity = .resizeAspectFill
        // Mirror horizontally like a selfie view. A layer transform works
        // regardless of when the capture connection gets created.
        previewLayer.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))
        layer?.addSublayer(previewLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        // Use bounds and position since frame is undefined with a transform.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.bounds = bounds
        previewLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
        CATransaction.commit()
    }
}
