import AVFoundation
import MRZKit
import UIKit

/// Runs the camera and looks at every frame until it finds an MRZ.
final class CameraScanner: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum State: Equatable {
        case starting
        case scanning
        case denied
        case unavailable
    }

    @Published private(set) var state: State = .starting
    /// True while frames contain something that looks like an MRZ but is not confirmed yet.
    @Published private(set) var isSeeingMRZ = false
    /// A reflection lies on the MRZ of the frames that do not read.
    @Published private(set) var isSeeingGlare = false
    @Published private(set) var hasTorch = false
    @Published var isTorchOn = false {
        didSet { applyTorch() }
    }

    let session = AVCaptureSession()
    /// Called once, on the main queue, with the confirmed reading and whether the
    /// frames disagreed on the name without one winning clearly (ask the user to check it).
    var onResult: ((MRZResult, Bool) -> Void)?

    private let sessionQueue = DispatchQueue(label: "MRZKitExample.camera.session")
    private let frameQueue = DispatchQueue(label: "MRZKitExample.camera.frames")
    private let scanner = MRZScanner()
    private var device: AVCaptureDevice?
    private var isConfigured = false

    // Touched only on `frameQueue`.
    /// Identical frames are needed before a reading is accepted, more of them while
    /// the frames disagree on the name: see `FrameVotes`.
    private var votes = FrameVotes<MRZResult>.forDocuments()
    private var isFinished = false
    private var glareFrames = 0

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted {
                    self?.startSession()
                } else {
                    DispatchQueue.main.async { self?.state = .denied }
                }
            }
        default:
            state = .denied
        }
    }

    func stop() {
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func startSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if !self.isConfigured {
                guard self.configure() else {
                    DispatchQueue.main.async { self.state = .unavailable }
                    return
                }
                self.isConfigured = true
            }
            self.frameQueue.async {
                self.votes.reset()
                self.isFinished = false
                self.glareFrames = 0
            }
            self.session.startRunning()
            let hasTorch = self.device?.hasTorch ?? false
            DispatchQueue.main.async {
                self.hasTorch = hasTorch
                self.state = .scanning
            }
        }
    }

    private func configure() -> Bool {
        // Multi-lens devices switch to the ultra-wide lens for close focus, which
        // matters because a document has to be held near the phone.
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInTripleCamera, .builtInDualWideCamera, .builtInWideAngleCamera],
            mediaType: .video,
            position: .back
        )
        guard let device = discovery.devices.first,
              let input = try? AVCaptureDeviceInput(device: device) else { return false }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = session.canSetSessionPreset(.hd1920x1080) ? .hd1920x1080 : .high
        guard session.canAddInput(input) else { return false }
        session.addInput(input)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        output.setSampleBufferDelegate(self, queue: frameQueue)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90 // portrait, so frames arrive upright
        }

        if (try? device.lockForConfiguration()) != nil {
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
            // Virtual devices start on the ultra-wide lens; begin at the wide lens' field of view.
            if let wide = device.virtualDeviceSwitchOverVideoZoomFactors.first,
               device.deviceType != .builtInWideAngleCamera {
                device.videoZoomFactor = CGFloat(truncating: wide)
            }
            device.unlockForConfiguration()
        }
        self.device = device
        return true
    }

    private func applyTorch() {
        let on = isTorchOn
        sessionQueue.async { [weak self] in
            guard let device = self?.device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
    }

    // MARK: - Frames

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !isFinished, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        // The licence is checked before the camera opens; a frame that cannot be scanned is skipped.
        let report = try? scanner.scanWithReport(pixelBuffer: pixelBuffer)
        let result = report?.result
        // One frame with glare is not worth a message; several in a row are.
        glareFrames = report?.glareOnMRZ == true ? glareFrames + 1 : 0
        let glare = glareFrames >= 3
        DispatchQueue.main.async {
            self.isSeeingMRZ = result != nil
            self.isSeeingGlare = glare
        }
        guard let result else { return }

        guard let decision = votes.add(result) else { return }

        isFinished = true
        DispatchQueue.main.async {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.isTorchOn = false
            self.onResult?(decision.reading, decision.nameWasContested)
        }
        stop()
    }
}

extension FrameVotes where Reading == MRZResult {
    /// Votes on MRZ readings: the number and the dates say which document it is,
    /// and a reading is clean when every check passed and the names look well formed.
    static func forDocuments() -> FrameVotes {
        FrameVotes(
            document: { "\($0.documentNumber)|\($0.birthDate?.isoString ?? "")|\($0.expiryDate?.isoString ?? "")" },
            names: { $0.surname + "|" + $0.givenNames },
            isClean: { $0.isValid && $0.hasWellFormedNames })
    }
}
