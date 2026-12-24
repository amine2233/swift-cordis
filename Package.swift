// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "swift-cordis",
    platforms: [.macOS(.v14), .iOS(.v17), .tvOS(.v17), .watchOS(.v10)],
    products: [
        .library(name: "Cordis", targets: ["Cordis"]),
        .library(name: "CordisKernel", targets: ["CordisKernel"]),
        .library(name: "CordisLoader", targets: ["CordisLoader"]),
        .library(name: "CordisDiagnostics", targets: ["CordisDiagnostics"]),
        .library(name: "CordisTesting", targets: ["CordisTesting"]),
        .executable(name: "cordis-demo", targets: ["CordisDemo"]),
        .executable(name: "cordis-bench", targets: ["CordisBench"])
    ],
    dependencies: [
        .package(url: "https://github.com/davecom/SwiftGraph.git", from: "4.0.0")
    ],
    targets: [
        .target(name: "CordisKernel"),
        .target(name: "Cordis", dependencies: ["CordisKernel"]),
        .target(name: "CordisLoader", dependencies: ["Cordis"]),
        .target(
            name: "CordisDiagnostics",
            dependencies: ["CordisKernel", .product(name: "SwiftGraph", package: "SwiftGraph")]
        ),
        .target(name: "CordisTesting", dependencies: ["CordisKernel"]),
        .executableTarget(name: "CordisDemo", dependencies: ["Cordis", "CordisDiagnostics"]),
        .executableTarget(name: "CordisBench", dependencies: ["Cordis"]),
        .testTarget(name: "CordisKernelTests", dependencies: ["CordisKernel"]),
        .testTarget(name: "CordisTests", dependencies: ["Cordis", "CordisTesting"]),
        .testTarget(name: "CordisLoaderTests", dependencies: ["CordisLoader"]),
        .testTarget(name: "CordisDiagnosticsTests", dependencies: ["CordisDiagnostics", "CordisTesting"]),
        .testTarget(name: "CordisTestingTests", dependencies: ["CordisTesting"])
    ]
)
