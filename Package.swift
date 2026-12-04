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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.6/MRZKit.xcframework.zip",
            checksum: "55c3aa710adaf30e3de93530d5458050bb6df7ca9a775ec0c047494db4f875d3"
        ),
    ]
)
