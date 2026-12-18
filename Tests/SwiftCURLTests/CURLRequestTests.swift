import Foundation
import Testing

@testable import SwiftCURL

@Suite("Request descriptions")
struct CURLRequestTests {
  @Test func convertsCustomRequestValues() throws {
    let request = CURLRequest(
      url: "https://api.example.com/items",
      method: "POST",
      headerFields: [CURLHeaderField(name: "Content-Type", value: "application/json")],
      body: Data(#"{"name":"O'Brien"}"#.utf8)
    )

    #expect(
      try CURLConverter().command(for: request).render()
        == #"curl 'https://api.example.com/items' -H 'Content-Type: application/json' --data-raw '{"name":"O'\''Brien"}'"#
    )
  }
}
