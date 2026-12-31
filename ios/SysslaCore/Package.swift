// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SysslaCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "SysslaCore", targets: ["SysslaCore"])],
    targets: [
        .target(name: "SysslaCore"),
        .testTarget(name: "SysslaCoreTests", dependencies: ["SysslaCore"]),
    ]
)
