// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LinkDirector",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "LinkDirector", path: "Sources/LinkDirector"),
        .testTarget(name: "LinkDirectorTests", dependencies: ["LinkDirector"], path: "Tests/LinkDirectorTests"),
    ]
)
