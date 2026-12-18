// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "swift-curl",
  platforms: [
    .macOS(.v13),
    .iOS(.v16),
    .tvOS(.v16),
    .watchOS(.v9),
    .visionOS(.v1),
  ],
  products: [
    .library(name: "SwiftCURL", targets: ["SwiftCURL"])
  ],
  traits: [
    .default(enabledTraits: []),
    .trait(name: "URLRequest", description: "Convert Foundation URLRequest values."),
    .trait(name: "HTTPRequest", description: "Convert swift-http-types HTTPRequest values."),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-http-types", from: "1.5.1"),
  ],
  targets: [
    .target(
      name: "SwiftCURL",
      dependencies: [
        .product(
          name: "HTTPTypes",
          package: "swift-http-types",
          condition: .when(traits: ["HTTPRequest"])
        )
      ],
      swiftSettings: [
        .define("SWIFT_CURL_URLREQUEST", .when(traits: ["URLRequest"]))
      ] + strictSettings
    ),
    .testTarget(
      name: "SwiftCURLTests",
      dependencies: [
        "SwiftCURL",
        .product(
          name: "HTTPTypes",
          package: "swift-http-types",
          condition: .when(traits: ["HTTPRequest"])
        )
      ],
      swiftSettings: strictSettings
    ),
  ],
  swiftLanguageModes: [.v6]
)

/// Applied to every first-party target. `strictMemorySafety()` (SE-0458) flags each unsafe construct, which must be
/// marked `unsafe` with its safety invariant; `treatAllWarnings(as:)` (SE-0443) makes every warning an error. The
/// three upcoming features are SE-0335, SE-0409 and SE-0444.
var strictSettings: [SwiftSetting] {
  [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
  ]
}
