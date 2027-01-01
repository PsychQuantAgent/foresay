// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "foresay-checks",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "foresay-check", targets: ["foresay-check"])],
    dependencies: [.package(url: "https://github.com/jpsim/Yams.git", from: "6.4.1")],
    targets: [
        .target(name: "ForesayChecks", dependencies: ["Yams"]),
        .executableTarget(name: "foresay-check", dependencies: ["ForesayChecks"]),
        .testTarget(name: "ForesayChecksTests", dependencies: ["ForesayChecks"]),
    ]
)
