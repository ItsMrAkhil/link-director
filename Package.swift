// swift-tools-version:5.9
import Foundation
import PackageDescription

// The Mac App Store version updates through the App Store, so it leaves Sparkle out.
let appStore = ProcessInfo.processInfo.environment["APPSTORE"] == "1"

let package = Package(
    name: "LinkDirector",
    platforms: [.macOS(.v13)],
    dependencies: appStore ? [] : [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.0"),
    ],
    targets: [
        .executableTarget(name: "LinkDirector",
                          dependencies: appStore ? [] : [.product(name: "Sparkle", package: "Sparkle")],
                          path: "Sources/LinkDirector"),
        .testTarget(name: "LinkDirectorTests", dependencies: ["LinkDirector"], path: "Tests/LinkDirectorTests"),
    ]
)
