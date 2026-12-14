// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DisplayRotator",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "RotatorCore"),
        .target(
            name: "MonitorPanelBridge",
            linkerSettings: [.linkedFramework("Foundation")]
        ),
        .executableTarget(
            name: "DisplayRotator",
            dependencies: ["RotatorCore", "MonitorPanelBridge"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(name: "RotatorCoreTests", dependencies: ["RotatorCore"]),
    ],
    swiftLanguageModes: [.v5]
)
