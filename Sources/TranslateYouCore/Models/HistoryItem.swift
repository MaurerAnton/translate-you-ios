// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Distinguishes regular translation history from saved favorites.
public enum HistoryItemType: String, Codable, CaseIterable, Sendable {
    case history = "HISTORY"
    case favorite = "FAVORITE"
}

/// Stored history or favorite item matching upstream `HistoryItem` Room entity.
/// Conforms to both `Codable` (for iOS JSON persistence) and `Identifiable`/`Hashable`.
public struct HistoryItem: Codable, Hashable, Identifiable, Sendable {
    public var id: Int
    public var sourceLanguageName: String
    public var sourceLanguageCode: String
    public var targetLanguageName: String
    public var targetLanguageCode: String
    public var insertedText: String
    public var translatedText: String
    public var itemType: HistoryItemType

    public init(
        id: Int = 0,
        sourceLanguageName: String,
        sourceLanguageCode: String,
        targetLanguageName: String,
        targetLanguageCode: String,
        insertedText: String,
        translatedText: String,
        itemType: HistoryItemType = .history
    ) {
        self.id = id
        self.sourceLanguageName = sourceLanguageName
        self.sourceLanguageCode = sourceLanguageCode
        self.targetLanguageName = targetLanguageName
        self.targetLanguageCode = targetLanguageCode
        self.insertedText = insertedText
        self.translatedText = translatedText
        self.itemType = itemType
    }

    public var languagePairHeader: String {
        "\(sourceLanguageName) -> \(targetLanguageName)"
    }
}

/// Bookmarked/pinned language entity matching upstream `DbLanguage`.
public struct DbLanguage: Codable, Hashable, Sendable {
    public let code: String
    public let name: String

    public init(code: String = "", name: String = "") {
        self.code = code
        self.name = name
    }

    public init(language: Language) {
        self.code = language.code
        self.name = language.name
    }

    public func toLanguage() -> Language {
        Language(code: code, name: name)
    }
}
