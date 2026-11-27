import FirebaseCore
import MRZKit
import SwiftUI

@main
struct MRZKitExampleApp: App {
    /// The MRZKit serial issued for this app's bundle identifier.
    static let licenseSerial = "MRZ-JP5CW-M1407-PH0PS-ZDR0A"

    init() {
        // Crash reporting for this example app (Firebase Crashlytics). It is not
        // part of MRZKit and not needed to use it.
        FirebaseApp.configure()

        // Safe to call at every launch: it only contacts the licence server when
        // this installation holds no valid licence yet. A failure (for example no
        // connection) is retried by the SDK each time the app becomes active.
        Task { try? await MRZLicense.activate(serial: Self.licenseSerial) }
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
    }
}
