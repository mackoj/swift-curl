#if canImport(HTTPTypes)
  import Foundation
  import HTTPTypes
  import Testing

  @testable import SwiftCURL

@Suite("HTTPTypes requests")
struct HTTPRequestTests {
  @Test func appendsPathAndQueryToBaseURLAndRendersBodyAndHeaders() throws {
    let request = HTTPRequest(
      method: .post,
      scheme: nil,
      authority: nil,
      path: "/cart?draft=true",
      headerFields: [.contentType: "application/json"]
    )
    let body = Data(#"{"name":"O'Brien"}"#.utf8)

    let curl = try request.curl(
      baseURL: URL(string: "https://api.example.com/v1")!,
      body: body
    )

    #expect(
      curl
        == #"curl 'https://api.example.com/v1/cart?draft=true' -H 'Content-Type: application/json' --data-raw '{"name":"O'\''Brien"}'"#
    )
  }

  @Test func requestOriginOverridesBaseURL() throws {
    let request = HTTPRequest(
      method: .get,
      scheme: "https",
      authority: "api.example.com:8443",
      path: "/users?q=swift"
    )

    let command = try request.curlCommand(
      baseURL: URL(string: "http://ignored.example/v1")!
    )

    #expect(command.url == "https://api.example.com:8443/users?q=swift")
  }

  @Test func timeoutIsOptionalForHTTPRequest() throws {
    let request = HTTPRequest(method: .get, scheme: nil, authority: nil, path: "/users")
    let options = CURLConversionOptions { $0.includeTimeout = true }

    #expect(
      try request.curl(
        baseURL: URL(string: "https://api.example.com")!,
        options: options
      ) == "curl 'https://api.example.com/users'"
    )
    #expect(
      try request.curl(
        baseURL: URL(string: "https://api.example.com")!,
        timeoutInterval: 12.5,
        options: options
      ) == "curl 'https://api.example.com/users' -m '12.5'"
    )
  }
}
#endif
