// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BenefitVoiceNavigator",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "BenefitVoiceNavigator", targets: ["BenefitVoiceNavigatorApp"]),
        .executable(name: "BenefitVoiceNavigatorValidation", targets: ["BenefitVoiceNavigatorValidation"]),
        .executable(name: "BenefitVoiceNavigatorRealtimeCheck", targets: ["BenefitVoiceNavigatorRealtimeCheck"]),
        .library(name: "BenefitVoiceNavigatorCore", targets: ["BenefitVoiceNavigatorCore"])
    ],
    targets: [
        .target(
            name: "BenefitVoiceNavigatorCore",
            path: "Sources/BenefitVoiceNavigatorCore"
        ),
        .executableTarget(
            name: "BenefitVoiceNavigatorApp",
            dependencies: ["BenefitVoiceNavigatorCore"],
            path: "Sources/BenefitVoiceNavigatorApp"
        ),
        .executableTarget(
            name: "BenefitVoiceNavigatorValidation",
            dependencies: ["BenefitVoiceNavigatorCore"],
            path: "Tests/BenefitVoiceNavigatorValidation"
        ),
        .executableTarget(
            name: "BenefitVoiceNavigatorRealtimeCheck",
            dependencies: ["BenefitVoiceNavigatorCore"],
            path: "Tests/BenefitVoiceNavigatorRealtimeCheck"
        )
    ]
)
