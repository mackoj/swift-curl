// swift-tools-version: 6.2
import PackageDescription

let serializationEnabled = Context.environment["SWIFT_SERIALIZATION"] == "1"
#if compiler(<6.4)
  if serializationEnabled {
    fatalError("SWIFT_SERIALIZATION=1 requires Swift 6.4 or newer")
  }
#endif

let serializationPackages: [Package.Dependency] = serializationEnabled
  ? [.package(url: "https://github.com/swiftlang/swift-serialization", .upToNextMinor(from: "0.1.0"))]
  : []
let serializationProducts: [Target.Dependency] = serializationEnabled
  ? [.product(name: "Serialization", package: "swift-serialization", condition: .when(traits: ["Serialization"]))]
  : []
let serializationTestProducts: [Target.Dependency] = serializationEnabled
  ? [.product(name: "SerializationJSON", package: "swift-serialization", condition: .when(traits: ["Serialization"]))]
  : []
let serializationSettings: [SwiftSetting] = serializationEnabled
  ? [.define("SWIFT_CURL_SERIALIZATION_AVAILABLE", .when(traits: ["Serialization"]))]
  : []

let package = Package(
  name: "swift-curl",
  platforms: serializationEnabled ? [
    .macOS("27"), .iOS("27"), .tvOS("27"), .watchOS("27"), .visionOS("27"),
  ] : [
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
    .trait(name: "Serialization", description: "Enable swift-serialization conformances (requires SWIFT_SERIALIZATION=1)."),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-http-types", from: "1.5.1"),
  ] + serializationPackages,
  targets: [
    .target(
      name: "SwiftCURL",
      dependencies: [
        .product(
          name: "HTTPTypes",
          package: "swift-http-types",
          condition: .when(traits: ["HTTPRequest"])
        )
      ] + serializationProducts,
      swiftSettings: [
        .define("SWIFT_CURL_URLREQUEST", .when(traits: ["URLRequest"])),
        .define("SWIFT_CURL_SERIALIZATION", .when(traits: ["Serialization"])),
      ] + serializationSettings + strictSettings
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
      ] + serializationProducts + serializationTestProducts,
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
