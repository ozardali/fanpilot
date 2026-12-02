// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "FanPilot",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "CSMC", linkerSettings: [.linkedFramework("IOKit")]),
        .target(name: "SMCKit", dependencies: ["CSMC"]),
        .executableTarget(name: "FanPilot", dependencies: ["SMCKit"]),
        .executableTarget(name: "fanpilot-helper", dependencies: ["SMCKit"]),
        .executableTarget(name: "smcprobe", dependencies: ["SMCKit"]),
    ]
)
