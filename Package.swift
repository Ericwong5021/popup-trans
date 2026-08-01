// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "smart-popup",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "smart-popup", targets: ["SmartPopup"])
    ],
    targets: [
        .executableTarget(
            name: "SmartPopup",
            path: "Sources/SmartPopup"
        )
    ]
)
