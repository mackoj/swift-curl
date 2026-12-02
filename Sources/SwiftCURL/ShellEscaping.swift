/// POSIX shell quoting helpers.
///
/// Every value produced by this package is wrapped in **single quotes**.
/// Inside single quotes a POSIX shell (sh, bash, zsh, dash, ksh) performs no
/// expansion at all: `$`, `` ` ``, `!`, `\`, `*`, `?`, `[`, `~`, `"` and
/// newlines are taken literally. The only character that cannot appear inside
/// single quotes is the single quote itself, which is emitted as `'\''`
/// (close quote, escaped literal quote, reopen quote).
public enum ShellEscaping {
  /// Wraps `value` in single quotes, escaping embedded single quotes as `'\''`.
  ///
  /// ```swift
  /// ShellEscaping.quote("it's $HOME")  // 'it'\''s $HOME'
  /// ShellEscaping.quote("")            // ''
  /// ```
  ///
  /// - Note: A NUL character (`U+0000`) cannot be passed as part of a process
  ///   argument by any shell. ``CURLConverter`` never produces arguments
  ///   containing NUL; binary payloads are routed through standard input
  ///   instead (see ``CURLConversionOptions/BinaryBodyStrategy``).
  public static func quote(_ value: String) -> String {
    value.withUTF8Span { bytes in
      // A short value is written byte by byte into one allocation; a long one
      // is copied a run at a time.
      bytes.count <= 64 ? quote(bytes) : quote(value, bytes)
    }
  }

  /// Quotes valid UTF-8. `'` is ASCII, so it is never part of a multi-byte
  /// sequence: replacing that byte keeps the text valid and changes nothing
  /// else, scalar for scalar.
  static func quote(_ bytes: Span<UInt8>) -> String {
    quote(bytes, quotes: count(of: UInt8(ascii: "'"), in: bytes))
  }

  private static func count(of byte: UInt8, in bytes: Span<UInt8>) -> Int {
    var count = 0
    var index = 0
    while index < bytes.count {
      if bytes[index] == byte { count += 1 }
      index += 1
    }
    return count
  }

  /// ``quote(_:)-(Span<UInt8>)`` with the number of `'` in `bytes` known.
  /// Without `delimited`, only the escaped text, without the outer quotes.
  private static func quote(
    _ bytes: Span<UInt8>, quotes: Int, delimited: Bool = true
  ) -> String {
    let quote = UInt8(ascii: "'")
    // Each `'` becomes the four bytes `'\''`.
    return String(utf8Capacity: bytes.count + (delimited ? 2 : 0) + 3 * quotes) { output in
      if delimited { output.append(quote) }
      var index = 0
      while index < bytes.count {
        let byte = bytes[index]
        index += 1
        if byte == quote {
          output.append(quote)
          output.append(UInt8(ascii: "\\"))
          output.append(quote)
          output.append(quote)
        } else {
          output.append(byte)
        }
      }
      if delimited { output.append(quote) }
    }
  }

  /// Quotes `value`, whose UTF-8 is `bytes`, a block of about 64 KB at a time.
  /// A block with few `'`s is copied a run between `'`s at a time; a block
  /// dense with them, where runs are short, is written byte by byte. A `'` is
  /// ASCII and blocks end on scalar boundaries, so every piece is whole scalars.
  private static func quote(_ value: String, _ bytes: Span<UInt8>) -> String {
    let quote = UInt8(ascii: "'")
    // Native storage, so an offset into its UTF-8 is an index in O(1).
    var value = value
    value.makeContiguousUTF8()
    let utf8 = value.utf8
    var quoted = "'"
    // Each `'` inside adds three bytes (`'\''`); the string grows if they don't fit.
    quoted.reserveCapacity(bytes.count + 2)
    var blockStart = 0
    while blockStart < bytes.count {
      var blockEnd = min(blockStart + 65_536, bytes.count)
      // Never end a block before a UTF-8 continuation byte (`10xxxxxx`).
      while blockEnd < bytes.count, bytes[blockEnd] & 0xC0 == 0x80 { blockEnd += 1 }
      let block = bytes.extracting(blockStart..<blockEnd)
      // Density from the block's first 1 KB: more than one `'` in 32
      // bytes makes a run copy cost more than writing the bytes one by one.
      let sample = block.extracting(0..<min(1024, block.count))
      if count(of: quote, in: sample) * 32 > sample.count {
        quoted += self.quote(block, quotes: count(of: quote, in: block), delimited: false)
      } else {
        var runStart = utf8.index(utf8.startIndex, offsetBy: blockStart)
        var offset = 0
        while offset < block.count {
          if block[offset] == quote {
            let runEnd = utf8.index(utf8.startIndex, offsetBy: blockStart + offset)
            quoted += Substring(utf8[runStart..<runEnd])
            quoted += #"'\''"#
            runStart = utf8.index(after: runEnd)
          }
          offset += 1
        }
        quoted += Substring(utf8[runStart..<utf8.index(utf8.startIndex, offsetBy: blockEnd)])
      }
      blockStart = blockEnd
    }
    quoted += "'"
    return quoted
  }

  /// Quotes `value` as one shell word, writing each occurrence of a
  /// substitution's literal as its variable, `"$NAME"` (or, for an encoded
  /// substitution, the expression that encodes it, ``ShellSubstitution/shellWord``),
  /// and every other run of text single-quoted as in ``quote(_:)``.
  ///
  /// ```swift
  /// let key = ShellSubstitution(literal: "s3cr3t", variable: "KEY")!
  /// ShellEscaping.quote("k=s3cr3t&q=it's", substituting: [key])
  /// // 'k='"$KEY"'&q=it'\''s'
  /// ```
  ///
  /// Matching is on Unicode scalars, left to right; where several literals
  /// match at the same place, the longest wins, then the first given. With each
  /// variable set to its literal (for an encoded substitution, to the value
  /// whose encoding is the literal), the shell yields exactly `value`.
  public static func quote(
    _ value: String, substituting substitutions: [ShellSubstitution]
  ) -> String {
    guard !substitutions.isEmpty else { return quote(value) }
    return Substituter(substitutions).quote(value)
  }

  /// Returns `true` when `value` is non-empty and made only of characters that
  /// no POSIX shell treats specially, so it can safely be emitted without quotes.
  ///
  /// The allowed set is `[A-Za-z0-9]` plus `_ - . / : , + = @ %`.
  public static func isSafeUnquoted(_ value: String) -> Bool {
    guard !value.isEmpty else { return false }
    return value.unicodeScalars.allSatisfy(isSafeScalar)
  }

  /// Quotes `value` only when it contains characters that are not
  /// ``isSafeUnquoted(_:)``.
  public static func quoteIfNeeded(_ value: String) -> String {
    isSafeUnquoted(value) ? value : quote(value)
  }

  /// Returns `true` when `flag` looks like a command-line flag
  /// (`-X`, `--data-raw`, `--http1.1`) and may be emitted unquoted.
  static func isPlainFlag(_ flag: String) -> Bool {
    // Every allowed character is ASCII, so a byte of a multi-byte scalar fails.
    let bytes = flag.utf8
    guard bytes.count >= 2, bytes.first == UInt8(ascii: "-") else { return false }
    let body = bytes.dropFirst(bytes.dropFirst().first == UInt8(ascii: "-") ? 2 : 1)
    guard let first = body.first, isAlphanumeric(first) else { return false }
    return body.allSatisfy {
      isAlphanumeric($0) || $0 == UInt8(ascii: "-") || $0 == UInt8(ascii: ".")
    }
  }

  private static func isAlphanumeric(_ byte: UInt8) -> Bool {
    switch byte {
    case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
      UInt8(ascii: "0")...UInt8(ascii: "9"):
      true
    default: false
    }
  }

  private static func isAlphanumeric(_ scalar: Unicode.Scalar) -> Bool {
    switch scalar {
    case "a"..."z", "A"..."Z", "0"..."9": true
    default: false
    }
  }

  private static func isSafeScalar(_ scalar: Unicode.Scalar) -> Bool {
    if isAlphanumeric(scalar) { return true }
    switch scalar {
    case "_", "-", ".", "/", ":", ",", "+", "=", "@", "%": return true
    default: return false
    }
  }
}

/// The substitutions of one rendering, prepared once: each literal's UTF-8
/// bytes and shell word, and which bytes can start a literal.
///
/// Matching on UTF-8 bytes is matching on Unicode scalars: a literal starts
/// with a scalar's first byte, which in valid UTF-8 only ever starts a scalar,
/// and ends with a scalar's last byte, so a byte match spans whole scalars.
struct Substituter {
  private let patterns: [(bytes: [UInt8], word: String)]
  private let startsPattern: [Bool]

  init(_ substitutions: [ShellSubstitution]) {
    patterns = substitutions.map { (Array($0.literal.utf8), $0.shellWord) }
    guard !patterns.isEmpty else {
      startsPattern = []
      return
    }
    var startsPattern = [Bool](repeating: false, count: 256)
    for pattern in patterns {
      if let first = pattern.bytes.first { startsPattern[Int(first)] = true }
    }
    self.startsPattern = startsPattern
  }

  var isEmpty: Bool { patterns.isEmpty }

  /// The longest literal at `index`, then the first given.
  func match(in bytes: Span<UInt8>, at index: Int) -> (length: Int, word: String)? {
    guard startsPattern[Int(bytes[index])] else { return nil }
    var match: (length: Int, word: String)?
    for pattern in patterns
    where pattern.bytes.count > (match?.length ?? 0)
      && bytes.count - index >= pattern.bytes.count
      && Self.bytes(bytes, at: index, equal: pattern.bytes)
    {
      match = (pattern.bytes.count, pattern.word)
    }
    return match
  }

  private static func bytes(_ bytes: Span<UInt8>, at index: Int, equal pattern: [UInt8]) -> Bool {
    for offset in pattern.indices where bytes[index + offset] != pattern[offset] { return false }
    return true
  }

  /// ``ShellEscaping/quote(_:substituting:)``.
  func quote(_ value: String) -> String {
    value.withUTF8Span(quote)
  }

  private func quote(_ bytes: Span<UInt8>) -> String {
    var result = ""
    var literalStart = 0
    var index = 0
    while index < bytes.count {
      if let match = match(in: bytes, at: index) {
        if literalStart < index {
          result += ShellEscaping.quote(bytes.extracting(literalStart..<index))
        }
        result += match.word
        index += match.length
        literalStart = index
      } else {
        index += 1
      }
    }
    if literalStart < bytes.count || result.isEmpty {
      result += ShellEscaping.quote(bytes.extracting(literalStart...))
    }
    return result
  }
}
