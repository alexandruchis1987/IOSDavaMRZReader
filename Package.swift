// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MRZKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MRZKit", targets: ["MRZKit"]),
    ],
    targets: [
        .binaryTarget(
            name: "MRZKit",
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.5/MRZKit.xcframework.zip",
            checksum: "be559ddb3e6892e18ddb91e041cdce0663699c115f7d72fd9977d5565e810ec4"
        ),
    ]
)
