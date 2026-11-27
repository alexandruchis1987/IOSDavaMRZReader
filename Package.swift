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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.1/MRZKit.xcframework.zip",
            checksum: "4dddbb89443abaddbf1cb2ac39d52e08d0410fcc0370f3052793d6d30abf8b6f"
        ),
    ]
)
