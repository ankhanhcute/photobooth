// AVCaptureSession is safe to start/stop from a background queue, as Apple
// recommends, but isn't marked Sendable yet.
@preconcurrency import AVFoundation
import CoreImage
import Observation
import Vision

/// Owns the AVCaptureSession and handles camera permission, setup, and still grabs.
@Observable
final class CameraManager {
    enum Status {
        case idle
        case running
        case unauthorized
        case unavailable
    }

    /// Current state, used by the UI to decide what to show.
    private(set) var status: Status = .idle

    /// Latest hand joints and mouth from Vision, in Vision's normalized coordinates.
    private(set) var handPose = HandPoseResult.empty

    /// The session the preview layer renders from.
    let session = AVCaptureSession()

    /// startRunning/stopRunning block, so they run off the main thread.
    private let sessionQueue = DispatchQueue(label: "CameraManager.session")
    /// Video frames are delivered on this queue.
    private let frameQueue = DispatchQueue(label: "CameraManager.frames", qos: .userInteractive)
    /// Keeps the most recent video frame so a still can be grabbed instantly.
    private let frameGrabber = FrameGrabber()
    /// Converts frames to CGImages. Creating a context is costly, so reuse one.
    private let ciContext = CIContext()
    private var isConfigured = false

    init() {
        // Vision runs on the frame queue. Hop to the main actor to publish results.
        frameGrabber.onHandPose = { [weak self] result in
            guard let self else { return }
            Task { @MainActor in
                self.handPose = result
            }
        }
    }

    /// Asks for permission if needed, configures the session once, then starts it.
    func start() async {
        guard await requestAccess() else {
            status = .unauthorized
            return
        }

        if !isConfigured {
            guard configureSession() else {
                status = .unavailable
                return
            }
            isConfigured = true
        }

        let session = session
        await withCheckedContinuation { continuation in
            sessionQueue.async {
                if !session.isRunning {
                    session.startRunning()
                }
                continuation.resume()
            }
        }
        status = .running
    }

    /// Stops the camera so the green indicator light turns off.
    func stop() {
        let session = session
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
        status = .idle
        handPose = .empty
    }

    /// Turns mouth tracking on or off. It's only needed while there's frost.
    func setTracksMouth(_ isOn: Bool) {
        frameGrabber.setTracksMouth(isOn)
    }

    /// Returns the latest camera frame as an image, mirrored to match the preview.
    func captureStill() -> CGImage? {
        guard let pixelBuffer = frameGrabber.latestFrame() else { return nil }
        // The raw frame is unmirrored. Flip it horizontally like the preview.
        let image = CIImage(cvPixelBuffer: pixelBuffer).oriented(.upMirrored)
        return ciContext.createCGImage(image, from: image.extent)
    }

    private func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return true
        case .notDetermined:
            // Shows the system prompt using NSCameraUsageDescription.
            return await AVCaptureDevice.requestAccess(for: .video)
        default:
            return false
        }
    }

    /// Connects the default camera to the session and adds a frame output.
    /// Returns false if no camera is usable.
    private func configureSession() -> Bool {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return false
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)

        // Deliver every video frame as a BGRA pixel buffer to the frame grabber.
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(frameGrabber, queue: frameQueue)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        return true
    }
}

/// Receives frames on a background queue, remembers only the newest one,
/// and runs hand pose and mouth detection on the frames.
/// A lock protects the stored frame because it is written on the frame queue
/// and read on the main thread.
nonisolated final class FrameGrabber: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// Called on the frame queue with each frame's hand joints.
    /// Set once by CameraManager before the session starts.
    var onHandPose: (@Sendable (HandPoseResult) -> Void)?

    /// Joints below this confidence are dropped. Low enough to keep a
    /// fingertip that's blurred by a fast swipe.
    private let minimumConfidence: VNConfidence = 0.3

    private let lock = NSLock()
    private var latest: CVPixelBuffer?
    /// Counts analyzed frames. Only touched on the frame queue.
    private var frameNumber = 0

    /// Reused for every frame. Only touched on the frame queue.
    private let handPoseRequest: VNDetectHumanHandPoseRequest = {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 2
        return request
    }()

    private var tracksMouth = false
    private var mouth: MouthPose?
    private var isFindingMouth = false

    /// Faces get their own queue, so looking for one never holds up the hand.
    private let faceQueue = DispatchQueue(label: "CameraManager.face", qos: .userInitiated)
    /// Face detection state. Only touched on the face queue.
    private let faceRequest = VNDetectFaceLandmarksRequest()
    private var blowDetector = BlowDetector()

    func setTracksMouth(_ isOn: Bool) {
        lock.lock()
        defer { lock.unlock() }
        tracksMouth = isOn
        if !isOn { mouth = nil }
    }

    func latestFrame() -> CVPixelBuffer? {
        lock.lock()
        defer { lock.unlock() }
        return latest
    }

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lock.lock()
        latest = pixelBuffer
        // Every other frame is plenty for a breath. Skip it if the last look
        // is still going, so they never pile up.
        let findsMouth = tracksMouth && !isFindingMouth && frameNumber.isMultiple(of: 2)
        if findsMouth { isFindingMouth = true }
        lock.unlock()

        if findsMouth {
            nonisolated(unsafe) let frame = pixelBuffer
            faceQueue.async { [self] in
                let found = detectMouth(in: frame)
                lock.lock()
                mouth = tracksMouth ? found : nil
                isFindingMouth = false
                lock.unlock()
            }
        }
        detectHands(in: pixelBuffer)
    }

    /// Runs Vision synchronously on the frame queue. While this runs, newer
    /// frames are dropped by the output, so detection never piles up.
    private func detectHands(in pixelBuffer: CVPixelBuffer) {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up)
        let imageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer),
                               height: CVPixelBufferGetHeight(pixelBuffer))

        var joints: [HandJoint] = []
        do {
            try handler.perform([handPoseRequest])
            for (handIndex, observation) in (handPoseRequest.results ?? []).enumerated() {
                let points = try observation.recognizedPoints(.all)
                for (name, point) in points where point.confidence > minimumConfidence {
                    joints.append(HandJoint(
                        id: "\(handIndex)-\(name.rawValue.rawValue)",
                        handIndex: handIndex,
                        name: name,
                        visionLocation: point.location
                    ))
                }
            }
        } catch {
            // A failed frame just shows no dots. The next frame tries again.
        }

        frameNumber += 1
        lock.lock()
        let mouth = mouth
        lock.unlock()
        onHandPose?(HandPoseResult(joints: joints, imageSize: imageSize,
                                   frameNumber: frameNumber, mouth: mouth))
    }

    /// Looks at the biggest face, which is the person closest to the camera.
    private func detectMouth(in pixelBuffer: CVPixelBuffer) -> MouthPose? {
        let imageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer),
                               height: CVPixelBufferGetHeight(pixelBuffer))
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up)
        try? handler.perform([faceRequest])
        let biggest = faceRequest.results?.max { $0.boundingBox.width < $1.boundingBox.width }
        guard let biggest else {
            _ = blowDetector.stop()
            return nil
        }
        return blowDetector.mouthPose(of: biggest, imageSize: imageSize)
    }
}
