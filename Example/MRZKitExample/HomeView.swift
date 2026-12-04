import ImageIO
import MRZKit
import PhotosUI
import SwiftUI

/// First screen: the scan button and the data of the last scanned document.
struct HomeView: View {
    @State private var result: MRZResult?
    @State private var isScannerPresented = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var isReadingPhoto = false
    @State private var message: String?
    /// A short notice shown over the result and gone by itself after a few seconds.
    @State private var toast: String?

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    ResultView(result: result)
                } else {
                    ContentUnavailableView(
                        "No document scanned",
                        systemImage: "person.text.rectangle",
                        description: Text("Scan a passport or ID card to read its machine readable zone.")
                    )
                }
            }
            .navigationTitle("MRZ Scanner")
            .safeAreaInset(edge: .bottom) { actions }
        }
        .fullScreenCover(isPresented: $isScannerPresented) {
            ScannerView { scanned, nameWasContested in
                result = scanned
                message = nil
                isScannerPresented = false
                // The camera frames disagreed on the name: a notice, not an alert.
                withAnimation { toast = nameWasContested ? "Please double-check the name to make sure it is correct." : nil }
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Label(toast, systemImage: "person.text.rectangle")
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onTapGesture { withAnimation { self.toast = nil } }
                    .accessibilityAddTraits(.isStaticText)
            }
        }
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { withAnimation { toast = nil } }
        }
        .onChange(of: pickedPhoto) { _, item in
            guard let item else { return }
            pickedPhoto = nil
            Task { await read(photo: item) }
        }
        .task { await scanDebugImageIfRequested() }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Button {
                if let problem = HomeView.licenseProblem(MRZLicense.status) {
                    message = problem
                } else {
                    message = nil
                    isScannerPresented = true
                }
            } label: {
                Label("Scan document", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            PhotosPicker(selection: $pickedPhoto, matching: .images) {
                if isReadingPhoto {
                    ProgressView().frame(maxWidth: .infinity)
                } else {
                    Label("Choose photo", systemImage: "photo")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(isReadingPhoto)
        }
        .padding()
        .background(.bar)
    }

    private func read(photo: PhotosPickerItem) async {
        isReadingPhoto = true
        defer { isReadingPhoto = false }
        guard let data = try? await photo.loadTransferable(type: Data.self) else {
            message = "The photo could not be loaded."
            return
        }
        await scan(imageData: data)
    }

    private func scan(imageData: Data) async {
        let outcome = await Task.detached(priority: .userInitiated) { () -> Result<MRZResult?, Error> in
            guard let image = HomeView.decode(imageData) else { return .success(nil) }
            return Result { try MRZScanner().scan(image: image) }
        }.value
        switch outcome {
        case .success(let scanned?):
            result = scanned
            message = nil
        case .success(nil):
            message = "No machine readable zone was found in this photo."
        case .failure:
            message = HomeView.licenseProblem(MRZLicense.status) ?? "The photo could not be scanned."
        }
    }

    /// What to tell the user when the SDK licence does not allow scanning; nil when it does.
    private nonisolated static func licenseProblem(_ status: MRZLicenseStatus) -> String? {
        switch status {
        case .active: return nil
        case .notActivated: return "The scanner is not activated yet. Check the internet connection and try again."
        case .expired: return "The scanner licence has expired. Connect to the internet and reopen the app."
        case .revoked: return "The scanner licence is no longer valid."
        case .clockSetBack: return "The date on this device looks wrong. Correct it and try again."
        @unknown default: return "The scanner licence could not be checked."
        }
    }

    /// Decodes at a size that keeps MRZ text sharp without holding a full-resolution bitmap.
    private nonisolated static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3000,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Debug builds can scan an image file at launch (`MRZ_DEBUG_IMAGE=/path`),
    /// which makes the photo flow testable in the Simulator without the picker.
    private func scanDebugImageIfRequested() async {
        #if DEBUG
        guard let path = ProcessInfo.processInfo.environment["MRZ_DEBUG_IMAGE"],
              let data = FileManager.default.contents(atPath: path) else { return }
        await scan(imageData: data)
        #endif
    }
}

#Preview {
    HomeView()
}
