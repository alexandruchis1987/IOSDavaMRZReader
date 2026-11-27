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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.2/MRZKit.xcframework.zip",
            checksum: "014ef2d1467992534cadafe5fc61eb768a3129646f20066ab1bf05332f7775dd"
        ),
    ]
)
