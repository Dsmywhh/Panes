// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Panes",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Panes",
            path: "Sources/Panes",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
