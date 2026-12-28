// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Polished",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(
            name: "Polished",
            path: "Sources/Polished",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
