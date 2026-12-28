// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CoveDock",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "CoveDock", targets: ["CoveDock"])],
    targets: [
        .executableTarget(name: "CoveDock", dependencies: ["CoveCore", "CoveDesign", "CoveRuntime", "CoveDockKit", "CoveWeather", "CovePlayback"]),
        .target(name: "CoveCore"),
        .target(name: "CoveDesign", dependencies: ["CoveCore"]),
        .target(name: "CoveRuntime", dependencies: ["CoveCore", "CoveDockKit"]),
        .target(name: "CoveDockKit"),
        .target(name: "CoveCalendar"),
        .target(name: "CoveReminders"),
        .target(name: "CoveWeather"),
        .target(name: "CovePlayback"),
        .target(name: "CoveMetrics"),
        .target(name: "CoveDownloads"),
        .target(name: "CoveSearch"),
        .testTarget(name: "MonitorTests", dependencies: ["CovePlayback", "CoveMetrics", "CoveDownloads"]),
        .testTarget(name: "OptionalToolsTests", dependencies: ["CoveReminders", "CoveWeather"]),
        .testTarget(name: "CoveCalendarTests", dependencies: ["CoveCalendar"]),
        .testTarget(name: "CoveDockTests", dependencies: ["CoveCore", "CoveRuntime", "CoveDockKit", "CoveSearch"])
    ],
    swiftLanguageModes: [.v6]
)
