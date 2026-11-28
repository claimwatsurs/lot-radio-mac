// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LotRadio",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "LotRadio", targets: ["LotRadio"]),
        .library(name: "LotRadioCore", targets: ["LotRadioCore"]),
    ],
    targets: [
        .target(
            name: "LotRadioCore",
            path: "Sources/LotRadioCore"
        ),
        .executableTarget(
            name: "LotRadio",
            dependencies: ["LotRadioCore"],
            path: "Sources/LotRadio",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AVKit"),
                .linkedFramework("MediaPlayer"),
                .linkedFramework("Network"),
                .linkedFramework("Carbon"),
                .linkedFramework("Combine"),
            ]
        ),
        .testTarget(
            name: "LotRadioCoreTests",
            dependencies: ["LotRadioCore"],
            path: "Tests/LotRadioCoreTests",
            resources: [
                .copy("Fixtures"),
            ]
        ),
    ]
)
