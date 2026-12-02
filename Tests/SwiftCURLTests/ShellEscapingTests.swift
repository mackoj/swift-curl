import Foundation
import Testing

@testable import SwiftCURL

@Suite("Shell escaping")
struct ShellEscapingTests {
  @Test(arguments: [
    ("", "''"),
    ("plain", "'plain'"),
    ("it's", #"'it'\''s'"#),
    ("''", #"''\'''\'''"#),
    ("'", #"''\'''"#),
    ("$HOME `id` $(id) !! \\ \"x\"", "'$HOME `id` $(id) !! \\ \"x\"'"),
    ("line1\nline2", "'line1\nline2'"),
    ("héllo 😀", "'héllo 😀'"),
    // A quote followed by a combining mark is one Character but two scalars.
    ("'\u{301}", #"''\''"# + "\u{301}'"),
  ])
  func quote(input: String, expected: String) {
    #expect(ShellEscaping.quote(input) == expected)
  }

  @Test func quoteNeverContainsUnescapedSingleQuoteOrDoubleQuoteDelimiters() {
    let quoted = ShellEscaping.quote("a'b'c")
    #expect(quoted.hasPrefix("'"))
    #expect(quoted.hasSuffix("'"))
    #expect(quoted == #"'a'\''b'\''c'"#)
  }

  @Test(arguments: ["curl", "-X", "/usr/bin/curl", "a=b", "x@y:1,2+3%"])
  func safeUnquoted(value: String) {
    #expect(ShellEscaping.isSafeUnquoted(value))
    #expect(ShellEscaping.quoteIfNeeded(value) == value)
  }

  @Test(arguments: ["", "a b", "a'b", "$x", "a;b", "a|b", "a&b", "~", "*", "a\nb", "é", "!", "#"])
  func unsafeRequiresQuotes(value: String) {
    #expect(!ShellEscaping.isSafeUnquoted(value))
    #expect(ShellEscaping.quoteIfNeeded(value) == ShellEscaping.quote(value))
  }

  @Test(arguments: ["-X", "-H", "--data-raw", "--http1.1", "--max-time"])
  func plainFlags(flag: String) {
    #expect(ShellEscaping.isPlainFlag(flag))
  }

  @Test(arguments: ["", "-", "--", "X", "--$(id)", "-X;", "--a b", "---x", "-é"])
  func nonPlainFlags(flag: String) {
    #expect(!ShellEscaping.isPlainFlag(flag))
  }

  // `quote` reads the value through a `Span` (Spans.swift). These cover its two writers, one copy for a value with
  // no `'` and the output span for one with, against the escaping spelled out by hand, on large and bridged input.

  @Test(arguments: [0, 1, 7, 64 * 1024])
  func quoteMatchesReferenceAtEverySize(quoteEvery: Int) {
    var value = ""
    for index in 0..<20_000 {
      value += "aé😀$`\\\n"
      if quoteEvery > 0, index % quoteEvery == 0 { value += "'" }
    }
    let reference = "'" + value.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    #expect(ShellEscaping.quote(value) == reference)
  }

  #if canImport(Darwin)
    // Short values and, past 64 bytes, the run-copying path.
    @Test(arguments: [
      "plain", "it's", "", "é'😀", String(repeating: "é'x\u{301}", count: 100),
      String(repeating: "abc", count: 100),
    ])
    func quoteReadsBridgedStrings(value: String) {
      let bridged = NSString(string: value) as String
      #expect(ShellEscaping.quote(bridged) == ShellEscaping.quote(value))
    }
  #endif

  @Test func substitutionSegmentsAreQuotedFromTheSpan() throws {
    let key = try #require(ShellSubstitution(literal: "k3y", variable: "KEY"))
    #expect(ShellEscaping.quote("k3y", substituting: [key]) == #""$KEY""#)
    #expect(ShellEscaping.quote("a'k3y'b", substituting: [key]) == #"'a'\'''"$KEY"''\''b'"#)
    #expect(ShellEscaping.quote("é k3yk3y 😀", substituting: [key]) == #"'é '"$KEY""$KEY"' 😀'"#)
    // A literal cut off by the end of the value does not match.
    #expect(ShellEscaping.quote("xk3", substituting: [key]) == "'xk3'")
  }
}
