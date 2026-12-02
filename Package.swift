// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "FanPilot",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "CSMC", linkerSettings: [.linkedFramework("IOKit")]),
        .target(name: "SMCKit", dependencies: ["CSMC"]),
        .executableTarget(name: "smcprobe", dependencies: ["SMCKit"]),
    ]
)
