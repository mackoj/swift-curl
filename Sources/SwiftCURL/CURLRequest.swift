#if canImport(FoundationEssentials)
  public import FoundationEssentials
#else
  public import Foundation
#endif

/// A request description for converting custom request types into curl commands.
///
/// Use ``CURLConverter/command(for:)`` directly or map a custom request type to this value.
public struct CURLRequest: Sendable, Hashable, Codable {
  /// The request URL as a string.
  public var url: String
  /// The HTTP method.
  public var method: String
  /// The request's HTTP header fields, including repeated fields.
  public var headerFields: [CURLHeaderField]
  /// The request body, if present.
  public var body: Data?
  /// The request timeout, if available.
  public var timeoutInterval: TimeInterval?

  public init(
    url: String,
    method: String = "GET",
    headerFields: [CURLHeaderField] = [],
    body: Data? = nil,
    timeoutInterval: TimeInterval? = nil
  ) {
    self.url = url
    self.method = method
    self.headerFields = headerFields
    self.body = body
    self.timeoutInterval = timeoutInterval
  }
}

/// A single HTTP header field used by ``CURLRequest``.
public struct CURLHeaderField: Sendable, Hashable, Codable {
  public var name: String
  public var value: String

  public init(name: String, value: String) {
    self.name = name
    self.value = value
  }
}
