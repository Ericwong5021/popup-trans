// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Cliky",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Cliky", targets: ["Cliky"])
    ],
    targets: [
        .executableTarget(
            name: "Cliky",
            path: "Sources/SmartPopup"
        )
    ]
)
