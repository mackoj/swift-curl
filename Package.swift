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
  targets: [
    .target(name: "SwiftCURL", swiftSettings: strictSettings),
    .testTarget(
      name: "SwiftCURLTests",
      dependencies: ["SwiftCURL"],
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
