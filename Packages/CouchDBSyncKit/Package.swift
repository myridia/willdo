// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CouchDBSyncKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "CouchDBSyncKit", targets: ["CouchDBSyncKit"])
    ],
    targets: [
        .target(name: "CouchDBSyncKit")
    ]
)
