// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BudgetGuardCore",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BudgetGuardCore", targets: ["BudgetGuardCore"])
    ],
    targets: [
        .target(
            name: "BudgetGuardCore",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .testTarget(
            name: "BudgetGuardCoreTests",
            dependencies: ["BudgetGuardCore"],
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
    ]
)
