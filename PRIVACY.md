# MRZKit and personal data

This page describes what MRZKit does with data, so that you can describe it correctly in your app's privacy information and App Store privacy details.

## What stays on the device

Everything about the document:

- camera frames and photos passed to the scanner,
- the recognised text,
- the scan result (names, document number, dates, and every other field).

MRZKit does not store any of these, does not write them to disk, and does not send them anywhere. They exist in memory while a scan runs and are returned to your app. What your app does with the result afterwards is your responsibility.

## What is sent to the licence server

MRZKit contacts the licence server when it is activated and then at most once an hour while the app is in use. Each request contains only:

| Data | Purpose |
|---|---|
| The serial | Identifies the licence. |
| The app's bundle identifier | The serial is valid only for the apps it was issued for. |
| A random installation identifier | Counts installations against the device limit of the serial. It is created by MRZKit on first use, is not derived from the device, the user or any advertising identifier, and is used for nothing else. |
| SDK version and platform (`ios` or `macos`) | Support and compatibility. |
| Usage counts | How many scans gave a valid reading, an invalid one or none; how many camera frames were looked at; how many valid readings there were per document format; how many scans the licence refused; how often the licence server could not be reached. These are plain numbers collected since the previous request. They contain nothing from any document and are not linked to a person. They show the licence provider where scanning or licensing fails. |

As with any internet request, the server also sees the IP address the request comes from. It is not stored with the licence records.

The server answers with a signed licence token, which MRZKit keeps in the device Keychain together with the installation identifier.

## What MRZKit does not do

- No advertising or tracking, and no third-party analytics. The only statistics are the usage counts listed above.
- No access to contacts, location, photos (other than an image your app hands to it) or any other user data.
- No third-party code or services.

## App Store privacy details

MRZKit itself collects no data linked to the user. Whether you declare the following depends on your own assessment:

- The installation identifier is a random value used for licensing. It corresponds most closely to "Device ID", used for "App Functionality", not linked to the user and not used for tracking.
- The usage counts correspond most closely to "Product Interaction" under "Usage Data", used for "Analytics", not linked to the user and not used for tracking.
