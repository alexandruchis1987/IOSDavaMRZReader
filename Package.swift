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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.0/MRZKit.xcframework.zip",
            checksum: "0b01febce37d19e80ca65a1bf929a9ef1fddb53582e7e5f0df4e357519806aff"
        ),
    ]
)
