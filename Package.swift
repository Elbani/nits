// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Nits",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Nits", path: "Sources/Nits")
    ]
)
