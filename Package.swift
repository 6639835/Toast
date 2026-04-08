// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Toast",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "Toast",
            targets: ["Toast"]
        )
    ],
    targets: [
        .target(
            name: "Toast",
            path: "Toast",
            exclude: [
                "Toast.docc"
            ],
            resources: [
                .process("Resources/Localizable.xcstrings")
            ]
        ),
        .testTarget(
            name: "ToastTests",
            dependencies: ["Toast"],
            path: "ToastTests"
        )
    ]
)
