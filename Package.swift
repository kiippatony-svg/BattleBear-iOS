// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "BattleBearIntegration",
    platforms: [.iOS(.v17), .macOS(.v13)],
    dependencies: [.package(path: "CoreV6")],
    targets: [
        .target(name: "BattleBear", dependencies: [.product(name:"BattleBearCore",package:"CoreV6")], path:"Core"),
        .testTarget(name:"BattleBearTests", dependencies:["BattleBear", .product(name:"BattleBearCore",package:"CoreV6")],path:"Tests")
    ]
)
