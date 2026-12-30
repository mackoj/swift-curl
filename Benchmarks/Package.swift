// swift-tools-version: 6.2
import PackageDescription

let serializationEnabled = Context.environment["SWIFT_SERIALIZATION"] == "1"
let serializationPackages: [Package.Dependency] = serializationEnabled
  ? [.package(url: "https://github.com/swiftlang/swift-serialization", .upToNextMinor(from: "0.1.0"))]
  : []
let serializationProducts: [Target.Dependency] = serializationEnabled
  ? [
    .product(name: "Serialization", package: "swift-serialization"),
    .product(name: "SerializationJSON", package: "swift-serialization"),
  ]
  : []

// swift-curl's benchmarks, on ordo-one/package-benchmark (https://www.swift.org/blog/benchmarks/). A separate
// package so the library keeps no dependencies. Run from the repository root:
// `swift package --package-path Benchmarks benchmark`. Needs macOS 15 and jemalloc (`brew install jemalloc`).
let package = Package(
  name: "Benchmarks",
  platforms: serializationEnabled ? [.macOS("27")] : [.macOS(.v15)],
  dependencies: [
    .package(name: "swift-curl", path: "..", traits: serializationEnabled ? ["URLRequest", "Serialization"] : ["URLRequest"]),
    .package(url: "https://github.com/ordo-one/package-benchmark.git", exact: "1.47.1"),
  ] + serializationPackages,
  targets: [
    .executableTarget(
      name: "SwiftCURLBenchmarks",
      dependencies: [
        .product(name: "Benchmark", package: "package-benchmark"),
        .product(name: "SwiftCURL", package: "swift-curl"),
      ] + serializationProducts,
      path: "Benchmarks/SwiftCURLBenchmarks",
      swiftSettings: (serializationEnabled ? [.define("SWIFT_CURL_BENCHMARK_SERIALIZATION")] : []) + strictSettings,
      plugins: [
        .plugin(name: "BenchmarkPlugin", package: "package-benchmark")
      ]
    ),
    // Reads two `benchmark --format markdown` outputs and prints each benchmark's p50 before and after.
    .executableTarget(name: "p50", path: "Tools/P50", swiftSettings: strictSettings),
    // Reads an exported Time Profiler table and prints the hottest functions (scripts/profile.sh).
    .executableTarget(name: "hotspots", path: "Tools/Hotspots", swiftSettings: strictSettings),
  ],
  swiftLanguageModes: [.v6]
)

/// The library's settings (see the root `Package.swift`), for the first-party targets here.
var strictSettings: [SwiftSetting] {
  [
    .strictMemorySafety(),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error),
  ]
}
