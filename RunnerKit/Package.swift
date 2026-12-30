// swift-tools-version: 6.0
import PackageDescription

// The shared core. The iPhone app, the Watch app and the widget all import it.
// It never imports HealthKit or SwiftUI, so its tests run in seconds.
let package = Package(
    name: "RunnerKit",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "RunnerKit", targets: ["RunnerKit"])],
    targets: [
        .target(name: "RunnerKit"),
        .testTarget(name: "RunnerKitTests", dependencies: ["RunnerKit"]),
    ]
)
