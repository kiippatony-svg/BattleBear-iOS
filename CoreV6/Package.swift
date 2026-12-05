// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "BattleBearCore", platforms: [.iOS(.v16)], products: [.library(name: "BattleBearCore", targets: ["BattleBearCore"])], targets: [.target(name: "BattleBearCore"), .testTarget(name: "BattleBearCoreTests", dependencies: ["BattleBearCore"])])
