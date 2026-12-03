// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Squid",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "Squid",
            targets: [
                "SquidCore",
                "SquidOrg",
                "SquidMarkdown",
                "SquidNormalize",
                "SquidStyle",
                "SquidIndex",
                "SquidReferences",
                "SquidEditor",
                "SquidWorkspace",
                "SquidText",
                "SquidPresentation",
                "SquidCode",
                "SquidHost"
            ]
        )
    ],
    targets: [
        .target(name: "SquidCore"),
        .target(
            name: "SquidOrg",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidMarkdown",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidNormalize",
            dependencies: ["SquidCore", "SquidOrg", "SquidMarkdown", "SquidCode"]
        ),
        .target(
            name: "SquidStyle",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidIndex",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidReferences",
            dependencies: ["SquidCore", "SquidIndex"]
        ),
        .target(
            name: "SquidEditor",
            dependencies: ["SquidCore", "SquidStyle", "SquidIndex", "SquidReferences", "SquidText"]
        ),
        .target(
            name: "SquidWorkspace",
            dependencies: ["SquidCore", "SquidOrg", "SquidMarkdown", "SquidNormalize", "SquidIndex", "SquidCode"]
        ),
        .target(
            name: "SquidText",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidPresentation",
            dependencies: ["SquidCore", "SquidText", "SquidOrg", "SquidMarkdown", "SquidNormalize", "SquidStyle", "SquidCode"]
        ),
        .target(
            name: "SquidCode",
            dependencies: ["SquidCore"]
        ),
        .target(
            name: "SquidHost",
            dependencies: ["SquidCore", "SquidText", "SquidEditor", "SquidIndex", "SquidWorkspace", "SquidCode"]
        ),
        .executableTarget(
            name: "SquidTextBenchmark",
            dependencies: ["SquidText", "SquidCore", "SquidStyle", "SquidPresentation", "SquidMarkdown", "SquidNormalize"],
            path: "Benchmarks/SquidTextBenchmark"
        ),
        .testTarget(
            name: "SquidCoreTests",
            dependencies: ["SquidCore"]
        ),
        .testTarget(
            name: "SquidOrgTests",
            dependencies: ["SquidOrg", "SquidCore"]
        ),
        .testTarget(
            name: "SquidMarkdownTests",
            dependencies: ["SquidMarkdown", "SquidCore"]
        ),
        .testTarget(
            name: "SquidNormalizeTests",
            dependencies: ["SquidNormalize", "SquidOrg", "SquidMarkdown", "SquidCore", "SquidCode"]
        ),
        .testTarget(
            name: "SquidStyleTests",
            dependencies: ["SquidStyle", "SquidCore", "SquidNormalize", "SquidOrg", "SquidMarkdown"]
        ),
        .testTarget(
            name: "SquidIndexTests",
            dependencies: ["SquidIndex", "SquidCore", "SquidNormalize", "SquidOrg", "SquidMarkdown"]
        ),
        .testTarget(
            name: "SquidReferencesTests",
            dependencies: ["SquidReferences", "SquidIndex", "SquidCore"]
        ),
        .testTarget(
            name: "SquidEditorTests",
            dependencies: ["SquidEditor", "SquidCore", "SquidStyle", "SquidIndex", "SquidReferences", "SquidText"]
        ),
        .testTarget(
            name: "SquidWorkspaceTests",
            dependencies: ["SquidWorkspace", "SquidCore", "SquidIndex", "SquidCode"]
        ),
        .testTarget(
            name: "SquidTextTests",
            dependencies: ["SquidText", "SquidCore"]
        ),
        .testTarget(
            name: "SquidPresentationTests",
            dependencies: ["SquidPresentation", "SquidCore", "SquidText", "SquidStyle", "SquidCode"]
        ),
        .testTarget(
            name: "SquidCodeTests",
            dependencies: ["SquidCode", "SquidCore"]
        ),
        .testTarget(
            name: "SquidHostTests",
            dependencies: ["SquidHost", "SquidCore", "SquidText", "SquidEditor", "SquidIndex", "SquidWorkspace"]
        )
    ],
    swiftLanguageModes: [.v6]
)
