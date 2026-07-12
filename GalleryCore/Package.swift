// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GalleryCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [
        .library(name: "GalleryCore", targets: ["GalleryCore"])
    ],
    targets: [
        .target(name: "GalleryCore"),
        .testTarget(name: "GalleryCoreTests", dependencies: ["GalleryCore"]),
    ]
)
