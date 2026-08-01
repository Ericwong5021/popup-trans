// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "popup-trans",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "popup-trans", targets: ["PopupTrans"])
    ],
    targets: [
        .executableTarget(
            name: "PopupTrans",
            path: "Sources/PopupTrans"
        )
    ]
)
