// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Sumika",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Sumika", targets: ["Sumika"]),
    ],
    targets: [
        .executableTarget(
            name: "Sumika",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("WebKit"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(
            name: "SumikaTests",
            dependencies: ["Sumika"]
        ),
    ]
)
