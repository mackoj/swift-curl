#if Serialization && canImport(SerializationJSON)
  import Foundation
  import Serialization
  import SerializationJSON
  import Testing

  @testable import SwiftCURL

  @Suite("Swift Serialization")
  struct SerializationTests {
    private func serialized(_ value: some CommonSerializable) throws -> Data {
      let bytes = try JSONSerializer().serialize(value)
      // The buffer remains alive during the copy into Data.
      return bytes.bytes.withUnsafeBytes { unsafe Data($0) }
    }

    private func deserialized<T: CommonDeserializable>(_ type: T.Type, _ data: Data) throws -> T {
      let bytes = Array(data)
      return try JSONDeserializer().deserialize(type, from: bytes.span.bytes)
    }

    @Test func commandInteroperatesWithCodable() throws {
      let options: [CURLOption] = [
        .request("PATCH"), .header(name: "X-Test", value: "O'Brien"), .data("a"), .dataRaw("b"),
        .dataBinary("@-"), .dataURLEncode("c"), .form("f=1"), .formString("x=y"),
        .cookie("a=b"), .cookieJar("jar"), .user("a:b"), .userAgent("agent"), .referer("url"),
        .proxy("proxy"), .output("file"), .maxTime(1.25), .connectTimeout(2), .location,
        .compressed, .head, .get, .insecure, .verbose, .silent, .showError, .include, .fail,
        .globOff, .http1_1, .http2, .custom(flag: "--retry", value: nil),
        .custom(flag: "--retry", value: "3"),
      ]
      let command = CURLCommand(
        executable: "curl", url: "https://example.test/it's", options: options,
        standardInput: .init(data: Data([0, 1, 255])))
      for option in options {
        do {
          let json = try serialized(option)
          #expect(try deserialized(CURLOption.self, json) == option)
          #expect(try deserialized(CURLOption.self, JSONEncoder().encode(option)) == option)
        } catch {
          Issue.record("Failed option \(option): \(error)")
        }
      }
      let json = try serialized(command)
      #expect(try JSONDecoder().decode(CURLCommand.self, from: json) == command)
      #expect(try deserialized(CURLCommand.self, json) == command)
      #expect(try deserialized(CURLCommand.self, JSONEncoder().encode(command)) == command)
    }

    @Test func renderOptionsAndLegacyDefaults() throws {
      let substitution = try #require(
        ShellSubstitution(literal: "token", variable: "TOKEN", encoding: .base64))
      let format = CURLRenderOptions(
        layout: .multiline(indentation: "\t"), flagStyle: .long, substitutions: [substitution])
      let json = try serialized(format)
      #expect(try JSONDecoder().decode(CURLRenderOptions.self, from: json) == format)
      #expect(try deserialized(CURLRenderOptions.self, json) == format)
      #expect(try deserialized(CURLRenderOptions.self, JSONEncoder().encode(format)) == format)

      let legacy = Data(#"{"layout":{"singleLine":{}},"flagStyle":"short"}"#.utf8)
      #expect(try deserialized(CURLRenderOptions.self, legacy) == .singleLine)
      let oldSubstitution = Data(#"{"literal":"token","variable":"TOKEN"}"#.utf8)
      #expect(try deserialized(ShellSubstitution.self, oldSubstitution).encoding == .raw)
    }

    @Test func absentOptionalsInteroperate() throws {
      let command = CURLCommand(url: "https://example.test")
      #expect(try deserialized(CURLCommand.self, JSONEncoder().encode(command)) == command)
      #expect(try JSONDecoder().decode(CURLCommand.self, from: serialized(command)) == command)
      let explicitNull = Data(#"{"custom":{"flag":"--retry","value":null}}"#.utf8)
      #expect(try deserialized(CURLOption.self, explicitNull) == .custom(flag: "--retry", value: nil))
    }

    @Test(arguments: [
      #"{"literal":"","variable":"TOKEN"}"#,
      #"{"literal":"secret","variable":"X;id"}"#,
      #"{"literal":"\u0000","variable":"TOKEN"}"#,
      #"{"literal":"secret","variable":"TOKEN","encoding":"invalid"}"#,
    ])
    func invalidSubstitutionsAreRejected(json: String) {
      #expect(throws: DeserializationError.self) {
        try deserialized(ShellSubstitution.self, Data(json.utf8))
      }
    }

    @Test(arguments: [
      #"{"custom":{"value":"1"}}"#,
      #"{"unknown":{}}"#,
      #"{"maxTime":{"_0":"not a number"}}"#,
    ])
    func invalidOptionsAreRejected(json: String) {
      #expect(throws: DeserializationError.self) {
        try deserialized(CURLOption.self, Data(json.utf8))
      }
    }

    @Test func nonFiniteNumberIsRejected() {
      #expect(throws: SerializationError.self) {
        try serialized(CURLOption.maxTime(.infinity))
      }
    }
  }
#endif
