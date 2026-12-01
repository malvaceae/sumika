// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sumika",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Sumika", targets: ["Sumika"]),
    ],
    targets: [
        .executableTarget(name: "Sumika"),
        .testTarget(name: "SumikaTests", dependencies: ["Sumika"]),
    ],
    swiftLanguageModes: [.v6]
)
