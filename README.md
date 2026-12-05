# MRZKit

Reads the machine readable zone (MRZ) of passports, ID cards and visas from a camera frame or a photo, on the device.

- Passports (TD3), ID cards (TD1, TD2), visas (MRV-A, MRV-B) and the older French ID card.
- Check digits verified; common OCR misreads repaired only when the check digits confirm the repair.
- Images and scan results never leave the device. The only network traffic is the licence check described under [Privacy](#privacy), which also carries anonymous usage counts.
- iOS 17 or later, macOS 14 or later. No dependencies beyond Apple's frameworks.

MRZKit is commercial software. It needs a serial number issued for your app's bundle identifier; see [LICENSE.md](LICENSE.md).

## Install

In Xcode: **File > Add Package Dependencies…**, enter this repository's address, and add the `MRZKit` library to your app target.

In a `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/alexandruchis1987/IOSDavaMRZReader", from: "0.9.6"),
],
targets: [
    .target(name: "YourApp", dependencies: [.product(name: "MRZKit", package: "IOSDavaMRZReader")]),
]
```

## Activate

Call `activate` once at launch with your serial. The serial only works in an app whose bundle identifier it was issued for.

```swift
import MRZKit
import SwiftUI

@main
struct YourApp: App {
    init() {
        Task { try? await MRZLicense.activate(serial: "MRZ-XXXXX-XXXXX-XXXXX-XXXXX") }
    }

    var body: some Scene {
        WindowGroup { ContentView() }
    }
}
```

What to expect:

- **First launch** needs an internet connection once. Until activation succeeds, scanning throws `MRZLicenseError.notActivated`. If the connection fails, the SDK retries each time the app becomes active.
- **After that** the licence is checked on the device before every scan, with no network call. Calling `activate` at every launch is safe: it returns immediately when the installation is already licensed.
- **Renewal** happens in the background when the app becomes active, at most once an hour. Each renewal extends the licence on the device to 10 days from that moment, so an app that goes offline keeps scanning for up to 10 days.
- **Installations** are counted against the device limit of your serial. Reinstalling the app on the same device does not use another place.

To show the state in your own interface, read `MRZLicense.status` (no network):

| Status | Meaning |
|---|---|
| `.notActivated` | Activation has not succeeded yet on this installation. |
| `.active(validUntil:)` | Scanning works. Without any contact with the licence server it keeps working until this date. |
| `.expired` | The licence ended, or the device has been offline for more than 10 days. |
| `.revoked` | The licence server refused the serial. |
| `.clockSetBack` | The device clock is earlier than a time the SDK has already seen. |

`activate` throws an `MRZLicenseError`:

| Error | Meaning |
|---|---|
| `.invalidSerial` | The serial does not exist. |
| `.bundleIdentifierNotAllowed` | The serial was not issued for this app's bundle identifier. |
| `.deviceLimitReached` | The serial is active on as many installations as it allows. |
| `.expired`, `.revoked` | The licence has ended or was withdrawn. |
| `.network` | The licence server could not be reached; retried automatically. |
| `.server(status:)` | The licence server gave an unexpected answer. |
| `.notActivated`, `.clockSetBack` | Thrown by `scan`; see the status table. |

Add `@unknown default` when you switch over these enums: later versions may add cases.

## Scan

`MRZScanner` is a value type with two methods. Both are synchronous and do text recognition, so call them off the main thread. Both return `nil` when no MRZ was found and throw an `MRZLicenseError` when the licence does not allow scanning.

### A photo

```swift
let scanner = MRZScanner()

func read(_ image: CGImage) async throws -> MRZResult? {
    try await Task.detached(priority: .userInitiated) {
        try scanner.scan(image: image)
    }.value
}
```

The photo may be sideways or upside down: all four rotations are tried. About 3,000 pixels on the longer side is plenty; larger images only cost time.

### Camera frames

MRZKit does not include a camera screen. Feed it the frames of your own `AVCaptureSession`:

```swift
func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                   from connection: AVCaptureConnection) {
    guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer),
          let result = try? scanner.scan(pixelBuffer: frame, orientation: .right),
          result.isValid else { return }
    // Hand `result` to the main thread and stop the session.
}
```

`orientation` says how the frame must be turned to be upright; for the back camera of a phone held in portrait without rotating the connection that is `.right`.

### Confirming a reading across frames

A single frame can be misread, so do not accept the first result from video. The snippet above is the bare minimum; for a dependable reading, let several frames agree. The example app does this in `FrameVotes.swift`, a small file without dependencies that you can copy as it is:

```swift
private var votes = FrameVotes<MRZResult>.forDocuments()   // one per scan, used on the frame queue

func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                   from connection: AVCaptureConnection) {
    guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer),
          let result = try? scanner.scan(pixelBuffer: frame, orientation: .right),
          let decision = votes.add(result) else { return }
    // Hand `decision.reading` to the main thread and stop the session.
    // If `decision.nameWasContested` is true, ask the user to check the name.
}
```

What it does:

- **Three identical frames** are needed for a reading that passed all its checks; six for any other reading, which you should show with a warning.
- **Frames that disagree on the name** hold the scan back. The document number and the dates are covered by check digits, the names are not: a filler read as a letter can turn `JORGE ALBERTO` into `JORGEKALBERTO` in some frames and not in others, and every one of those readings is valid. When valid readings of the same document differ in the name, the scan goes on until one name is well ahead (four frames to one, six to two).
- **A name that stays in doubt** is accepted after four seconds all the same, with `nameWasContested` set. Show the user a short notice then, such as "Please double-check the name".

On a document that reads the same in every frame none of this costs time beyond the third frame. It cannot help when every frame carries the same misreading, which is why names that matter should always be shown to the user.

### Telling the user about glare

A reflection on the machine readable zone is the usual reason a document does not read. `scanWithReport` scans like `scan` and also says whether it saw one:

```swift
let report = try scanner.scanWithReport(image: image)          // or scanWithReport(pixelBuffer:orientation:)
if report.glareOnMRZ, report.result?.isValid != true {
    // "Glare on the document. Tilt it slightly."
}
```

`report.result` is what `scan` would have returned. A document can read correctly despite a reflection, so say something only when the result is missing or not valid; on camera frames, wait for a few such frames in a row. For frames, glare is looked for only when the frame did not give a valid reading, and it needs an 8-bit pixel format (the usual 420 bi-planar ones, or BGRA).

The [Example](Example) app has a complete camera screen (`CameraScanner.swift`, `ScannerView.swift`, `FrameVotes.swift`) and a photo picker that you can copy.

## The result

| Property | Type | Content |
|---|---|---|
| `format` | `MRZResult.Format` | `.td1`, `.td2`, `.td3`, `.mrvA`, `.mrvB` or `.frenchID` |
| `documentType` | `String` | Document code, such as `P`, `ID`, `I`, `V` |
| `issuingCountry` | `String` | Three-letter code of the issuing state, such as `ROU` |
| `surname` | `String` | Surname, parts separated by spaces |
| `givenNames` | `String` | Given names, separated by spaces |
| `documentNumber` | `String` | Passport or card number |
| `nationality` | `String` | Three-letter nationality code |
| `birthDate` | `MRZDate?` | Date of birth; `nil` when unreadable or partly unknown |
| `sex` | `MRZResult.Sex` | `.male`, `.female` or `.unspecified` |
| `expiryDate` | `MRZDate?` | Date of expiry; `nil` when unreadable or when the document states none |
| `hasNoExpiry` | `Bool` | `true` when the document states no date of expiry (the field holds fillers only, as on a permanent residence card) |
| `optionalData` | `String` | Optional field; a personal number in many countries |
| `optionalData2` | `String` | Second optional field (TD1 only) |
| `checks` | `[MRZCheck]` | Each check that was made, and whether it passed |
| `isValid` | `Bool` | `true` when every check passed |
| `validCheckCount` | `Int` | How many checks passed |
| `hasWellFormedNames` | `Bool` | `false` when the name field looks misread |
| `nameNeedsChecking` | `Bool` | `true` when a name may hold a misread letter; see below |
| `rawLines` | `[String]` | The MRZ lines as read, after repair |

`MRZDate` has `year`, `month`, `day`, `date` (a `Date` at midnight UTC) and `isoString` (`1987-01-02`). The MRZ holds two-digit years; the SDK resolves the century (a birth date is never in the future; an expiry date is at most 50 years ahead).

Names in an MRZ are transliterated to A–Z and cut off when they do not fit, so they can differ from the printed name. The name field has no check digit: when names matter, show them to the user for confirmation.

`nameNeedsChecking` is a hint for exactly that. Text recognition sometimes reads a filler between two names as a letter, so that `LOPEZ MARTINEZ` comes back as `LOPEZKMARTINEZ`, and every check digit still passes. The flag is set when a word of the names is no known name and holds such a letter (`K`, `C` or `X`). Show a short notice then, such as "Please double-check the name". Three things to know:

- It covers holders of Spanish, French, Italian, British and US nationality; for any other nationality it is always `false`.
- It is a hint, not a verdict: rare and foreign names set it too (on a few in a hundred correct readings), and many misreadings do not.
- It is `false` when every word of the names was found printed elsewhere on the page that was scanned, as on a passport's data page.

The list of names travels inside the framework ([sources](THIRD-PARTY-NOTICES.md)). `MRZScanner.canCheckNames` says whether the SDK found it; it always should.

`checks` lists the checks that were made. An identity card whose second line was read without its last character, the overall check digit, is reported without that check when both optional fields are empty: the three other check digits then cover everything on the card.

A result with `isValid == false` is still returned from `scan(image:)` so that you can show a partial reading; do not rely on its fields.

## Accuracy

Measured with the released code on public datasets of synthetic documents:

| Dataset | Images | Every field correct |
|---|---|---|
| MIDV-2020, flat scans with an MRZ | 400 | 399 |
| MIDV-2020, hand-held photographs with an MRZ | 400 | 367, and 7 more correct except for the name |
| MIDV-2020, documents without an MRZ | 1,800 | no false reading |

Sharp, evenly lit, glare-free images read best. Strong glare across the MRZ, heavy blur and steep angles are the usual reasons for a missing reading.

## Privacy

Scanning is done by Apple's Vision framework on the device. MRZKit never sends an image, a camera frame, or any part of a scan result anywhere.

The licence check sends, to the licence server only:

- the serial,
- the app's bundle identifier,
- a random identifier created for this installation (not derived from the device or the user),
- the SDK version and the platform name (`ios` or `macos`).
- anonymous usage counts: how many scans succeeded, failed or were refused by the licence. Numbers only, with nothing from any document.

It happens at activation and then at most once an hour while the app is in use. See [PRIVACY.md](PRIVACY.md) for wording you can use in your own privacy information.

## Example app

Open `Example/MRZKitExample.xcodeproj`, set your team, change the bundle identifier to the one your serial was issued for, and put the serial in `MRZKitExampleApp.swift`. The app has two buttons: scan with the camera, and choose a photo.

The example reports its own crashes with Firebase Crashlytics, configured by `GoogleService-Info.plist` for the bundle identifier `com.example.MRZKitExample`. This is part of the example only: MRZKit does not contain or need Firebase. If you change the bundle identifier, replace that file with one from your own Firebase project, or remove the `FirebaseApp.configure()` call.

## Troubleshooting

MRZKit writes to the device log. Every line starts with `[MRZKit]`.

- By default it writes only problems: an activation that failed and why, a licence that expired or was revoked, a scan that was refused, a failure of text recognition or of the Keychain.
- With the debug level it writes every step: what was sent to the licence server and what it answered, when the licence is valid until, and for every scan the image size, how much text was found, the document format and which checks failed.

```swift
try? await MRZLicense.activate(serial: "MRZ-XXXXX-XXXXX-XXXXX-XXXXX", logLevel: .debug)
```

When something does not work, activate with `.debug`, run the app from Xcode, reproduce the problem, type `MRZKit` in the filter field of the console, and send us those lines:

```
[MRZKit] activate: MRZKit 0.9.3, ios Version 18.1 (Build 22B83), bundle identifier com.yourcompany.app, serial …XXXXX (27 characters), installation 1c9e02ab
[MRZKit] asking the licence server: v1/activate
[MRZKit] the licence server answered HTTP 403 in 212 ms
[MRZKit] activation failed: the serial …XXXXX (27 characters) was not issued for bundle identifier com.yourcompany.app
[MRZKit] scan refused: the licence is not activated (MRZLicense.activate has not succeeded yet). Further scans are refused without another line until this changes.
```

The log never holds anything read from a document, and of the serial only the last five characters. The debug level writes several lines per scan, so use the default in the build you publish.

## Support

Serials, licence questions and bug reports: open an issue in this repository or use the contact you received with your serial.
