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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.3/MRZKit.xcframework.zip",
            checksum: "75c89a36ad80cdee5b4d0545a0426f0d68c269b63929c472339ba3a6fefc6e71"
        ),
    ]
)
