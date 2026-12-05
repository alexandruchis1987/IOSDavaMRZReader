import AVFoundation
import MRZKit
import SwiftUI

/// Full-screen camera that closes itself as soon as an MRZ has been read.
struct ScannerView: View {
    /// The reading, and whether the camera frames disagreed on the name (ask the user to check it).
    let onResult: (MRZResult, Bool) -> Void

    @StateObject private var camera = CameraScanner()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch camera.state {
            case .starting:
                ProgressView().tint(.white)
            case .scanning:
                CameraPreview(session: camera.session).ignoresSafeArea()
                guide
            case .denied:
                notice(
                    "Camera access is off",
                    "Allow camera access in Settings to scan documents.",
                    action: ("Open Settings", { openURL(URL(string: UIApplication.openSettingsURLString)!) })
                )
            case .unavailable:
                notice("No camera available", "Use Choose photo on the previous screen instead.", action: nil)
            }
        }
        .overlay(alignment: .top) { topBar }
        .preferredColorScheme(.dark)
        .onAppear {
            camera.onResult = onResult
            camera.start()
        }
        .onDisappear { camera.stop() }
    }

    private var topBar: some View {
        HStack {
            Button("Cancel") { dismiss() }
            Spacer()
            if camera.hasTorch, camera.state == .scanning {
                Button {
                    camera.isTorchOn.toggle()
                } label: {
                    Image(systemName: camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                }
                .accessibilityLabel(camera.isTorchOn ? "Turn torch off" : "Turn torch on")
            }
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(.white)
        .padding()
    }

    private var guide: some View {
        VStack(spacing: 16) {
            Spacer()
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(camera.isSeeingMRZ ? Color.green : Color.white.opacity(0.9), lineWidth: 3)
                .aspectRatio(1.42, contentMode: .fit) // ID-3 passport page
                .padding(.horizontal, 20)
                .animation(.easeInOut(duration: 0.2), value: camera.isSeeingMRZ)
            Text(camera.isSeeingGlare ? "Glare on the document.\nTilt it slightly."
                : camera.isSeeingMRZ ? "Hold steady…" : "Fit the document in the frame.\nThe lines of <<< must be visible.")
                .font(.callout.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
            Spacer()
        }
    }

    private func notice(_ title: String, _ text: String, action: (String, () -> Void)?) -> some View {
        VStack(spacing: 12) {
            Text(title).font(.title3.weight(.semibold))
            Text(text).multilineTextAlignment(.center).foregroundStyle(.secondary)
            if let action {
                Button(action.0, action: action.1).buttonStyle(.borderedProminent)
            }
        }
        .foregroundStyle(.white)
        .padding(32)
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
