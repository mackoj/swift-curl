#if canImport(FoundationEssentials)
  import FoundationEssentials
#else
  import Foundation
#endif

// The library's unsafe operations live in this file, apart from two one-line calls that take a buffer
// pointer (`InputStream.read` in `CURLConverter`, `String(strictUTF8:)` in `MultipartFormData`). The code that
// reads bytes (quoting, substitution matching, body classification) works on `Span<UInt8>` (SE-0447), which is
// bounds-checked and cannot outlive the storage it borrows; the code that writes a quoted string works on
// `OutputSpan<UInt8>` (SE-0485). Only the step that turns a contiguous buffer into a span, or a string's spare
// capacity into an output span, needs `unsafe` (SE-0458), and each says why it holds.
//
// `Array.span`, `String.UTF8View.span` and `Data.span` (SE-0456) would remove even these steps, but they need the
// OS 26 standard library; `Span` and `OutputSpan` themselves back-deploy to the platforms in `Package.swift`.

extension String {
  /// Calls `body` with the string's UTF-8 bytes. A string bridged from `NSString` is first copied to native,
  /// contiguous storage, once.
  func withUTF8Span<R>(_ body: (Span<UInt8>) -> R) -> R {
    var copy = self
    return copy.withUTF8 { buffer in
      // Safe: `withUTF8` keeps `buffer` valid for the closure, and the span, being `~Escapable`, cannot leave it.
      unsafe body(buffer.span)
    }
  }

  /// Creates a string from at most `capacity` UTF-8 bytes appended to an output span.
  ///
  /// The bytes must be valid UTF-8; the callers copy whole scalars of valid UTF-8 and add ASCII.
  init(utf8Capacity capacity: Int, initializingWith body: (inout OutputSpan<UInt8>) -> Void) {
    // `String(unsafeUninitializedCapacity:)` is `@safe` from Swift 6.4 on; earlier compilers want `unsafe` on the
    // call itself, and later ones reject the then-redundant marker.
    #if compiler(>=6.4)
      self.init(unsafeUninitializedCapacity: capacity) { buffer in unsafe Self.fill(buffer, body) }
    #else
      unsafe self.init(unsafeUninitializedCapacity: capacity) { buffer in unsafe Self.fill(buffer, body) }
    #endif
  }

  private static func fill(
    _ buffer: UnsafeMutableBufferPointer<UInt8>, _ body: (inout OutputSpan<UInt8>) -> Void
  ) -> Int {
    // Safe: `buffer` is the string's uninitialized storage, valid for this call. The output span writes only
    // inside it (each `append` traps past its capacity), and `finalize` returns the count it initialized, which is
    // what the initializer must return.
    var output = unsafe OutputSpan(buffer: buffer, initializedCount: 0)
    body(&output)
    return unsafe output.finalize(for: buffer)
  }
}

extension Data {
  /// Calls `body` with the data's bytes.
  func withBytesSpan<R>(_ body: (Span<UInt8>) -> R) -> R {
    unsafe withUnsafeBytes { raw in
      // Safe: `withUnsafeBytes` keeps `raw` valid for the closure, and the span cannot leave it. Any initialized
      // memory may be read as `UInt8`, a trivial type with no alignment or padding.
      unsafe body(raw.assumingMemoryBound(to: UInt8.self).span)
    }
  }
}
