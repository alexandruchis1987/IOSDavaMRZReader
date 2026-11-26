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
            checksum: "ed22c71c0e9c2e7cf2bfa1a866d9648cd106e1adc8ed3bde1cd379ae43d080f7"
        ),
    ]
)
