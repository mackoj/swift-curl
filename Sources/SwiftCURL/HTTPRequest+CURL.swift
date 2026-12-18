#if canImport(HTTPTypes)
  #if canImport(FoundationEssentials)
    public import FoundationEssentials
  #else
    public import Foundation
  #endif
  public import HTTPTypes

extension HTTPRequest {
  /// Converts the request into a typed ``CURLCommand`` using `baseURL` to resolve its path.
  ///
  /// - Parameters:
  ///   - baseURL: The base URL. The request's scheme and authority, when present, override those components.
  ///   - body: An optional request body. `HTTPRequest` does not contain body bytes.
  ///   - timeoutInterval: The timeout to render when ``CURLConversionOptions/includeTimeout`` is enabled.
  /// - Returns: The corresponding curl command.
  public func curlCommand(
    baseURL: URL,
    body: Data? = nil,
    timeoutInterval: TimeInterval? = nil,
    options: CURLConversionOptions = .default
  ) throws(CURLConversionError) -> CURLCommand {
    try CURLConverter(options: options).command(
      for: self,
      baseURL: baseURL,
      body: body,
      timeoutInterval: timeoutInterval
    )
  }

  /// Converts the request into a ready-to-run `curl` shell command.
  public func curl(
    baseURL: URL,
    body: Data? = nil,
    timeoutInterval: TimeInterval? = nil,
    options: CURLConversionOptions = .default,
    format: CURLRenderOptions = .singleLine
  ) throws(CURLConversionError) -> String {
    try curlCommand(
      baseURL: baseURL,
      body: body,
      timeoutInterval: timeoutInterval,
      options: options
    ).render(format)
  }

  /// A best-effort, never-throwing cURL rendering intended for logging.
  ///
  /// Uses ``CURLConversionOptions/logging``. If conversion fails, returns an inert shell comment.
  public func curlDescription(baseURL: URL, body: Data? = nil) -> String {
    do {
      return try curl(baseURL: baseURL, body: body, options: .logging)
    } catch {
      return "# curl conversion failed: \(error.description)"
    }
  }
}

extension CURLConverter {
  /// Converts an `HTTPRequest` into a ``CURLCommand``.
  ///
  /// The request path is appended to the base URL's path unless the request includes a scheme or authority, in which
  /// case its path is treated as absolute. `HTTPRequest` does not include body bytes or a timeout; pass them here
  /// when needed.
  public func command(
    for request: HTTPRequest,
    baseURL: URL,
    body: Data? = nil,
    timeoutInterval: TimeInterval? = nil
  ) throws(CURLConversionError) -> CURLCommand {
    let url = try Self.url(for: request, baseURL: baseURL)
    return try command(
      for: CURLRequest(
        url: url.absoluteString,
        method: request.method.rawValue,
        headerFields: request.headerFields.map {
          CURLHeaderField(name: $0.name.rawName, value: $0.value)
        },
        body: body,
        timeoutInterval: timeoutInterval
      )
    )
  }

  private static func url(for request: HTTPRequest, baseURL: URL) throws(CURLConversionError) -> URL {
    guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
      throw .missingURL
    }

    if let scheme = request.scheme {
      components.scheme = scheme
    }
    if let authority = request.authority {
      guard let scheme = components.scheme,
        let authorityComponents = URLComponents(string: "\(scheme)://\(authority)/"),
        let host = authorityComponents.host
      else {
        throw .missingURL
      }
      components.user = authorityComponents.user
      components.password = authorityComponents.password
      components.host = host
      components.port = authorityComponents.port
    }

    if let path = request.path {
      guard let pathComponents = URLComponents(string: path) else {
        throw .missingURL
      }
      if request.scheme != nil || request.authority != nil {
        components.percentEncodedPath = pathComponents.percentEncodedPath
      } else {
        let basePath = components.percentEncodedPath
        let path = pathComponents.percentEncodedPath
        let relativePath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        if relativePath.isEmpty {
          components.percentEncodedPath = basePath
        } else if basePath.isEmpty {
          components.percentEncodedPath = "/" + relativePath
        } else {
          components.percentEncodedPath =
            basePath + (basePath.hasSuffix("/") ? "" : "/") + relativePath
        }
      }
      components.percentEncodedQuery = pathComponents.percentEncodedQuery
      components.percentEncodedFragment = pathComponents.percentEncodedFragment
    }

    guard let url = components.url else { throw .missingURL }
    return url
  }
}
#endif
