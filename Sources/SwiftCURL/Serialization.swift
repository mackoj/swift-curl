#if SWIFT_CURL_SERIALIZATION_AVAILABLE
  public import Serialization

  @CommonDeserializable
  private struct SerializedCommand {
    let executable: String
    let url: String
    let options: [CURLOption]
    let standardInput: CURLCommand.StandardInput?
  }

  extension CURLCommand: CommonDeserializable {
    /// Deserializes a command in the same representation as Codable.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      let value = try SerializedCommand.deserialize(from: deserializer)
      return Self(executable: value.executable, url: value.url, options: value.options, standardInput: value.standardInput)
    }
  }

  @CommonDeserializable
  private enum SerializedStandardInput {
    case base64(String)
  }

  extension CURLCommand.StandardInput: CommonDeserializable {
    /// Deserializes the standard-input payload.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      switch try SerializedStandardInput.deserialize(from: deserializer) {
      case .base64(let value): .base64(value)
      }
    }
  }

  @CommonDeserializable
  private enum SerializedOption {
    case request(String)
    case header(name: String, value: String)
    case data(String)
    case dataRaw(String)
    case dataBinary(String)
    case dataURLEncode(String)
    case form(String)
    case formString(String)
    case cookie(String)
    case cookieJar(String)
    case user(String)
    case userAgent(String)
    case referer(String)
    case proxy(String)
    case output(String)
    case maxTime(Double)
    case connectTimeout(Double)
    case location
    case compressed
    case head
    case get
    case insecure
    case verbose
    case silent
    case showError
    case include
    case fail
    case globOff
    case http1_1
    case http2
    case custom(flag: String, value: String?)
  }

  extension CURLOption: CommonDeserializable {
    /// Deserializes an option in the same representation as Codable.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      // The 0.1.0 enum macro requires every associated field, but Codable omits a nil custom value.
      typealias Fields = SerializedOption.CommonFields
      var enumCase = try deserializer.beginEnumCase(Fields.self)
      let decoded: SerializedOption
      switch enumCase.field {
      case .request: decoded = try Fields.RequestFields.deserialize(from: enumCase.associatedValues())
      case .header: decoded = try Fields.HeaderFields.deserialize(from: enumCase.associatedValues())
      case .data: decoded = try Fields.DataFields.deserialize(from: enumCase.associatedValues())
      case .dataRaw: decoded = try Fields.DataRawFields.deserialize(from: enumCase.associatedValues())
      case .dataBinary: decoded = try Fields.DataBinaryFields.deserialize(from: enumCase.associatedValues())
      case .dataURLEncode: decoded = try Fields.DataURLEncodeFields.deserialize(from: enumCase.associatedValues())
      case .form: decoded = try Fields.FormFields.deserialize(from: enumCase.associatedValues())
      case .formString: decoded = try Fields.FormStringFields.deserialize(from: enumCase.associatedValues())
      case .cookie: decoded = try Fields.CookieFields.deserialize(from: enumCase.associatedValues())
      case .cookieJar: decoded = try Fields.CookieJarFields.deserialize(from: enumCase.associatedValues())
      case .user: decoded = try Fields.UserFields.deserialize(from: enumCase.associatedValues())
      case .userAgent: decoded = try Fields.UserAgentFields.deserialize(from: enumCase.associatedValues())
      case .referer: decoded = try Fields.RefererFields.deserialize(from: enumCase.associatedValues())
      case .proxy: decoded = try Fields.ProxyFields.deserialize(from: enumCase.associatedValues())
      case .output: decoded = try Fields.OutputFields.deserialize(from: enumCase.associatedValues())
      case .maxTime: decoded = try Fields.MaxTimeFields.deserialize(from: enumCase.associatedValues())
      case .connectTimeout: decoded = try Fields.ConnectTimeoutFields.deserialize(from: enumCase.associatedValues())
      case .location: try enumCase.associatedValues().finish(); decoded = .location
      case .compressed: try enumCase.associatedValues().finish(); decoded = .compressed
      case .head: try enumCase.associatedValues().finish(); decoded = .head
      case .get: try enumCase.associatedValues().finish(); decoded = .get
      case .insecure: try enumCase.associatedValues().finish(); decoded = .insecure
      case .verbose: try enumCase.associatedValues().finish(); decoded = .verbose
      case .silent: try enumCase.associatedValues().finish(); decoded = .silent
      case .showError: try enumCase.associatedValues().finish(); decoded = .showError
      case .include: try enumCase.associatedValues().finish(); decoded = .include
      case .fail: try enumCase.associatedValues().finish(); decoded = .fail
      case .globOff: try enumCase.associatedValues().finish(); decoded = .globOff
      case .http1_1: try enumCase.associatedValues().finish(); decoded = .http1_1
      case .http2: try enumCase.associatedValues().finish(); decoded = .http2
      case .custom:
        var fields = try enumCase.associatedValues()
        var flag: String?
        var value: String?
        while let field = try fields.nextField(Fields.CustomFields.self) {
          switch field {
          case .flag: flag = try fields.nextValue().deserialize(String.self)
          case .value: value = try fields.nextValue().deserialize(String?.self)
          }
        }
        try fields.finish()
        guard let flag else { throw .dataCorrupted(message: "Missing custom option flag.") }
        decoded = .custom(flag: flag, value: value)
      }
      try enumCase.finish()
      return switch decoded {
      case .request(let value): .request(value)
      case .header(let name, let value): .header(name: name, value: value)
      case .data(let value): .data(value)
      case .dataRaw(let value): .dataRaw(value)
      case .dataBinary(let value): .dataBinary(value)
      case .dataURLEncode(let value): .dataURLEncode(value)
      case .form(let value): .form(value)
      case .formString(let value): .formString(value)
      case .cookie(let value): .cookie(value)
      case .cookieJar(let value): .cookieJar(value)
      case .user(let value): .user(value)
      case .userAgent(let value): .userAgent(value)
      case .referer(let value): .referer(value)
      case .proxy(let value): .proxy(value)
      case .output(let value): .output(value)
      case .maxTime(let value): .maxTime(value)
      case .connectTimeout(let value): .connectTimeout(value)
      case .location: .location
      case .compressed: .compressed
      case .head: .head
      case .get: .get
      case .insecure: .insecure
      case .verbose: .verbose
      case .silent: .silent
      case .showError: .showError
      case .include: .include
      case .fail: .fail
      case .globOff: .globOff
      case .http1_1: .http1_1
      case .http2: .http2
      case .custom(let flag, let value): .custom(flag: flag, value: value)
      }
    }
  }

  extension CURLOption.FlagStyle: CommonDeserializable {
    /// Deserializes a flag style from its raw value.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      let value = try deserializer.deserialize(String.self)
      guard let result = Self(rawValue: value) else {
        throw .dataCorrupted(message: "Invalid flag style.")
      }
      return result
    }
  }

  @CommonDeserializable
  private struct SerializedRenderOptions {
    let layout: CURLRenderOptions.Layout
    let flagStyle: CURLOption.FlagStyle
    @DeserializationDefault([])
    let substitutions: [ShellSubstitution]
  }

  extension CURLRenderOptions: CommonDeserializable {
    /// Deserializes render options, preserving the legacy substitutions default.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      let value = try SerializedRenderOptions.deserialize(from: deserializer)
      return Self(layout: value.layout, flagStyle: value.flagStyle, substitutions: value.substitutions)
    }
  }

  @CommonDeserializable
  private enum SerializedLayout {
    case singleLine
    case multiline(indentation: String)
  }

  extension CURLRenderOptions.Layout: CommonDeserializable {
    /// Deserializes a render layout.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      switch try SerializedLayout.deserialize(from: deserializer) {
      case .singleLine: .singleLine
      case .multiline(let indentation): .multiline(indentation: indentation)
      }
    }
  }

  @CommonDeserializable
  private struct SerializedSubstitution {
    let literal: String
    let variable: String
    @DeserializationDefault(ShellSubstitution.Encoding.raw)
    let encoding: ShellSubstitution.Encoding
  }

  extension ShellSubstitution: CommonDeserializable {
    /// Deserializes and validates a substitution.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      let value = try SerializedSubstitution.deserialize(from: deserializer)
      guard let result = Self(literal: value.literal, variable: value.variable, encoding: value.encoding) else {
        throw .dataCorrupted(message: "Invalid substitution literal or shell variable name.")
      }
      return result
    }
  }

  extension ShellSubstitution.Encoding: CommonDeserializable {
    /// Deserializes an encoding from its raw value.
    public static func deserialize(
      from deserializer: consuming some (CommonDeserializer & ~Copyable & ~Escapable)
    ) throws(DeserializationError) -> Self {
      let value = try deserializer.deserialize(String.self)
      guard let result = Self(rawValue: value) else {
        throw .dataCorrupted(message: "Invalid substitution encoding.")
      }
      return result
    }
  }
#endif
