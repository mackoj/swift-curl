#if canImport(FoundationEssentials)
  public import FoundationEssentials
#else
  public import Foundation
#endif

#if SWIFT_CURL_SERIALIZATION
  #if !SWIFT_CURL_SERIALIZATION_AVAILABLE
    #error("The Serialization trait requires SWIFT_SERIALIZATION=1 when resolving and building the package.")
  #else
    public import Serialization
  #endif
#endif

/// A strongly typed model of a `curl` invocation.
///
/// `CURLCommand` is the intermediate representation produced by
/// ``CURLConverter`` or one of the request-type adapters' `curlCommand` methods.
/// It can be inspected, modified, and finally rendered to a shell command
/// string with ``render(_:)``.
///
/// With the `Serialization` trait, it also conforms to `CommonSerializable`
/// and `CommonDeserializable`.
///
/// ```swift
/// var command = try request.curlCommand()
/// command.options.append(.verbose)
/// print(command.render(.multiline))
/// ```
#if SWIFT_CURL_SERIALIZATION_AVAILABLE
  @CommonSerializable
#endif
public struct CURLCommand: Sendable, Hashable, Codable, CustomStringConvertible {
  /// The executable name, `curl` by default.
  public var executable: String
  /// The target URL. It is always single-quoted when rendered.
  public var url: String
  /// The options, in the order they will be rendered (after the URL).
  public var options: [CURLOption]
  /// Data piped into curl's standard input (used with `--data-binary @-`).
  public var standardInput: StandardInput?

  /// Bytes that are piped into curl through a `printf … | base64 --decode`
  /// pipeline, so arbitrary binary data (including NUL bytes, which can
  /// never appear in a shell argument) survives the trip through the shell.
  /// The `Serialization` trait adds the common serialization conformances.
  #if SWIFT_CURL_SERIALIZATION_AVAILABLE
    @CommonSerializable
  #endif
  public enum StandardInput: Sendable, Hashable, Codable {
    /// Base64-encoded payload, decoded with `base64 --decode` before curl
    /// reads it.
    case base64(String)

    /// Creates a base64 standard-input payload from raw bytes.
    public init(data: Data) {
      self = .base64(data.base64EncodedString())
    }

    /// The decoded bytes, or `nil` if the base64 payload is malformed.
    public var data: Data? {
      switch self {
      case .base64(let encoded): Data(base64Encoded: encoded)
      }
    }
  }

  public init(
    executable: String = "curl",
    url: String,
    options: [CURLOption] = [],
    standardInput: StandardInput? = nil
  ) {
    self.executable = executable
    self.url = url
    self.options = options
    self.standardInput = standardInput
  }

  /// The raw argument vector passed to curl (excluding the executable), i.e.
  /// exactly what curl receives in `argv[1...]` once the shell has removed
  /// the quoting.
  public func arguments(flagStyle: CURLOption.FlagStyle = .short) -> [String] {
    urlArguments + options.flatMap { $0.arguments(flagStyle: flagStyle) }
  }

  /// A URL that begins with `-` would be parsed by curl as an option, so it
  /// is passed through `--url` instead.
  private var urlArguments: [String] {
    url.hasPrefix("-") ? ["--url", url] : [url]
  }

  /// Renders the command as a shell string.
  public func render(_ format: CURLRenderOptions = .singleLine) -> String {
    let continuation: String
    switch format.layout {
    case .singleLine: continuation = " "
    case .multiline(let indentation): continuation = " \\\n" + indentation
    }
    let substituter = Substituter(format.substitutions)
    func quote(_ value: String) -> String {
      substituter.isEmpty ? ShellEscaping.quote(value) : substituter.quote(value)
    }

    var segments: [String] = []
    if let standardInput {
      switch standardInput {
      case .base64(let encoded):
        if let pieces = Self.pieces(of: standardInput, substituting: substituter) {
          // `{ printf … | base64 --decode; printf '%s' "$NAME"; …; }` writes the
          // same bytes, with each literal's bytes read from its variable.
          let parts = pieces.map { piece in
            switch piece {
            case .bytes(let bytes):
              "printf '%s' " + ShellEscaping.quote(bytes.base64EncodedString())
                + " | base64 --decode"
            case .variable(let word):
              "printf '%s' " + word
            }
          }
          segments.append("{ " + parts.joined(separator: "; ") + "; }")
        } else {
          segments.append("printf '%s' " + ShellEscaping.quote(encoded))
          segments.append("| base64 --decode")
        }
      }
      segments.append("| " + ShellEscaping.quoteIfNeeded(executable) + " " + renderedURL(quote))
    } else {
      segments.append(ShellEscaping.quoteIfNeeded(executable) + " " + renderedURL(quote))
    }

    for option in options {
      let (flag, value) = option.components(flagStyle: format.flagStyle)
      var segment = ShellEscaping.isPlainFlag(flag) ? flag : ShellEscaping.quote(flag)
      if let value {
        segment += " " + quote(value)
      }
      segments.append(segment)
    }
    return segments.joined(separator: continuation)
  }

  private func renderedURL(_ quote: (String) -> String) -> String {
    let quoted = quote(url)
    return urlArguments.count == 2 ? "--url " + quoted : quoted
  }

  private enum Piece {
    case bytes(Data)
    /// A substitution's ``ShellSubstitution/shellWord``.
    case variable(String)
  }

  /// The piped bytes cut where a substitution's literal (as UTF-8) appears, or
  /// `nil` when nothing matches. The longest literal wins, then the first given.
  /// The payload is decoded only when there is something to substitute.
  private static func pieces(
    of standardInput: StandardInput, substituting substituter: Substituter
  ) -> [Piece]? {
    guard !substituter.isEmpty, let data = standardInput.data else { return nil }
    return data.withBytesSpan { bytes in
      var pieces: [Piece] = []
      var literalStart = 0
      var index = 0
      while index < bytes.count {
        if let match = substituter.match(in: bytes, at: index) {
          if literalStart < index { pieces.append(.bytes(data.subdata(in: literalStart..<index))) }
          pieces.append(.variable(match.word))
          index += match.length
          literalStart = index
        } else {
          index += 1
        }
      }
      guard !pieces.isEmpty else { return nil }
      if literalStart < bytes.count {
        pieces.append(.bytes(data.subdata(in: literalStart..<bytes.count)))
      }
      return pieces
    }
  }

  /// The single-line rendering of the command.
  public var description: String { render(.singleLine) }
}
