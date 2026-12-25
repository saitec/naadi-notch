// swift-tools-version: 5.10
// Builds the whole app with only the Xcode Command Line Tools.
// scripts/build-app.sh drives this; the Xcode project remains the primary build.
import PackageDescription

let package = Package(
    name: "NaadiNotchCLT",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/ChimeHQ/AsyncXPCConnection", exact: "1.3.0"),
        .package(url: "https://github.com/sindresorhus/Defaults", exact: "9.0.6"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "2.4.0"),
        .package(url: "https://github.com/sindresorhus/LaunchAtLogin-Modern", exact: "1.1.0"),
        .package(url: "https://github.com/airbnb/lottie-spm.git", exact: "4.5.2"),
        .package(url: "https://github.com/TheBoredTeam/MacroVisionKit", exact: "0.2.0"),
        .package(url: "https://github.com/Lakr233/SkyLightWindow", exact: "1.0.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.1"),
        .package(url: "https://github.com/siteline/swiftui-introspect", exact: "1.3.0"),
        .package(path: "../../Packages/NaadiKit"),
    ],
    targets: [
        .executableTarget(
            name: "NaadiNotch",
            dependencies: [
                "AsyncXPCConnection", "Defaults", "KeyboardShortcuts", "MacroVisionKit", "SkyLightWindow", "Sparkle",
                .product(name: "NaadiUI", package: "NaadiKit"),
                .product(name: "LaunchAtLogin", package: "LaunchAtLogin-Modern"),
                .product(name: "Lottie", package: "lottie-spm"),
                .product(name: "SwiftUIIntrospect", package: "swiftui-introspect"),
            ],
            path: "Sources/NaadiNotch",
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .executableTarget(name: "BoringNotchXPCHelper", path: "Sources/BoringNotchXPCHelper"),
    ]
)
