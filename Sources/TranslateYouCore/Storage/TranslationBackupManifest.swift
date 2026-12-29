// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Portable versioned backup payload capturing user preferences, history, favorites, and bookmarks.
public struct TranslateBackupPayload: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let exportedAt: Date
    public let selectedEngineName: String
    public let sourceLanguage: Language
    public let targetLanguage: Language
    public let themeMode: ThemeMode
    public let accentColorHex: String?
    public let historyEnabled: Bool
    public let skipSimilarHistory: Bool
    public let compactHistory: Bool
    public let translateAutomatically: Bool
    public let fetchDelay: Double
    public let showAdditionalInfo: Bool
    public let simultaneousTranslation: Bool
    public let charCounterLimit: String
    public let customEngineUrls: [String: String]
    public let customEngineModels: [String: String]
    public let simultaneousEngineNames: [String]
    public let bookmarks: [DbLanguage]
    public let history: [HistoryItem]
    public let favorites: [HistoryItem]

    public init(
        schemaVersion: Int = TranslateBackupPayload.currentSchemaVersion,
        exportedAt: Date = Date(),
        selectedEngineName: String,
        sourceLanguage: Language,
        targetLanguage: Language,
        themeMode: ThemeMode,
        accentColorHex: String?,
        historyEnabled: Bool,
        skipSimilarHistory: Bool,
        compactHistory: Bool,
        translateAutomatically: Bool,
        fetchDelay: Double,
        showAdditionalInfo: Bool,
        simultaneousTranslation: Bool,
        charCounterLimit: String,
        customEngineUrls: [String: String],
        customEngineModels: [String: String],
        simultaneousEngineNames: [String],
        bookmarks: [DbLanguage],
        history: [HistoryItem],
        favorites: [HistoryItem]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.selectedEngineName = selectedEngineName
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.themeMode = themeMode
        self.accentColorHex = accentColorHex
        self.historyEnabled = historyEnabled
        self.skipSimilarHistory = skipSimilarHistory
        self.compactHistory = compactHistory
        self.translateAutomatically = translateAutomatically
        self.fetchDelay = fetchDelay
        self.showAdditionalInfo = showAdditionalInfo
        self.simultaneousTranslation = simultaneousTranslation
        self.charCounterLimit = charCounterLimit
        self.customEngineUrls = customEngineUrls
        self.customEngineModels = customEngineModels
        self.simultaneousEngineNames = simultaneousEngineNames
        self.bookmarks = bookmarks
        self.history = history
        self.favorites = favorites
    }
}

public enum BackupError: Error, LocalizedError, Equatable {
    case unsupportedSchemaVersion(Int)
    case invalidPayload

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchemaVersion(let version):
            return "Unsupported backup schema version: \(version)"
        case .invalidPayload:
            return "Backup data is invalid or corrupted."
        }
    }
}

/// Exports and restores portable JSON backups of Translate You state.
/// Note: API keys are intentionally omitted from backups for security.
public final class TranslationBackupService: Sendable {
    public let preferences: PreferencesStore
    public let historyStore: HistoryStore

    public init(preferences: PreferencesStore, historyStore: HistoryStore) {
        self.preferences = preferences
        self.historyStore = historyStore
    }

    public func makePayload(engines: [TranslationEngine]) -> TranslateBackupPayload {
        var urls: [String: String] = [:]
        var models: [String: String] = [:]
        var simNames: [String] = []
        for engine in engines {
            if let url = preferences.getApiUrl(engine: engine), !url.isEmpty {
                urls[engine.name] = url
            }
            if let model = preferences.getSelectedModel(engine: engine), !model.isEmpty {
                models[engine.name] = model
            }
            if preferences.isSimultaneousEnabled(engineName: engine.name) {
                simNames.append(engine.name)
            }
        }
        return TranslateBackupPayload(
            selectedEngineName: preferences.selectedEngineName,
            sourceLanguage: preferences.sourceLanguage,
            targetLanguage: preferences.targetLanguage,
            themeMode: preferences.themeMode,
            accentColorHex: preferences.accentColorHex,
            historyEnabled: preferences.historyEnabled,
            skipSimilarHistory: preferences.skipSimilarHistory,
            compactHistory: preferences.compactHistory,
            translateAutomatically: preferences.translateAutomatically,
            fetchDelay: preferences.fetchDelay,
            showAdditionalInfo: preferences.showAdditionalInfo,
            simultaneousTranslation: preferences.simultaneousTranslation,
            charCounterLimit: preferences.charCounterLimit,
            customEngineUrls: urls,
            customEngineModels: models,
            simultaneousEngineNames: simNames,
            bookmarks: historyStore.getAllBookmarks(),
            history: historyStore.getAll(type: .history),
            favorites: historyStore.getAll(type: .favorite)
        )
    }

    public func exportData(engines: [TranslationEngine]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let payload = makePayload(engines: engines)
        return try encoder.encode(payload)
    }

    public func exportJSONString(engines: [TranslationEngine]) throws -> String {
        let data = try exportData(engines: engines)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    public func decodePayload(from data: Data) throws -> TranslateBackupPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let payload = try decoder.decode(TranslateBackupPayload.self, from: data)
            guard payload.schemaVersion == TranslateBackupPayload.currentSchemaVersion else {
                throw BackupError.unsupportedSchemaVersion(payload.schemaVersion)
            }
            return payload
        } catch let err as BackupError {
            throw err
        } catch {
            throw BackupError.invalidPayload
        }
    }

    public func restorePayload(_ payload: TranslateBackupPayload, mergeExisting: Bool = false) {
        preferences.selectedEngineName = payload.selectedEngineName
        preferences.setSourceAndTargetLanguages(source: payload.sourceLanguage, target: payload.targetLanguage)
        preferences.themeMode = payload.themeMode
        preferences.accentColorHex = payload.accentColorHex
        preferences.historyEnabled = payload.historyEnabled
        preferences.skipSimilarHistory = payload.skipSimilarHistory
        preferences.compactHistory = payload.compactHistory
        preferences.translateAutomatically = payload.translateAutomatically
        preferences.fetchDelay = payload.fetchDelay
        preferences.showAdditionalInfo = payload.showAdditionalInfo
        preferences.simultaneousTranslation = payload.simultaneousTranslation
        preferences.charCounterLimit = payload.charCounterLimit

        for (name, url) in payload.customEngineUrls {
            preferences.setApiUrl(url, engineName: name)
        }
        for (name, model) in payload.customEngineModels {
            preferences.setSelectedModel(model, engineName: name)
        }
        let simSet = Set(payload.simultaneousEngineNames)
        for name in EngineRegistry.makeAllEngineNames() {
            preferences.setSimultaneousEnabled(simSet.contains(name), engineName: name)
        }

        if !mergeExisting {
            historyStore.deleteAll(type: .history)
            historyStore.deleteAll(type: .favorite)
            historyStore.deleteAllBookmarks()
        }
        for bookmark in payload.bookmarks {
            historyStore.saveBookmark(bookmark.toLanguage())
        }
        for item in payload.history {
            historyStore.insert(item)
        }
        for item in payload.favorites {
            historyStore.insert(item)
        }
    }

    public func restoreJSONData(_ data: Data, mergeExisting: Bool = false) throws -> TranslateBackupPayload {
        let payload = try decodePayload(from: data)
        restorePayload(payload, mergeExisting: mergeExisting)
        return payload
    }
}
