// swift-tools-version: 6.0
import PackageDescription

// Avo's core, checked out at the pinned commit and patched by build.sh.
let package = Package(
    name: "BodegaAndroid",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "build/avo/host/AvoKit")],
    targets: [
        .executableTarget(name: "BodegaAndroid", dependencies: [
            .product(name: "AvoKit", package: "AvoKit"),
            .product(name: "AvoPackages", package: "AvoKit"),
            .product(name: "AvoADB", package: "AvoKit"),
            .product(name: "AvoDaemonCore", package: "AvoKit"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
