// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Result of a multi-engine fallback translation pipeline.
public struct MultiEnginePipelineResult: Sendable {
    public let winningEngineName: String
    public let translation: Translation
    public let failedEngines: [String: String]
    public let attemptedEngineNames: [String]

    public init(
        winningEngineName: String,
        translation: Translation,
        failedEngines: [String: String],
        attemptedEngineNames: [String]
    ) {
        self.winningEngineName = winningEngineName
        self.translation = translation
        self.failedEngines = failedEngines
        self.attemptedEngineNames = attemptedEngineNames
    }
}

/// Implements resilient multi-engine routing and automatic fallback when a primary engine
/// is unreachable or fails with a server error. Complements upstream simultaneous translation.
public final class EngineRouter: Sendable {
    public let cache: TranslationCache

    public init(cache: TranslationCache = TranslationCache(capacity: 64)) {
        self.cache = cache
    }

    /// Returns the ordered list of engines to attempt, skipping the primary duplicate.
    public static func buildFallbackOrder(
        primary: TranslationEngine,
        backupEngines: [TranslationEngine],
        source: String?,
        target: String
    ) -> [TranslationEngine] {
        var ordered: [TranslationEngine] = [primary]
        var seen = Set<String>([primary.name])
        for candidate in backupEngines {
            guard candidate.name != primary.name else { continue }
            guard !seen.contains(candidate.name) else { continue }
            if let source, !source.isEmpty, !candidate.supportsLanguageDetection {
                continue
            }
            seen.insert(candidate.name)
            ordered.append(candidate)
        }
        return ordered
    }

    /// Translates text using the primary engine and automatically falls back to backup engines
    /// on network/server errors. Caches successful results.
    public func translateWithFallback(
        query: String,
        source: String?,
        target: String,
        primary: TranslationEngine,
        backupEngines: [TranslationEngine] = []
    ) async throws -> MultiEnginePipelineResult {
        let ordered = EngineRouter.buildFallbackOrder(
            primary: primary,
            backupEngines: backupEngines,
            source: source,
            target: target
        )
        var failures: [String: String] = [:]
        var attempted: [String] = []
        var lastFailureMessage: String = "unknown"

        for engine in ordered {
            attempted.append(engine.name)
            let key = TranslationCacheKey(
                engineName: engine.name,
                endpointURL: engine.effectiveUrl,
                model: engine.effectiveModel,
                source: source,
                target: target,
                query: query
            )
            if let cached = cache.value(for: key) {
                return MultiEnginePipelineResult(
                    winningEngineName: engine.name,
                    translation: cached,
                    failedEngines: failures,
                    attemptedEngineNames: attempted
                )
            }

            do {
                let result = try await engine.translate(query: query, source: source, target: target)
                if result.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    failures[engine.name] = "Empty translation"
                    lastFailureMessage = "Empty translation"
                    continue
                }
                cache.store(result, for: key)
                return MultiEnginePipelineResult(
                    winningEngineName: engine.name,
                    translation: result,
                    failedEngines: failures,
                    attemptedEngineNames: attempted
                )
            } catch {
                failures[engine.name] = error.localizedDescription
                lastFailureMessage = error.localizedDescription
            }
        }

        throw TranslationEngineError.serverError(
            statusCode: 502,
            message: "All translation engines failed. Last error: \(lastFailureMessage)"
        )
    }

    /// Deterministic local glossary cache for offline phrase lookup when configured.
    public func translateUsingLocalGlossary(query: String, entries: [String: String]) -> Translation? {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty, let matched = entries[normalized] else {
            return nil
        }
        return Translation(matched)
    }
}

/// Diagnostic report summarizing app configuration, enabled engines, and storage counts.
public struct AppDiagnosticsReport: Codable, Equatable, Sendable {
    public let appVersion: String
    public let selectedEngine: String
    public let engineCount: Int
    public let simultaneousEnabled: Bool
    public let historyItemsCount: Int
    public let favoriteItemsCount: Int
    public let bookmarkCount: Int
    public let themeModeRaw: Int
    public let accentColorHex: String

    public init(
        appVersion: String = "1.0.0",
        selectedEngine: String,
        engineCount: Int,
        simultaneousEnabled: Bool,
        historyItemsCount: Int,
        favoriteItemsCount: Int,
        bookmarkCount: Int,
        themeModeRaw: Int,
        accentColorHex: String
    ) {
        self.appVersion = appVersion
        self.selectedEngine = selectedEngine
        self.engineCount = engineCount
        self.simultaneousEnabled = simultaneousEnabled
        self.historyItemsCount = historyItemsCount
        self.favoriteItemsCount = favoriteItemsCount
        self.bookmarkCount = bookmarkCount
        self.themeModeRaw = themeModeRaw
        self.accentColorHex = accentColorHex
    }

    public static func build(
        preferences: PreferencesStore,
        historyStore: HistoryStore,
        engines: [TranslationEngine]
    ) -> AppDiagnosticsReport {
        AppDiagnosticsReport(
            selectedEngine: preferences.selectedEngineName,
            engineCount: engines.count,
            simultaneousEnabled: preferences.simultaneousTranslation,
            historyItemsCount: historyStore.getAll(type: .history).count,
            favoriteItemsCount: historyStore.getAll(type: .favorite).count,
            bookmarkCount: historyStore.getAllBookmarks().count,
            themeModeRaw: preferences.themeMode.rawValue,
            accentColorHex: preferences.effectiveAccentColorHex
        )
    }
}

/// Generates shareable plain-text and Markdown export summaries for a translation result.
public enum TranslationShareFormatter {
    public static func plainText(source: String, target: Translation, engineName: String) -> String {
        var lines: [String] = []
        lines.append("Source: \(source)")
        lines.append("Translation (\(engineName)): \(target.translatedText)")
        if let lang = target.detectedLanguage, !lang.isEmpty {
            lines.append("Detected language: \(LanguageCatalog.englishName(for: lang))")
        }
        if let alts = target.alternativeTranslations, !alts.isEmpty {
            lines.append("Alternatives: \(alts.joined(separator: "; "))")
        }
        if let similar = target.similar, !similar.isEmpty {
            lines.append("Similar: \(similar.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
    }

    public static func compactShareText(translatedText: String) -> String {
        translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
