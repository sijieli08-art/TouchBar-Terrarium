// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeepRun",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "KeepRunCore", targets: ["KeepRunCore"]),
        .executable(name: "KeepRun", targets: ["KeepRun"]),
        .executable(name: "KeepRunAvatar", targets: ["KeepRunAvatar"])
    ],
    targets: [
        .target(
            name: "KeepRunCore",
            path: "Sources/KeepRun",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Network"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "KeepRun",
            dependencies: ["KeepRunCore"],
            path: "Sources/KeepRunApp"
        ),
        .executableTarget(
            name: "KeepRunAvatar",
            path: "Sources/KeepRunAvatar"
        ),
        .executableTarget(
            name: "KeepRunSelfTest",
            dependencies: ["KeepRunCore"],
            path: "Sources/KeepRunSelfTest"
        )
    ]
)
