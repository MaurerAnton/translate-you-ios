// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import CoreGraphics

/// Rich definition entry returned by dictionary-capable translation engines.
public struct Definition: Codable, Hashable, Sendable {
    public var type: String?
    public var definition: String?
    public var example: String?
    public var synonym: String?

    public init(
        type: String? = nil,
        definition: String? = nil,
        example: String? = nil,
        synonym: String? = nil
    ) {
        self.type = type
        self.definition = definition
        self.example = example
        self.synonym = synonym
    }

    public var formattedText: String {
        [type, definition, example, synonym]
            .compactMap { value -> String? in
                guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return nil
                }
                return value
            }
            .joined(separator: " • ")
    }
}

/// Unified translation result model matching upstream `net.youapps.translation_engines.Translation`.
public struct Translation: Codable, Hashable, Sendable {
    public var translatedText: String
    public var detectedLanguage: String?
    public var transliterations: [String]?
    public var definitions: [Definition]?
    public var similar: [String]?
    public var examples: [String]?
    public var alternativeTranslations: [String]?

    public init(
        _ translatedText: String = "",
        detectedLanguage: String? = nil,
        transliterations: [String]? = nil,
        definitions: [Definition]? = nil,
        similar: [String]? = nil,
        examples: [String]? = nil,
        alternativeTranslations: [String]? = nil
    ) {
        self.translatedText = translatedText
        self.detectedLanguage = detectedLanguage
        self.transliterations = transliterations
        self.definitions = definitions
        self.similar = similar
        self.examples = examples
        self.alternativeTranslations = alternativeTranslations
    }

    public var hasAdditionalInfo: Bool {
        detectedLanguage?.isEmpty == false ||
            transliterations?.isEmpty == false ||
            definitions?.isEmpty == false ||
            similar?.isEmpty == false ||
            examples?.isEmpty == false ||
            alternativeTranslations?.isEmpty == false
    }
}

/// API key requirements matching upstream `ApiKeyState`.
public enum ApiKeyState: String, Codable, Sendable {
    case disabled = "DISABLED"
    case optional = "OPTIONAL"
    case required = "REQUIRED"
}

/// Recognized text component in an image with bounding box coordinates in unit space (0...1).
public struct AnnotatedTextComponent: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let text: String

    public init(
        id: UUID = UUID(),
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        text: String
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.text = text
    }

    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

/// OCR extraction result matching upstream `AnnotatedBitmap`.
public struct AnnotatedImageResult: Identifiable, Sendable {
    public let id: UUID
    public let components: [AnnotatedTextComponent]
    public let fullText: String

    public init(id: UUID = UUID(), components: [AnnotatedTextComponent], fullText: String) {
        self.id = id
        self.components = components
        self.fullText = fullText
    }
}

/// Unified engine error type matching upstream exception handling.
public enum TranslationEngineError: Error, LocalizedError, Equatable {
    case missingApiKey
    case serverError(statusCode: Int, message: String?)
    case networkError(String)
    case decodingError(String)
    case unsupportedLanguage(Language)
    case emptyTranslation
    case invalidConfiguration(String)
    case unknown(String)

    public var errorDescription: String? {
        switch self {
        case .missingApiKey:
            return "Please provide an API key in the settings."
        case .serverError(_, let message):
            return message?.isEmpty == false ? (message ?? "") : "Error in communicating with the server."
        case .networkError(let message):
            return message
        case .decodingError(let message):
            return "Failed to parse server response: \(message)"
        case .unsupportedLanguage(let lang):
            return "Engine doesn't support language \(lang.code.isEmpty ? "Auto" : lang.name)"
        case .emptyTranslation:
            return "Server didn't provide any translation."
        case .invalidConfiguration(let message):
            return message
        case .unknown(let message):
            return message.isEmpty ? "Unknown error" : message
        }
    }
}

/// Exception wrapper carried into ViewModel state matching upstream `UnsupportedLanguageException`.
public struct UnsupportedLanguageException: Error, LocalizedError, Equatable, Sendable {
    public let language: Language

    public init(language: Language) {
        self.language = language
    }

    public var errorDescription: String? {
        "Engine doesn't support language \(language.code.isEmpty ? "Auto" : language.name)"
    }
}
