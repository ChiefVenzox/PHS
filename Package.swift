// swift-tools-version: 6.0
import PackageDescription
import Foundation
// Linux and CPU builds need no package download. Apple GPU build opts in explicitly.
#if os(macOS)
let useMLX = ProcessInfo.processInfo.environment["PHS_MLX"] == "1"
#else
let useMLX = false
#endif
let package = Package(
    name: "PHS", platforms: [.macOS(.v14)],
    products: [.executable(name: "PHS", targets: ["PHS"])],
    dependencies: useMLX ? [.package(url: "https://github.com/ml-explore/mlx-swift.git", exact: "0.29.1")] : [],
    targets: [.executableTarget(name: "PHS", dependencies: useMLX ? [.product(name: "MLX", package: "mlx-swift")] : [], swiftSettings: useMLX ? [.define("PHS_MLX")] : [])]
)
