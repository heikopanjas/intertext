// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Intertext",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "Intertext",
            targets: [
                "IntertextCore",
                "IntertextOrg",
                "IntertextMarkdown",
                "IntertextNormalize",
                "IntertextStyle",
                "IntertextIndex",
                "IntertextReferences",
                "IntertextEditor",
                "IntertextWorkspace",
                "IntertextText",
                "IntertextPresentation",
                "IntertextCode",
                "IntertextHost"
            ]
        )
    ],
    targets: [
        .target(name: "IntertextCore"),
        .target(
            name: "IntertextOrg",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextMarkdown",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextNormalize",
            dependencies: ["IntertextCore", "IntertextOrg", "IntertextMarkdown", "IntertextCode"]
        ),
        .target(
            name: "IntertextStyle",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextIndex",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextReferences",
            dependencies: ["IntertextCore", "IntertextIndex"]
        ),
        .target(
            name: "IntertextEditor",
            dependencies: ["IntertextCore", "IntertextStyle", "IntertextIndex", "IntertextReferences", "IntertextText"]
        ),
        .target(
            name: "IntertextWorkspace",
            dependencies: ["IntertextCore", "IntertextOrg", "IntertextMarkdown", "IntertextNormalize", "IntertextIndex", "IntertextCode"]
        ),
        .target(
            name: "IntertextText",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextPresentation",
            dependencies: ["IntertextCore", "IntertextText", "IntertextOrg", "IntertextMarkdown", "IntertextNormalize", "IntertextStyle", "IntertextCode"]
        ),
        .target(
            name: "IntertextCode",
            dependencies: ["IntertextCore"]
        ),
        .target(
            name: "IntertextHost",
            dependencies: ["IntertextCore", "IntertextText", "IntertextEditor", "IntertextIndex", "IntertextWorkspace", "IntertextCode"]
        ),
        .executableTarget(
            name: "IntertextTextBenchmark",
            dependencies: ["IntertextText", "IntertextCore", "IntertextStyle", "IntertextPresentation", "IntertextOrg", "IntertextMarkdown", "IntertextNormalize"],
            path: "Benchmarks/IntertextTextBenchmark"
        ),
        .testTarget(
            name: "IntertextCoreTests",
            dependencies: ["IntertextCore"]
        ),
        .testTarget(
            name: "IntertextOrgTests",
            dependencies: ["IntertextOrg", "IntertextCore"]
        ),
        .testTarget(
            name: "IntertextMarkdownTests",
            dependencies: ["IntertextMarkdown", "IntertextCore"]
        ),
        .testTarget(
            name: "IntertextNormalizeTests",
            dependencies: ["IntertextNormalize", "IntertextOrg", "IntertextMarkdown", "IntertextCore", "IntertextCode"]
        ),
        .testTarget(
            name: "IntertextStyleTests",
            dependencies: ["IntertextStyle", "IntertextCore", "IntertextNormalize", "IntertextOrg", "IntertextMarkdown"]
        ),
        .testTarget(
            name: "IntertextIndexTests",
            dependencies: ["IntertextIndex", "IntertextCore", "IntertextNormalize", "IntertextOrg", "IntertextMarkdown"]
        ),
        .testTarget(
            name: "IntertextReferencesTests",
            dependencies: ["IntertextReferences", "IntertextIndex", "IntertextCore"]
        ),
        .testTarget(
            name: "IntertextEditorTests",
            dependencies: ["IntertextEditor", "IntertextCore", "IntertextStyle", "IntertextIndex", "IntertextReferences", "IntertextText"]
        ),
        .testTarget(
            name: "IntertextWorkspaceTests",
            dependencies: ["IntertextWorkspace", "IntertextCore", "IntertextIndex", "IntertextCode"]
        ),
        .testTarget(
            name: "IntertextTextTests",
            dependencies: ["IntertextText", "IntertextCore"]
        ),
        .testTarget(
            name: "IntertextPresentationTests",
            dependencies: ["IntertextPresentation", "IntertextCore", "IntertextText", "IntertextStyle", "IntertextCode"]
        ),
        .testTarget(
            name: "IntertextCodeTests",
            dependencies: ["IntertextCode", "IntertextCore"]
        ),
        .testTarget(
            name: "IntertextHostTests",
            dependencies: ["IntertextHost", "IntertextCore", "IntertextText", "IntertextEditor", "IntertextIndex", "IntertextWorkspace"]
        )
    ],
    swiftLanguageModes: [.v6]
)
