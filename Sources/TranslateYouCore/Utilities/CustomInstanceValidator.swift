// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Curated public instance preset for self-hostable engines (LibreTranslate, Lingva,
/// SimplyTranslate, Mozhi, MinT, OneRing).
public struct EngineInstancePreset: Identifiable, Hashable, Sendable {
    public var id: String { url }
    public let name: String
    public let url: String
    public let notes: String
    public let requiresApiKey: Bool
    public let isOfficialDefault: Bool

    public init(
        name: String,
        url: String,
        notes: String,
        requiresApiKey: Bool = false,
        isOfficialDefault: Bool = false
    ) {
        self.name = name
        self.url = url
        self.notes = notes
        self.requiresApiKey = requiresApiKey
        self.isOfficialDefault = isOfficialDefault
    }
}

/// Catalog of known instances per self-hostable engine name.
public enum EngineInstancePresetCatalog {
    public static func presets(for engineName: String) -> [EngineInstancePreset] {
        switch engineName {
        case "Mozhi":
            return [
                EngineInstancePreset(
                    name: "Mozhi Official",
                    url: "https://mozhi.aryak.me/",
                    notes: "Primary Mozhi instance with support for 8 translation backends and TTS.",
                    isOfficialDefault: true
                ),
                EngineInstancePreset(
                    name: "Mozhi Local",
                    url: "http://localhost:5000/",
                    notes: "Local self-hosted Mozhi server on port 5000."
                )
            ]
        case "LibreTranslate":
            return [
                EngineInstancePreset(
                    name: "LibreTranslate Public",
                    url: "https://libretranslate.com/",
                    notes: "Official public LibreTranslate instance (API key may be required).",
                    requiresApiKey: true,
                    isOfficialDefault: true
                ),
                EngineInstancePreset(
                    name: "LibreTranslate Local",
                    url: "http://localhost:5000/",
                    notes: "Self-hosted LibreTranslate container or Docker service."
                ),
                EngineInstancePreset(
                    name: "LibreTranslate Custom LAN",
                    url: "http://192.168.1.10:5000/",
                    notes: "Example local network LibreTranslate deployment."
                )
            ]
        case "Lingva":
            return [
                EngineInstancePreset(
                    name: "Lingva Official",
                    url: "https://lingva.ml/",
                    notes: "Public Lingva Translate frontend proxy with definitions and audio.",
                    isOfficialDefault: true
                ),
                EngineInstancePreset(
                    name: "Lingva Local",
                    url: "http://localhost:3000/",
                    notes: "Self-hosted Lingva Next.js server."
                )
            ]
        case "SimplyTranslate":
            return [
                EngineInstancePreset(
                    name: "SimplyTranslate Official",
                    url: "https://simplytranslate.org/",
                    notes: "Public SimplyTranslate server supporting iciba, google, and reverso backends.",
                    isOfficialDefault: true
                ),
                EngineInstancePreset(
                    name: "SimplyTranslate Local",
                    url: "http://localhost:8080/",
                    notes: "Self-hosted SimplyTranslate instance."
                )
            ]
        case "MinT":
            return [
                EngineInstancePreset(
                    name: "Wikimedia MinT",
                    url: "https://translate.wmcloud.org/",
                    notes: "Official Wikimedia Machine Translation service.",
                    isOfficialDefault: true
                )
            ]
        case "OneRing":
            return [
                EngineInstancePreset(
                    name: "OneRing Local",
                    url: "http://localhost:8000/",
                    notes: "Self-hosted OneRingTranslator aggregator with multi-plugin support."
                ),
                EngineInstancePreset(
                    name: "OneRing Placeholder",
                    url: "https://your.instance.domain/",
                    notes: "Replace with your deployed OneRingTranslator host.",
                    isOfficialDefault: true
                )
            ]
        default:
            return []
        }
    }

    public static func hasPresets(for engineName: String) -> Bool {
        !presets(for: engineName).isEmpty
    }
}

/// Validates and analyzes custom instance URLs before saving into preferences.
public struct InstanceURLValidationResult: Equatable, Sendable {
    public let isValid: Bool
    public let normalizedURL: String?
    public let isLoopback: Bool
    public let isPrivateNetwork: Bool
    public let scheme: String?
    public let host: String?
    public let port: Int?
    public let errorMessage: String?

    public init(
        isValid: Bool,
        normalizedURL: String? = nil,
        isLoopback: Bool = false,
        isPrivateNetwork: Bool = false,
        scheme: String? = nil,
        host: String? = nil,
        port: Int? = nil,
        errorMessage: String? = nil
    ) {
        self.isValid = isValid
        self.normalizedURL = normalizedURL
        self.isLoopback = isLoopback
        self.isPrivateNetwork = isPrivateNetwork
        self.scheme = scheme
        self.host = host
        self.port = port
        self.errorMessage = errorMessage
    }
}

public enum CustomInstanceValidator {
    public static func validate(_ rawURL: String) -> InstanceURLValidationResult {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return InstanceURLValidationResult(isValid: false, errorMessage: "Instance URL cannot be empty.")
        }
        let normalized = PreferencesStore.normalizedBaseURL(trimmed)
        guard let components = URLComponents(string: normalized),
              let scheme = components.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = components.host,
              !host.isEmpty,
              !host.contains(" ") else {
            return InstanceURLValidationResult(
                isValid: false,
                errorMessage: "Enter a valid http:// or https:// server address."
            )
        }

        let lowerHost = host.lowercased()
        let loopback = lowerHost == "localhost" || lowerHost == "127.0.0.1" || lowerHost == "::1"
        let privateNet = loopback ||
            lowerHost.hasPrefix("10.") ||
            lowerHost.hasPrefix("192.168.") ||
            is172PrivateRange(lowerHost) ||
            lowerHost.hasSuffix(".local") ||
            lowerHost.hasSuffix(".lan")

        return InstanceURLValidationResult(
            isValid: true,
            normalizedURL: normalized,
            isLoopback: loopback,
            isPrivateNetwork: privateNet,
            scheme: scheme,
            host: host,
            port: components.port,
            errorMessage: nil
        )
    }

    private static func is172PrivateRange(_ host: String) -> Bool {
        let parts = host.split(separator: ".")
        guard parts.count == 4, parts[0] == "172", let second = Int(parts[1]) else {
            return false
        }
        return (16...31).contains(second)
    }
}
