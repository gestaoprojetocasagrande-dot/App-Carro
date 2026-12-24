// swift-tools-version:5.9
import PackageDescription

// Lógica pura da App Carro (sem UIKit nem AVFoundation), testável com `swift test`.
let package = Package(
    name: "CarroCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [
        .library(name: "CarroCore", targets: ["CarroCore"]),
    ],
    targets: [
        .target(name: "CarroCore"),
        .testTarget(name: "CarroCoreTests", dependencies: ["CarroCore"]),
    ]
)
