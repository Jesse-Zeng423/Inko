// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "JessesPad",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "JessesPad", resources: [.copy("Fonts")]),
        .executableTarget(name: "JessesPadApp", dependencies: ["JessesPad"]),
        .testTarget(name: "JessesPadTests", dependencies: ["JessesPad"])
    ]
)
