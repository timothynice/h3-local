// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "H3Local", platforms: [.macOS(.v14)], products: [.executable(name: "H3Local", targets: ["H3Local"])], targets: [.target(name: "H3Core"), .executableTarget(name: "H3Local", dependencies: ["H3Core"]), .testTarget(name: "H3CoreTests", dependencies: ["H3Core"]), .testTarget(name: "H3StudioTests", dependencies: ["H3Local"])], swiftLanguageModes: [.v5])
