// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Optional request/response transport configuration for translation engines.
/// Allows injecting custom `URLSessionConfiguration` (e.g. mock `URLProtocol`) in tests.
public final class EngineTransport: @unchecked Sendable {
    public let session: URLSession
    public let timeoutInterval: TimeInterval

    public init(session: URLSession? = nil, timeoutInterval: TimeInterval = 30) {
        self.timeoutInterval = timeoutInterval
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = timeoutInterval
            config.timeoutIntervalForResource = timeoutInterval
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
    }

    public static let shared = EngineTransport()
}

/// Error thrown by HTTP helper preserving status code and body.
public struct HTTPResponseError: Error, LocalizedError, Sendable {
    public let statusCode: Int
    public let body: String

    public var errorDescription: String? {
        body.isEmpty ? "HTTP \(statusCode)" : "HTTP \(statusCode): \(body)"
    }
}

/// Multipart/form-data payload builder matching OkHttp/Retrofit `@Multipart` behavior.
public enum MultipartBody {
    public static func build(boundary: String, fields: [(String, String)]) -> (contentType: String, data: Data) {
        var body = Data()
        for (name, value) in fields {
            body.appendString("--\(boundary)\r\n")
            body.appendString("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n")
            body.appendString("\(value)\r\n")
        }
        body.appendString("--\(boundary)--\r\n")
        return ("multipart/form-data; boundary=\(boundary)", body)
    }
}

/// Form-urlencoded payload builder matching Retrofit `@FormUrlEncoded`.
public enum FormBody {
    public static func build(fields: [(String, String)]) -> Data {
        var components = URLComponents()
        components.queryItems = fields.map { URLQueryItem(name: $0.0, value: $0.1) }
        return Data((components.percentEncodedQuery ?? "").utf8)
    }
}

public extension Data {
    mutating func appendString(_ string: String) {
        if let data = string.data(using: .utf8) {
            append(data)
        }
    }
}

/// Reusable HTTP request helper supporting JSON, multipart, form-urlencoded, raw text, and bytes.
public struct EngineHTTPClient: Sendable {
    public let transport: EngineTransport

    public init(transport: EngineTransport = .shared) {
        self.transport = transport
    }

    public func send(
        url: URL,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        var finalURL = url
        if let queryItems, !queryItems.isEmpty {
            guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw TranslationEngineError.invalidConfiguration("Invalid URL: \(url.absoluteString)")
            }
            var existing = components.queryItems ?? []
            existing.append(contentsOf: queryItems.filter { $0.value != nil })
            components.queryItems = existing.isEmpty ? nil : existing
            if let built = components.url {
                finalURL = built
            }
        }

        var request = URLRequest(url: finalURL)
        request.httpMethod = method
        request.httpBody = body
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        if request.value(forHTTPHeaderField: "Accept") == nil {
            request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        }

        do {
            let (data, response) = try await transport.session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw TranslationEngineError.networkError("Invalid server response")
            }
            guard (200...299).contains(http.statusCode) else {
                let bodyText = String(data: data, encoding: .utf8) ?? ""
                throw TranslationEngineError.serverError(statusCode: http.statusCode, message: bodyText.isEmpty ? nil : bodyText)
            }
            return (data, http)
        } catch let error as TranslationEngineError {
            throw error
        } catch let error as HTTPResponseError {
            throw TranslationEngineError.serverError(statusCode: error.statusCode, message: error.body)
        } catch {
            throw TranslationEngineError.networkError(error.localizedDescription)
        }
    }

    public func sendJSON<T: Decodable>(
        _ type: T.Type,
        url: URL,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> T {
        let (data, _) = try await send(url: url, method: method, headers: headers, body: body, queryItems: queryItems)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw TranslationEngineError.decodingError(error.localizedDescription)
        }
    }

    public func sendJSONBody<B: Encodable, T: Decodable>(
        _ type: T.Type,
        url: URL,
        method: String = "POST",
        headers: [String: String] = [:],
        bodyObject: B,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> T {
        var allHeaders = headers
        if allHeaders["Content-Type"] == nil {
            allHeaders["Content-Type"] = "application/json; charset=utf-8"
        }
        let encoded = try JSONEncoder().encode(bodyObject)
        return try await sendJSON(
            type,
            url: url,
            method: method,
            headers: allHeaders,
            body: encoded,
            queryItems: queryItems
        )
    }

    public func sendString(
        url: URL,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> String {
        let (data, _) = try await send(url: url, method: method, headers: headers, body: body, queryItems: queryItems)
        return String(data: data, encoding: .utf8) ?? ""
    }

    public func sendBytes(
        url: URL,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil,
        queryItems: [URLQueryItem]? = nil
    ) async throws -> Data {
        let (data, _) = try await send(url: url, method: method, headers: headers, body: body, queryItems: queryItems)
        return data
    }
}

/// Base class matching upstream `net.youapps.translation_engines.TranslationEngine`.
open class TranslationEngine: Identifiable, Hashable {
    public let settingsProvider: any EngineSettingsProvider
    public let transport: EngineTransport
    public var http: EngineHTTPClient { EngineHTTPClient(transport: transport) }

    public init(
        settingsProvider: any EngineSettingsProvider,
        transport: EngineTransport = .shared
    ) {
        self.settingsProvider = settingsProvider
        self.transport = transport
    }

    public var id: String { name }

    /// Canonical human-readable engine name.
    open var name: String { fatalError("Subclasses must override name") }

    /// Default HTTPS base url for the engine.
    open var defaultUrl: String { "" }

    /// True if the user can customize the instance base URL.
    open var urlModifiable: Bool { false }

    /// API key requirement level.
    open var apiKeyState: ApiKeyState { .disabled }

    /// Whether automatic language detection (`source == nil`) is supported.
    open var supportsLanguageDetection: Bool { true }

    /// Whether `getAudioFile(lang:query:)` is supported.
    open var supportsAudio: Bool { false }

    /// Supported backend model identifiers for engines that allow model selection.
    open var supportedModels: [String] { [] }

    /// Initializes or recreates the engine instance. Returns `self` for fluent chaining.
    @discardableResult
    open func createOrRecreate() -> TranslationEngine {
        self
    }

    /// Fetches languages supported by this engine.
    open func getLanguages() async throws -> [Language] {
        []
    }

    /// Translates text from `source` (nil for auto-detect) to `target`.
    open func translate(query: String, source: String?, target: String) async throws -> Translation {
        throw TranslationEngineError.invalidConfiguration("Engine \(name) does not implement translate")
    }

    /// Downloads TTS audio bytes if `supportsAudio` is true.
    open func getAudioFile(lang: String, query: String) async throws -> Data? {
        nil
    }

    // MARK: - Settings helpers matching upstream

    public var effectiveUrl: String {
        settingsProvider.getApiUrl(engine: self) ?? defaultUrl
    }

    public var configuredApiKey: String? {
        settingsProvider.getApiKey(engine: self)
    }

    public var effectiveModel: String {
        if let selected = settingsProvider.getSelectedModel(engine: self), !selected.isEmpty {
            return selected
        }
        return supportedModels.first ?? ""
    }

    public func buildURL(path: String, baseOverride: String? = nil) throws -> URL {
        let base = baseOverride ?? effectiveUrl
        let trimmedBase = base.hasSuffix("/") ? base : base + "/"
        let trimmedPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
        guard let url = URL(string: trimmedBase + trimmedPath) else {
            throw TranslationEngineError.invalidConfiguration("Invalid URL: \(trimmedBase + trimmedPath)")
        }
        return url
    }

    public func buildAbsoluteURL(_ fullURL: String) throws -> URL {
        guard let url = URL(string: fullURL) else {
            throw TranslationEngineError.invalidConfiguration("Invalid URL: \(fullURL)")
        }
        return url
    }

    public static func == (lhs: TranslationEngine, rhs: TranslationEngine) -> Bool {
        lhs.name == rhs.name &&
            lhs.effectiveUrl == rhs.effectiveUrl &&
            lhs.configuredApiKey == rhs.configuredApiKey
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
        hasher.combine(effectiveUrl)
    }
}

/// URL path segment encoding matching Retrofit `@Path` double-encoding behavior.
public enum PathEncoding {
    public static func encode(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#[]@!$&'()*+,;=")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
