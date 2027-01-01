// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "ietf-rfc-1951",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "IETF RFC 1951", targets: ["IETF RFC 1951"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ietf-rfc", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/binary",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/byte",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/bit", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/huffman", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
    ],
    targets: [
        .target(
            name: "IETF RFC 1951",
            dependencies: [
                .product(name: "IETF RFC", package: "ietf-rfc"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
                .product(
                    name: "Binary",
                    package: "binary"
                ),
                .product(name: "Byte", package: "byte"),
                .product(name: "Bit Pattern", package: "bit"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Huffman", package: "huffman"),
            ]
        ),
        .systemLibrary(
            name: "Zlib Shims",
            providers: [.apt(["zlib1g-dev"])]
        ),
        .testTarget(
            name: "IETF RFC 1951 Tests",
            dependencies: [
                .target(name: "IETF RFC 1951"),
                .target(name: "Zlib Shims", condition: .when(platforms: [.linux, .macOS])),
                .product(name: "Byte", package: "byte"),
                .product(name: "Huffman", package: "huffman"),
                .product(name: "Random", package: "random"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
