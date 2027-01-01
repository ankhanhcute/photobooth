import SwiftUI
import Playgrounds
import Vision

struct ContentView: View {
    private static let totalShots = 4

    @State private var camera = CameraManager()
    @State private var isShooting = false
    @State private var countdown: Int?
    @State private var shotNumber = 1
    @State private var flashOpacity = 0.0
    /// Set after the four shots. While set, the bedazzle screen is shown.
    @State private var bedazzle: BedazzleModel?
    @State private var frost = FrostModel()
    @State private var snow = SnowModel()
    /// Remembered between launches.
    @AppStorage("showsFrost") private var showsFrost = true
    @AppStorage("showsSnow") private var showsSnow = true
    /// Set from the View menu, for checking the hand tracking.
    @AppStorage("showsHandDots") private var showsHandDots = false
    /// Where the tracked fingertip was last seen, in Vision's coordinates.
    @State private var lastTip: CGPoint?
    /// Size of the camera area, used to convert hand points to view points.
    @State private var viewSize: CGSize = .zero

    var body: some View {
        ZStack {
            CameraPreviewView(session: camera.session)

            // Frost sits right above the camera, with the falling snow over it.
            if showsFrost {
                FrostOverlay(frost: frost)
            }
            if showsSnow {
                SnowOverlay(snow: snow)
            }

            // Debug dots for detected hand joints, above everything.
            if showsHandDots {
                HandPoseOverlay(result: camera.handPose)
            }

            switch camera.status {
            case .unauthorized:
                statusCard("Camera access is off. Enable it in System Settings > Privacy & Security > Camera.",
                           systemImage: "video.slash")
            case .unavailable:
                statusCard("No camera is available.", systemImage: "video.slash")
            case .idle, .running:
                EmptyView()
            }

            if let countdown {
                CountdownOverlay(number: countdown, shot: shotNumber, totalShots: Self.totalShots)
            }

            // Shown over the camera, which keeps running dimmed behind it.
            if let bedazzle {
                BedazzleView(model: bedazzle) {
                    self.bedazzle = nil
                }
            }

            // White flash shown at the moment each photo is taken.
            Color.white
                .opacity(flashOpacity)
                .allowsHitTesting(false)
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            viewSize = newSize
        }
        .overlay(alignment: .bottom) {
            if !isShooting && bedazzle == nil {
                VStack(spacing: 14) {
                    Button {
                        Task { await takePhotoStrip() }
                    } label: {
                        Label("Start Photo Booth", systemImage: "camera.fill")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(PrimaryPillButtonStyle())
                    .disabled(camera.status != .running)

                    HStack(spacing: 10) {
                        Toggle("Frost", systemImage: "snowflake", isOn: $showsFrost)
                        Toggle("Snow", systemImage: "cloud.snow", isOn: $showsSnow)
                        if showsFrost {
                            Button {
                                frost.reset()
                            } label: {
                                Label("Reset frost", systemImage: "arrow.counterclockwise")
                            }
                            .buttonStyle(FrostedPillButtonStyle())

                            Button {
                                frost.clear()
                            } label: {
                                Label("Clear", systemImage: "wind")
                            }
                            .buttonStyle(FrostedPillButtonStyle())
                            .help("Clear the frost, then blow at the camera to freeze the screen again")
                        }
                    }
                    .toggleStyle(PillToggleStyle())
                    .font(.system(.body, design: .rounded).bold())
                }
                .font(.system(.title3, design: .rounded).bold())
                .padding(.bottom, 28)
            }
        }
        .frame(minWidth: 480, minHeight: 320)
        .ignoresSafeArea()
        .onChange(of: camera.handPose.frameNumber) {
            handleHandPose(camera.handPose)
        }
        .onChange(of: showsFrost, initial: true) {
            camera.setTracksMouth(showsFrost)
            // Switching it back on starts with fresh frost.
            if showsFrost { frost.reset() }
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
    }

    /// Runs four 3-2-1 countdowns, grabbing a frame and flashing at each 0.
    private func takePhotoStrip() async {
        isShooting = true
        defer {
            isShooting = false
            countdown = nil
        }

        var photos: [CGImage] = []
        for shot in 1...Self.totalShots {
            shotNumber = shot
            for number in [3, 2, 1] {
                withAnimation(.smooth(duration: 0.3)) {
                    countdown = number
                }
                try? await Task.sleep(for: .seconds(1))
            }

            withAnimation(.easeOut(duration: 0.15)) {
                countdown = nil
            }
            if let frame = camera.captureStill() {
                // Add the frost and snow as they look on screen right now. If
                // that fails, keep the plain frame rather than losing the shot.
                photos.append(PhotoComposer.compose(frame, viewSize: viewSize,
                                                    frost: showsFrost ? frost : nil,
                                                    snow: showsSnow ? snow : nil) ?? frame)
            }
            flash()

            // Short pause so the flash finishes before the next countdown.
            try? await Task.sleep(for: .milliseconds(800))
        }

        if !photos.isEmpty {
            bedazzle = BedazzleModel(photos: photos)
        }
    }

    /// Converts the hand's key joints to view points and passes them to the
    /// frost and the snow every frame. Missing joints are passed as nil.
    private func handleHandPose(_ result: HandPoseResult) {
        // Vision can swap the order of two hands between frames, so stay with
        // the one whose fingertip is closest to where it was.
        let tips = result.joints.filter(\.isIndexTip)
        func distance(_ joint: HandJoint) -> CGFloat {
            guard let last = lastTip else { return 0 }
            return hypot(joint.visionLocation.x - last.x, joint.visionLocation.y - last.y)
        }
        let tip = tips.min { distance($0) < distance($1) }
        let hand = tip?.handIndex ?? 0
        lastTip = tip?.visionLocation ?? lastTip

        func viewPoint(_ name: VNHumanHandPoseObservation.JointName) -> CGPoint? {
            guard let joint = result.joint(name, hand: hand) else { return nil }
            return HandPoseOverlay.viewPoint(fromVision: joint.visionLocation,
                                             imageSize: result.imageSize,
                                             viewSize: viewSize)
        }

        // Wrist to middle knuckle is a palm length that doesn't change when
        // fingers bend, so it works as an on-screen hand size.
        var handSize: CGFloat?
        if let wrist = viewPoint(.wrist), let knuckle = viewPoint(.middleMCP) {
            handSize = hypot(knuckle.x - wrist.x, knuckle.y - wrist.y)
        }

        let indexTip = viewPoint(.indexTip)
        if showsFrost {
            frost.updateWipe(indexTip: indexTip, handSize: handSize)
            // Blowing grows the frost back from the mouth.
            frost.updateBreath(from: result.mouth.flatMap { mouth in
                guard mouth.isBlowing else { return nil }
                return HandPoseOverlay.viewPoint(fromVision: mouth.visionLocation,
                                                 imageSize: result.imageSize,
                                                 viewSize: viewSize)
            })
        }

        if showsSnow {
            snow.pushSnow(from: indexTip)
        }
    }

    /// A frosted white card for camera problems, readable over any background.
    private func statusCard(_ message: String, systemImage: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.rose)
            Text(message)
                .font(.system(.body, design: .rounded).weight(.medium))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: 360)
        .background(FrostedGlass(shape: RoundedRectangle(cornerRadius: 20)))
    }

    /// Snaps to white quickly, then fades back out.
    private func flash() {
        withAnimation(.linear(duration: 0.05)) {
            flashOpacity = 1
        } completion: {
            withAnimation(.easeOut(duration: 0.5)) {
                flashOpacity = 0
            }
        }
    }
}

#Preview {
    ContentView()
}

#Playground {
    _ = 1 + 2
}
