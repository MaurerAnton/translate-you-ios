// SPDX-License-Identifier: GPL-3.0-only

import Foundation

/// Protocol matching upstream `EngineSettingsProvider`.
public protocol EngineSettingsProvider: AnyObject, Sendable {
    func getApiUrl(engine: any TranslationEngine) -> String?
    func getApiKey(engine: any TranslationEngine) -> String?
    func getSelectedModel(engine: any TranslationEngine) -> String?
}

/// Enumeration of boolean/string preferences keys matching upstream `Preferences.kt`.
public enum PreferenceKey {
    public static let selectedEngine = "selectedEngine"
    public static let historyEnabled = "historyEnabledKey"
    public static let skipSimilarHistory = "skipSimilarHistory"
    public static let translateAutomatically = "translateAutomatically"
    public static let fetchDelay = "fetchDelay"
    public static let compactHistory = "compactHistory"
    public static let simultaneousTranslation = "simultaneousTranslation"
    public static let showAdditionalInfo = "showAdditionalInfoKey"
    public static let appLanguage = "appLanguage"
    public static let charCounterLimit = "charCountLimit"
    public static let themeMode = "themeModeKey"
    public static let accentColor = "accentColor"
    public static let sourceLanguage = "sourceLanguage"
    public static let targetLanguage = "targetLanguage"
    public static let mockEnginesFlag = "mockEnginesFlag"

    public static func apiUrl(engineName: String) -> String { engineName + "instanceUrl" }
    public static func apiKey(engineName: String) -> String { engineName + "apiKey" }
    public static func selectedModel(engineName: String) -> String { engineName + "selectedEngine" }
    public static func simTranslation(engineName: String) -> String { engineName + "simultaneousTranslation" }
}

/// Thread-safe persistent preferences store implementing `EngineSettingsProvider`.
public final class PreferencesStore: EngineSettingsProvider, @unchecked Sendable {
    private let defaults: UserDefaults
    private let lock = NSLock()
    private let prefix: String

    public init(suiteName: String? = nil, prefix: String = "") {
        if let suiteName, let custom = UserDefaults(suiteName: suiteName) {
            self.defaults = custom
        } else {
            self.defaults = .standard
        }
        self.prefix = prefix
        registerDefaultsIfNeeded()
    }

    /// Creates an isolated in-memory-like ephemeral store backed by a unique UserDefaults suite.
    public static func makeEphemeral(suiteName: String = "TranslateYouPrefs-\(UUID().uuidString)") -> PreferencesStore {
        let store = PreferencesStore(suiteName: suiteName)
        return store
    }

    private func registerDefaultsIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        let initialDefaults: [String: Any] = [
            key(PreferenceKey.historyEnabled): true,
            key(PreferenceKey.skipSimilarHistory): true,
            key(PreferenceKey.translateAutomatically): true,
            key(PreferenceKey.fetchDelay): 800.0,
            key(PreferenceKey.compactHistory): true,
            key(PreferenceKey.simultaneousTranslation): false,
            key(PreferenceKey.showAdditionalInfo): true,
            key(PreferenceKey.appLanguage): "",
            key(PreferenceKey.charCounterLimit): "",
            key(PreferenceKey.themeMode): ThemeMode.auto.rawValue
        ]
        defaults.register(defaults: initialDefaults)
    }

    private func key(_ raw: String) -> String {
        prefix.isEmpty ? raw : "\(prefix)_\(raw)"
    }

    // MARK: - Generic accessors

    public func bool(for rawKey: String, defaultValue: Bool) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let k = key(rawKey)
        if defaults.object(forKey: k) == nil { return defaultValue }
        return defaults.bool(forKey: k)
    }

    public func setBool(_ value: Bool, for rawKey: String) {
        lock.lock()
        defaults.set(value, forKey: key(rawKey))
        lock.unlock()
    }

    public func double(for rawKey: String, defaultValue: Double) -> Double {
        lock.lock()
        defer { lock.unlock() }
        let k = key(rawKey)
        if defaults.object(forKey: k) == nil { return defaultValue }
        return defaults.double(forKey: k)
    }

    public func setDouble(_ value: Double, for rawKey: String) {
        lock.lock()
        defaults.set(value, forKey: key(rawKey))
        lock.unlock()
    }

    public func int(for rawKey: String, defaultValue: Int) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let k = key(rawKey)
        if defaults.object(forKey: k) == nil { return defaultValue }
        return defaults.integer(forKey: k)
    }

    public func setInt(_ value: Int, for rawKey: String) {
        lock.lock()
        defaults.set(value, forKey: key(rawKey))
        lock.unlock()
    }

    public func string(for rawKey: String, defaultValue: String = "") -> String {
        lock.lock()
        defer { lock.unlock() }
        return defaults.string(forKey: key(rawKey)) ?? defaultValue
    }

    public func optionalString(for rawKey: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let value = defaults.string(forKey: key(rawKey)), !value.isEmpty else {
            return nil
        }
        return value
    }

    public func setString(_ value: String?, for rawKey: String) {
        lock.lock()
        let k = key(rawKey)
        if let value {
            defaults.set(value, forKey: k)
        } else {
            defaults.removeObject(forKey: k)
        }
        lock.unlock()
    }

    // MARK: - Typed preferences

    public var selectedEngineName: String {
        get {
            let stored = string(for: PreferenceKey.selectedEngine, defaultValue: "")
            return stored.isEmpty ? EngineRegistry.defaultEngineName : stored
        }
        set {
            setString(newValue, for: PreferenceKey.selectedEngine)
        }
    }

    public var historyEnabled: Bool {
        get { bool(for: PreferenceKey.historyEnabled, defaultValue: true) }
        set { setBool(newValue, for: PreferenceKey.historyEnabled) }
    }

    public var skipSimilarHistory: Bool {
        get { bool(for: PreferenceKey.skipSimilarHistory, defaultValue: true) }
        set { setBool(newValue, for: PreferenceKey.skipSimilarHistory) }
    }

    public var translateAutomatically: Bool {
        get { bool(for: PreferenceKey.translateAutomatically, defaultValue: true) }
        set { setBool(newValue, for: PreferenceKey.translateAutomatically) }
    }

    public var fetchDelay: Double {
        get {
            let value = double(for: PreferenceKey.fetchDelay, defaultValue: 800.0)
            return min(max(value, 100.0), 2000.0)
        }
        set {
            setDouble(min(max(newValue, 100.0), 2000.0), for: PreferenceKey.fetchDelay)
        }
    }

    public var compactHistory: Bool {
        get { bool(for: PreferenceKey.compactHistory, defaultValue: true) }
        set { setBool(newValue, for: PreferenceKey.compactHistory) }
    }

    public var simultaneousTranslation: Bool {
        get { bool(for: PreferenceKey.simultaneousTranslation, defaultValue: false) }
        set { setBool(newValue, for: PreferenceKey.simultaneousTranslation) }
    }

    public var showAdditionalInfo: Bool {
        get { bool(for: PreferenceKey.showAdditionalInfo, defaultValue: true) }
        set { setBool(newValue, for: PreferenceKey.showAdditionalInfo) }
    }

    public var appLanguage: String {
        get { string(for: PreferenceKey.appLanguage, defaultValue: "") }
        set { setString(newValue, for: PreferenceKey.appLanguage) }
    }

    public var charCounterLimit: String {
        get { string(for: PreferenceKey.charCounterLimit, defaultValue: "") }
        set { setString(newValue, for: PreferenceKey.charCounterLimit) }
    }

    public var charCounterLimitInt: Int? {
        let raw = charCounterLimit.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, let value = Int(raw), value > 0 else { return nil }
        return value
    }

    public var themeMode: ThemeMode {
        get {
            let raw = int(for: PreferenceKey.themeMode, defaultValue: ThemeMode.auto.rawValue)
            return ThemeMode(rawValue: raw) ?? .auto
        }
        set {
            setInt(newValue.rawValue, for: PreferenceKey.themeMode)
        }
    }

    public var accentColorHex: String? {
        get {
            guard let raw = optionalString(for: PreferenceKey.accentColor) else { return nil }
            return PreferencesStore.normalizeHexColor(raw)
        }
        set {
            if let newValue {
                setString(PreferencesStore.normalizeHexColor(newValue), for: PreferenceKey.accentColor)
            } else {
                setString(nil, for: PreferenceKey.accentColor)
            }
        }
    }

    public var effectiveAccentColorHex: String {
        accentColorHex ?? defaultAccentHex
    }

    public var sourceLanguage: Language {
        get { decodeLanguage(for: PreferenceKey.sourceLanguage) ?? .auto }
        set { encodeLanguage(newValue, for: PreferenceKey.sourceLanguage) }
    }

    public var targetLanguage: Language {
        get { decodeLanguage(for: PreferenceKey.targetLanguage) ?? .english }
        set { encodeLanguage(newValue, for: PreferenceKey.targetLanguage) }
    }

    public func setSourceAndTargetLanguages(source: Language, target: Language) {
        encodeLanguage(source, for: PreferenceKey.sourceLanguage)
        encodeLanguage(target, for: PreferenceKey.targetLanguage)
    }

    private func decodeLanguage(for rawKey: String) -> Language? {
        guard let jsonString = optionalString(for: rawKey),
              let data = jsonString.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(Language.self, from: data)
    }

    private func encodeLanguage(_ language: Language, for rawKey: String) {
        guard let data = try? JSONEncoder().encode(language),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        setString(json, for: rawKey)
    }

    // MARK: - Simultaneous engine toggles

    public func isSimultaneousEnabled(engineName: String) -> Bool {
        bool(for: PreferenceKey.simTranslation(engineName: engineName), defaultValue: false)
    }

    public func setSimultaneousEnabled(_ enabled: Bool, engineName: String) {
        setBool(enabled, for: PreferenceKey.simTranslation(engineName: engineName))
    }

    // MARK: - EngineSettingsProvider

    public func getApiUrl(engine: any TranslationEngine) -> String? {
        guard let raw = optionalString(for: PreferenceKey.apiUrl(engineName: engine.name)) else {
            return nil
        }
        return PreferencesStore.normalizedBaseURL(raw)
    }

    public func setApiUrl(_ url: String?, engineName: String) {
        guard let url, !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            setString(nil, for: PreferenceKey.apiUrl(engineName: engineName))
            return
        }
        setString(PreferencesStore.normalizedBaseURL(url), for: PreferenceKey.apiUrl(engineName: engineName))
    }

    public func getApiKey(engine: any TranslationEngine) -> String? {
        optionalString(for: PreferenceKey.apiKey(engineName: engine.name))
    }

    public func setApiKey(_ apiKey: String?, engineName: String) {
        guard let apiKey, !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            setString(nil, for: PreferenceKey.apiKey(engineName: engineName))
            return
        }
        setString(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), for: PreferenceKey.apiKey(engineName: engineName))
    }

    public func getSelectedModel(engine: any TranslationEngine) -> String? {
        optionalString(for: PreferenceKey.selectedModel(engineName: engine.name))
    }

    public func setSelectedModel(_ model: String?, engineName: String) {
        guard let model, !model.isEmpty else {
            setString(nil, for: PreferenceKey.selectedModel(engineName: engineName))
            return
        }
        setString(model, for: PreferenceKey.selectedModel(engineName: engineName))
    }

    // MARK: - URL/Hex helpers

    public static func normalizedBaseURL(_ url: String) -> String {
        var trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if !trimmed.contains("://") {
            trimmed = "https://" + trimmed
        }
        while trimmed.hasSuffix("//") && trimmed.count > 8 {
            trimmed.removeLast()
        }
        if !trimmed.hasSuffix("/") {
            trimmed += "/"
        }
        return trimmed
    }

    public static func normalizeHexColor(_ raw: String) -> String? {
        var hex = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if hex.hasPrefix("#") {
            hex.removeFirst()
        }
        guard hex.count == 6, hex.allSatisfy({ $0.isHexDigit }) else {
            return nil
        }
        return hex.uppercased()
    }
}
