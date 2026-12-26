// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "NaadiKit",
    platforms: [.macOS(.v14)],
    products: [.library(name: "NaadiKit", targets: ["NaadiKit"]), .library(name: "NaadiUI", targets: ["NaadiUI"])],
    targets: [
        // Swiss Ephemeris, unmodified. AGPL-3.0, see Sources/CSwissEph/LICENSE.
        .target(name: "CSwissEph", exclude: ["LICENSE", "agpl-3.0.txt"],
                cSettings: [.headerSearchPath("include"), .define("TLSOFF")]),
        .target(name: "NaadiKit", dependencies: ["CSwissEph"], resources: [.copy("Resources/sepl_18.se1"), .copy("Resources/semo_18.se1"), .copy("Resources/library")]),
        .target(name: "NaadiUI", dependencies: ["NaadiKit"], resources: [.copy("Resources/RozhaOne-Regular.ttf"), .copy("Resources/RozhaOne-OFL.txt"),
                            .copy("Resources/NaadiTamilDisplay.ttf"), .copy("Resources/NotoSerifTamil-OFL.txt")]),
        // `swift run naadi-snapshots <folder>` renders every notch page to PNG.
        .executableTarget(name: "naadi-snapshots", dependencies: ["NaadiUI"]),
        // `swift run naadi-check` : the accuracy suite. A plain executable so it
        // runs with the Command Line Tools as well as with Xcode.
        .executableTarget(name: "naadi-check", dependencies: ["NaadiKit"]),
    ]
)
