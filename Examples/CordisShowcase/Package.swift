// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CordisShowcase",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        // Reusable: build your own pluggable app on these two.
        .library(name: "CordisAppKit", targets: ["CordisAppKit"]),
        .library(name: "CordisAppKitUI", targets: ["CordisAppKitUI"]),
        // The sample app.
        .library(name: "ShowcaseFeatures", targets: ["ShowcaseFeatures"]),
        .executable(name: "ShowcaseApp", targets: ["ShowcaseApp"])
    ],
    dependencies: [
        // `name:` keeps the product references valid whatever the checkout directory is called.
        .package(name: "swift-cordis", path: "../..")
    ],
    targets: [
        .target(
            name: "CordisAppKit",
            dependencies: [.product(name: "Cordis", package: "swift-cordis")]
        ),
        .target(name: "CordisAppKitUI", dependencies: ["CordisAppKit"]),
        .target(name: "ShowcaseFeatures", dependencies: ["CordisAppKit", "CordisAppKitUI"]),
        .executableTarget(name: "ShowcaseApp", dependencies: ["ShowcaseFeatures"]),
        .testTarget(
            name: "CordisAppKitTests",
            dependencies: [
                "CordisAppKit",
                .product(name: "Cordis", package: "swift-cordis")
            ]
        ),
        .testTarget(
            name: "ShowcaseFeaturesTests",
            dependencies: [
                "ShowcaseFeatures",
                .product(name: "CordisTesting", package: "swift-cordis")
            ]
        )
    ]
)
