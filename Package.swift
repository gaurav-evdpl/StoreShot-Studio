// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StoreShotStudio",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "StoreShotStudio",
            targets: ["StoreShotStudio"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/airbnb/lottie-spm.git",
            from: "4.6.1"
        )
    ],
    targets: [
        .target(
            name: "StoreShotStudio",
            dependencies: [
                .product(name: "Lottie", package: "lottie-spm")
            ],
            path: "StoreShotStudio",
            exclude: ["Data/Persistence/ProjectSchema.swift"],
            resources: [
                .copy("Resources/Animations/ExportConfetti.json"),
                .copy("Resources/Animations/ExportSuccess.json"),
                .copy("Resources/Animations/success.json")
            ]
        ),
        .testTarget(
            name: "StoreShotStudioTests",
            dependencies: ["StoreShotStudio"],
            path: "StoreShotStudioTests"
        )
    ]
)
