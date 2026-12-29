// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import Combine

/// Settings ViewModel ported from upstream `SettingsScreen.kt`, `EnginePref.kt`, `ThemeModeDialog.kt`, `AccentColorPref.kt`.
@MainActor
public final class SettingsViewModel: ObservableObject {
    public let preferences: PreferencesStore
    public let engines: [TranslationEngine]

    @Published public var selectedEngineName: String
    @Published public var themeMode: ThemeMode
    @Published public var accentColorHex: String?
    @Published public var appLanguage: String
    @Published public var historyEnabled: Bool
    @Published public var compactHistory: Bool
    @Published public var skipSimilarHistory: Bool
    @Published public var translateAutomatically: Bool
    @Published public var fetchDelay: Double
    @Published public var showAdditionalInfo: Bool
    @Published public var simultaneousTranslation: Bool
    @Published public var charCounterLimit: String
    @Published public var simultaneousEngineFlags: [String: Bool]
    @Published public var lastValidationMessage: String?

    public init(preferences: PreferencesStore, engines: [TranslationEngine]) {
        self.preferences = preferences
        self.engines = engines
        self.selectedEngineName = preferences.selectedEngineName
        self.themeMode = preferences.themeMode
        self.accentColorHex = preferences.accentColorHex
        self.appLanguage = preferences.appLanguage
        self.historyEnabled = preferences.historyEnabled
        self.compactHistory = preferences.compactHistory
        self.skipSimilarHistory = preferences.skipSimilarHistory
        self.translateAutomatically = preferences.translateAutomatically
        self.fetchDelay = preferences.fetchDelay
        self.showAdditionalInfo = preferences.showAdditionalInfo
        self.simultaneousTranslation = preferences.simultaneousTranslation
        self.charCounterLimit = preferences.charCounterLimit
        var flags: [String: Bool] = [:]
        for eng in engines {
            flags[eng.name] = preferences.isSimultaneousEnabled(engineName: eng.name)
        }
        self.simultaneousEngineFlags = flags
    }

    public var selectedEngine: TranslationEngine {
        engines.first(where: { $0.name == selectedEngineName }) ?? engines[0]
    }

    public func selectEngine(_ engineName: String) {
        guard engines.contains(where: { $0.name == engineName }) else { return }
        selectedEngineName = engineName
        preferences.selectedEngineName = engineName
        selectedEngine.createOrRecreate()
    }

    public func instanceUrl(for engineName: String) -> String {
        guard let engine = engines.first(where: { $0.name == engineName }) else { return "" }
        return engine.effectiveUrl
    }

    public func apiKey(for engineName: String) -> String {
        guard let engine = engines.first(where: { $0.name == engineName }) else { return "" }
        return engine.configuredApiKey ?? ""
    }

    public func selectedModel(for engineName: String) -> String {
        guard let engine = engines.first(where: { $0.name == engineName }) else { return "" }
        return engine.effectiveModel
    }

    public func saveInstanceUrl(_ url: String, for engineName: String) -> Bool {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            preferences.setApiUrl(nil, engineName: engineName)
            recreateEngine(named: engineName)
            lastValidationMessage = nil
            return true
        }
        let validation = CustomInstanceValidator.validate(trimmed)
        guard validation.isValid, let normalized = validation.normalizedURL else {
            lastValidationMessage = validation.errorMessage ?? "Invalid instance URL: \(url)"
            return false
        }
        preferences.setApiUrl(normalized, engineName: engineName)
        recreateEngine(named: engineName)
        lastValidationMessage = nil
        return true
    }

    public func saveApiKey(_ key: String, for engineName: String) {
        preferences.setApiKey(key, engineName: engineName)
        recreateEngine(named: engineName)
    }

    public func saveSelectedModel(_ model: String, for engineName: String) {
        preferences.setSelectedModel(model, engineName: engineName)
        recreateEngine(named: engineName)
    }

    public func setSimultaneousEnabled(_ enabled: Bool, for engineName: String) {
        let valid = engines.contains(where: { $0.name == engineName })
        guard valid else { return }
        simultaneousEngineFlags[engineName] = enabled
        preferences.setSimultaneousEnabled(enabled, engineName: engineName)
    }

    public func updateThemeMode(_ mode: ThemeMode) {
        themeMode = mode
        preferences.themeMode = mode
    }

    public func updateAccentColorHex(_ hex: String?) {
        if let hex {
            let normalized = PreferencesStore.normalizeHexColor(hex)
            accentColorHex = normalized
            preferences.accentColorHex = normalized
        } else {
            accentColorHex = nil
            preferences.accentColorHex = nil
        }
    }

    public func updateAppLanguage(_ code: String) {
        appLanguage = code
        preferences.appLanguage = code
    }

    public func updateHistoryEnabled(_ enabled: Bool) {
        historyEnabled = enabled
        preferences.historyEnabled = enabled
    }

    public func updateCompactHistory(_ enabled: Bool) {
        compactHistory = enabled
        preferences.compactHistory = enabled
    }

    public func updateSkipSimilarHistory(_ enabled: Bool) {
        skipSimilarHistory = enabled
        preferences.skipSimilarHistory = enabled
    }

    public func updateTranslateAutomatically(_ enabled: Bool) {
        translateAutomatically = enabled
        preferences.translateAutomatically = enabled
    }

    public func updateFetchDelay(_ delay: Double) {
        let clamped = min(max(delay, 100.0), 2000.0)
        fetchDelay = clamped
        preferences.fetchDelay = clamped
    }

    public func updateShowAdditionalInfo(_ enabled: Bool) {
        showAdditionalInfo = enabled
        preferences.showAdditionalInfo = enabled
    }

    public func updateSimultaneousTranslation(_ enabled: Bool) {
        simultaneousTranslation = enabled
        preferences.simultaneousTranslation = enabled
    }

    public func updateCharCounterLimit(_ limit: String) {
        charCounterLimit = limit
        preferences.charCounterLimit = limit
    }

    private func recreateEngine(named name: String) {
        if let engine = engines.first(where: { $0.name == name }) {
            engine.createOrRecreate()
        }
    }
}
