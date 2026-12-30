// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "MelismaKit",
    platforms: [.macOS(.v15), .iOS(.v18), .tvOS(.v17)],
    products: [
        .library(name: "MelismaModel", targets: ["MelismaModel"]),
        .library(name: "MelismaKit", targets: ["MelismaKit"]),
        .library(name: "MelismaFormats", targets: ["MelismaFormats"]),
        .library(name: "MelismaBackground", targets: ["MelismaBackground"]),
    ],
    targets: [
        .target(name: "MelismaModel", resources: [.copy("PrivacyInfo.xcprivacy")]),
        .target(name: "MelismaTTML", dependencies: ["MelismaModel"]),
        .target(name: "MelismaKit", dependencies: ["MelismaModel", "MelismaTTML"], resources: [.copy("Shaders"), .copy("PrivacyInfo.xcprivacy")]),
        .target(name: "MelismaFormats", dependencies: ["MelismaModel", "MelismaTTML"], resources: [.copy("PrivacyInfo.xcprivacy")]),
        .target(name: "MelismaBackground", resources: [.copy("Shaders"), .copy("PrivacyInfo.xcprivacy")]),
    ],
    swiftLanguageModes: [.v5]
)
