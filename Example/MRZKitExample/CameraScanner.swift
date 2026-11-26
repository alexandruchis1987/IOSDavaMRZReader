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
    @Published private(set) var hasTorch = false
    @Published var isTorchOn = false {
        didSet { applyTorch() }
    }

    let session = AVCaptureSession()
    /// Called once, on the main queue, with the confirmed reading.
    var onResult: ((MRZResult) -> Void)?

    private let sessionQueue = DispatchQueue(label: "MRZKitExample.camera.session")
    private let frameQueue = DispatchQueue(label: "MRZKitExample.camera.frames")
    private let scanner = MRZScanner()
    private var device: AVCaptureDevice?
    private var isConfigured = false

    // Touched only on `frameQueue`.
    private var votes: [MRZResult: Int] = [:]
    private var isFinished = false

    /// A fully check-digit-valid reading must be seen twice; the name line has no
    /// check digit of its own, so agreement between frames is what protects it.
    private let validVotesNeeded = 2
    /// Documents with non-standard check digits, or a name line that keeps reading
    /// badly, are accepted after many identical frames and shown with a warning.
    private let partialVotesNeeded = 6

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
                self.votes = [:]
                self.isFinished = false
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
        let result = try? scanner.scan(pixelBuffer: pixelBuffer)
        DispatchQueue.main.async { self.isSeeingMRZ = result != nil }
        guard let result else { return }

        votes[result, default: 0] += 1
        let isClean = result.isValid && result.hasWellFormedNames
        let needed = isClean ? validVotesNeeded : partialVotesNeeded
        guard votes[result, default: 0] >= needed else { return }

        isFinished = true
        DispatchQueue.main.async {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            self.isTorchOn = false
            self.onResult?(result)
        }
        stop()
    }
}
