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
            url: "https://github.com/alexandruchis1987/IOSDavaMRZReader/releases/download/0.9.4/MRZKit.xcframework.zip",
            checksum: "e1ba072d396b1ad2010e6d4c6056f491d2aaff7e3ebc6f800791fc2f070eef09"
        ),
    ]
)
