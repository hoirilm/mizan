// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mizan",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Mizan", targets: ["Mizan"])
    ],
    targets: [
        .executableTarget(
            name: "Mizan",
            path: "Sources/Mizan"
        )
    ]
)
