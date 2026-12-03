// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "Stud0Gen", platforms: [.macOS(.v14)], products: [.executable(name: "Stud0Gen", targets: ["H3Local"]), .executable(name: "Stud0GenControl", targets: ["Stud0GenControl"])], targets: [.target(name: "H3Core"), .executableTarget(name: "Stud0GenControl", dependencies: ["H3Core"]), .executableTarget(name: "H3Local", dependencies: ["H3Core"]), .testTarget(name: "H3CoreTests", dependencies: ["H3Core"]), .testTarget(name: "H3StudioTests", dependencies: ["H3Local"])], swiftLanguageModes: [.v5])
