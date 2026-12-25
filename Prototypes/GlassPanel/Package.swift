// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GlassPanel",
    platforms: [.macOS(.v26)],
    products: [.executable(name: "GlassPanel", targets: ["GlassPanel"])],
    targets: [.executableTarget(name: "GlassPanel")]
)
